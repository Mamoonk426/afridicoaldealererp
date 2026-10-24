# COAL TRADING ERP
Security & Access Control
Authentication, device PIN, authorization, financial integrity, secrets and threat controls

| **DOCUMENT CONTROL** | **VALUE**                                                                        |
|----------------------|----------------------------------------------------------------------------------|
| **Document**         | 03 / SECURITY                                                                    |
| **Version**          | 1.0 – AI-agent implementation pack                                               |
| **Status**           | Working draft / confirmed rules + clearly marked proposals                       |
| **Prepared**         | 23 October 2026                                                                  |
| **Authority**        | v5 confirmed decisions \> v3 changes \> original 44; proposals explicitly marked |

Source basis: Coal Trading ERP Requirements & Architecture v5 (23 Oct 2026), Architecture & Business Rules v3, and Business Requirements 1-44. Later user-approved clarifications in v5 take precedence. Proposed choices are not represented as dealer approvals.

# 1. Security objectives and trust boundaries

Protect a single dealer’s customer/supplier information and monetary records on both desktop and Android, including offline operation. Device-local access control protects the user interface and encryption keys; cloud access is independently authenticated and authorized. A successful PIN unlock must NOT serve as remote authorization.

| **Boundary**                     | **Threat / protection**                                                                                                                              |
|----------------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------|
| **Local user → app**             | Unauthorized physical access; device PIN plus platform-protected cryptographic secrets; lockout policy proposed.                                     |
| **App → local SQLite**           | Read/write from app process; encryption-at-rest choice and key custody need design approval; never store tokens in plain config files.               |
| **App → Supabase**               | Token expiration, reauthentication, TLS transport and RLS. Provider-issued access token required per protected request.                              |
| **Supabase Auth → Postgres**     | Never trust a client-chosen dealer_id, journal totals, or posted accounting state; validate owner and command semantics server-side.                 |
| **Offline device → online sync** | Forged/duplicated/stale financial events; globally unique op IDs, version checks, signatures/auth context as implemented, transactional constraints. |
| **Backup / restore**             | Accidental overwrite or data disclosure; encrypted versioned backup, integrity check, confirmation and device coordination.                          |

# 2. Identity and authentication policy

**SEC-AUTH-01 — Primary identity \[Source baseline\]** (v5 PRD / auth screens)

Initial authentication uses email/password through Supabase Auth. No employee-role registration or multi-user staff admin is planned for current single-dealer scope.

**SEC-AUTH-02 — Local device PIN \[Source baseline\]** (base \#36; v3 \#25)

Six digits, device-local, non-expiring and up to five failed attempts; specific lockout/recovery behavior requires approval. PIN unlock is for access to previously authenticated local data, not for issuing remote service-role access.

**SEC-AUTH-03 — Recovery (proposed) \[Proposed - approval needed\]** (v5 SY-07)

After five bad PIN attempts, lock local session until successful online email/password reauthentication, then PIN reset; inactivity auto-lock after ten minutes; password recovery via verified Supabase email reset. These are recommendations, NOT dealer-approved policies.

**SEC-AUTH-04 — First login/offline \[Proposed - approval needed\]** (v5 SY-08)

First-time login, password reset, device enrollment and post-lockout recovery require connectivity. After initial sign-in/device setup, existing authorized offline work remains available through PIN. On sign-out, delete/deauthorize relevant cached credentials according to approved offline data retention.

**SEC-AUTH-05 — Multiple devices \[Proposed - approval needed\]** (v5 DL-08)

Every installation has its own device UUID and unique numbering prefix. A device should be enrolled/revoked under the same dealer identity; define what happens to local unsynced records after a device is revoked.

# 3. Access control matrix

There is currently one dealer. “Dealer” below is a product role name, not a multi-staff permission system. Local states control UX; remote RLS and transactional service validation enforce actual access.

| **Action**                             | **Authenticated dealer (online)**             | **Offline PIN unlocked**                                             | **Not authenticated / locked** |
|----------------------------------------|-----------------------------------------------|----------------------------------------------------------------------|--------------------------------|
| **View local business records**        | Allowed                                       | Allowed after device enrollment                                      | Denied                         |
| **Create drafts and local operations** | Allowed                                       | Allowed; queued for sync                                             | Denied                         |
| **Post local financial voucher**       | Allowed if valid                              | Allowed if previously provisioned; sync queued                       | Denied                         |
| **Push/pull cloud events**             | Allowed with valid token                      | Unavailable without network/valid remote auth                        | Denied                         |
| **Manage business preferences**        | Allowed                                       | Local changes allowed if valid; sensitive reauth may be needed       | Denied                         |
| **Change password / recover PIN**      | Online reauth required                        | Not permitted by PIN alone                                           | Recovery flow only             |
| **Backup to Google Drive**             | Allowed after explicit provider authorization | Local export possible; cloud upload unavailable                      | Denied                         |
| **Restore overwriting active data**    | Reauth/confirmation recommended               | High-risk offline restore blocked until safe coordination (proposed) | Denied                         |

# 4. Supabase RLS and server authorization

- Every dealer-owned Postgres table must enforce RLS or be fully isolated behind validated server-side code; turn on RLS by default, test denied paths.

- Use auth.uid() (or an explicitly verified owner mapping) to scope dealer-owned rows. Never authorize a request solely because a submitted dealer_id matches its URL/body.

- Standard clients must never possess the Supabase service_role or other privileged database credentials; do not ship such keys in Flutter binaries or Git.

- Financial command RPC must validate owner, parent ownership, account ownership, party/deal references, available funds, accounting period, posted-state immutability, journal balancing and idempotency.

- Audit any SECURITY DEFINER function: narrow privileges, explicit search_path, validate caller uid, and never expose unrestricted journal mutation operations.

- Test that the dealer cannot query or mutate rows owned by any other auth identity, even if IDs or device prefixes are guessed.

- Provide least-privilege storage scopes and provider OAuth scopes for Google Drive; file restore never trusts a file without checksum/schema/owner validation.

# 5. Recommended permission checks per command

| **Command**            | **Required preconditions**                                                                     | **Protection on failure**                                                    |
|------------------------|------------------------------------------------------------------------------------------------|------------------------------------------------------------------------------|
| **ConfirmPurchase**    | Dealer identity; draft ownership; fields valid; period open; UUID not already posted           | Atomic reject, retain draft; no payable/inventory partial posting.           |
| **FinalizeSale**       | Correct existing pending purchase; customer identity; sale amounts/weight; manual confirmation | All-or-nothing revenue+COGS+optional at-sale receipt.                        |
| **PostPayment**        | Owned account; valid party; optional eligible deal; amount\>0; sufficient available funds      | Reject without account/party movement; duplicate op returns original result. |
| **PostExpense**        | Paid-only; owned account; line items; direct/general scope; period open; enough funds          | No partial bank debit or cost recognition.                                   |
| **ReverseVoucher**     | Original exists; not already fully reversed; reason; authorized period policy                  | Immutable original; current-period correction when closed.                   |
| **CreateOwnerDrawing** | Owner account; amount and date; enough funds                                                   | No expense or party ledger impact.                                           |
| **SyncEvent**          | Authenticated actor, authorized device, op UUID, schema version, dependencies/revision valid   | Conflict/rejection with deterministic error code, never silent overwrite.    |
| **RestoreBackup**      | Explicit dealer reauth/approval, validated source, restore compatibility, device sync safety   | Fail closed and preserve intact current data.                                |

# 6. Local storage and secret-handling controls

- Use platform secure key storage (Windows/Android equivalent) for access/refresh tokens, PIN verifier keying material, backup encryption keys; do not store plaintext PINs or secrets in SQLite and logs.

- Choose and document local database encryption-at-rest policy (PROPOSED / unresolved); PIN-gated UI alone is not a substitute for disk encryption.

- Never log passwords, full account numbers, IBANs, tokens, authentication links, backup keys, or complete financial payloads in production.

- Clear sensitive UI controls, clipboard export of secrets, and navigation state on lock/sign-out; protect window task-switcher/screenshot previews on mobile where platform supports it.

- Use deterministic lock state machine: first setup, unlocked, locked, lockout, recovering, revoked. Define how unsynced valid operations survive lock/restart safely.

- Exclude credential stores and local PIN hashes from general business data backup unless a separately approved secure-device migration strategy exists.

# 7. Financial integrity as a security property

**SEC-FIN-01 — Posted record immutability \[Source baseline\]** (v3 \#2–6; v5 FN-14)

No direct UPDATE or DELETE of posted financial events/journals through client APIs. Corrections append reversing and replacement events; enforce same rules online/offline.

**SEC-FIN-02 — Atomic movement \[Proposed - approval needed\]** (v5 SY-05)

Owned account + party signed-net + journal changes form one logical operation; immediate sale/COGS/receipt and internal transfers are atomic; DB constraints enforce balanced journals.

**SEC-FIN-03 — Idempotency \[Source baseline\]** (v3 \#10; v5 SY-03)

Every operation UUID is unique, stored in inbox/server journal, and replay-safe. A retry cannot post money twice even if HTTP response was lost.

**SEC-FIN-04 — Conflict preservation \[Proposed - approval needed\]** (v5 SY-04)

No Last-Write-Wins on posted amounts, quantities, rate, party identity in a posted voucher, or ledger journal lines. Stale transactions require conflict or compensation, not overwrite.

**SEC-FIN-05 — Audit event \[Proposed - approval needed\]** (v5 FN-14)

Capture immutable operation_id, actor auth uid, device id, timestamps, posting date, target aggregate, old/new refs and correction reason. Avoid editable client-only audit labels.

# 8. Security threat register

| **Threat**                      | **Impact**                            | **Mitigation / verification**                                                         |
|---------------------------------|---------------------------------------|---------------------------------------------------------------------------------------|
| **Stolen unlocked device**      | Local data exposure                   | Fast lock/PIN policy, secure local encryption, device revocation and secure sign-out. |
| **Guessed 6-digit PIN**         | Offline unauthorized view             | Five-attempt threshold, secure verifier, proposed stronger reauth after lockout.      |
| **IDOR / missing RLS**          | Read/write others’ records            | Owner-scoped row policies, server validation, negative integration tests.             |
| **Duplicate sync retries**      | Duplicate payments, balances wrong    | Idempotency key unique in local and cloud; atomic ack and projection tests.           |
| **Clock conflict overwrite**    | Loss of posted financial edits        | Revision and immutable events; no financial LWW.                                      |
| **Tampered backup**             | Financial records corrupted           | Authenticated backup manifest, checksums/encryption, preview, dry-run/restore tests.  |
| **Lost encryption key**         | Backups unrecoverable                 | Secure key recovery procedure / escrow decision before enabling automated backup.     |
| **Exposure of backend secret**  | Total data compromise                 | No service_role in client, CI secret scanning and restricted credentials.             |
| **Malicious file path/restore** | Data overwrite or directory traversal | Validate file type, bounds, schema, allowed extraction target, owner.                 |
| **Backdated fraud**             | Altered prior-month reports           | Period close, immutable posting, current-period adjustment and audit trace.           |

# 9. Required security acceptance tests

- Five failed PIN entries enforce the finally approved policy; no local records visible while locked.

- Supabase unauthenticated request to dealer-owned records denied; wrong owner request denied even with known UUID.

- One lost-response payment retried at least three times results in one voucher/one party effect/one account movement.

- Attempt direct edit of posted journal or closed period must fail; approved correction creates traceable compensating event.

- Online reconnect with stale non-financial revision produces safe resolution; posted financial conflict cannot silently overwrite another posted event.

- Backup restore rejects incorrect owner/schema/checksum and never replaces live state without explicit confirmation.

- Shipping build contains no privileged keys, plaintext PIN, raw credentials, or sensitive debug logs.

# 10. Approval-needed policy items

| **Status**   | **Decision**                                                                                                                                            |
|--------------|---------------------------------------------------------------------------------------------------------------------------------------------------------|
| **PROPOSED** | Five failures require online email/password reauthentication; 10-minute inactivity lock. Dealer has approved only six-digit nonexpiring PIN/five tries. |
| **OPEN**     | Encryption-at-rest option and secure key management for Windows and Android.                                                                            |
| **OPEN**     | Whether remote device revocation immediately blocks previously authorized offline app access and how queued events are recovered.                       |
| **PROPOSED** | Backup encryption algorithm/key custody, Google Drive OAuth scopes and file retention; disaster recovery RPO/RTO targets.                               |
| **OPEN**     | Whether any highly sensitive operations require recent password reauthentication beyond normal session validity.                                        |
| **OPEN**     | Exact sign-out/offline cache deletion policy and support/debug logging retention.                                                                       |
