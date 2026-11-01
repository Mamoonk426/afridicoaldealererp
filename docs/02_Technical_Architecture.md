# COAL TRADING ERP
Technical Architecture
Implementation blueprint for Flutter, double-entry ledgers, local storage, Supabase, synchronization

| **DOCUMENT CONTROL** | **VALUE**                                                                        |
|----------------------|----------------------------------------------------------------------------------|
| **Document**         | 02 / ARCH                                                                        |
| **Version**          | 1.0 – AI-agent implementation pack                                               |
| **Status**           | Working draft / confirmed rules + clearly marked proposals                       |
| **Prepared**         | 23 October 2026                                                                  |
| **Authority**        | v5 confirmed decisions \> v3 changes \> original 44; proposals explicitly marked |

Source basis: Coal Trading ERP Requirements & Architecture v5 (23 Oct 2026), Architecture & Business Rules v3, and Business Requirements 1-44. Later user-approved clarifications in v5 take precedence. Proposed choices are not represented as dealer approvals.

# 1. Architecture status and decisions

| **Decision**                     | **Status**      | **Implementation direction**                                                                                 |
|----------------------------------|-----------------|--------------------------------------------------------------------------------------------------------------|
| **Flutter Windows + Android**    | CONFIRMED       | One Flutter codebase where possible; adaptive layouts, shared domain rules.                                  |
| **Fully usable offline**         | SOURCE BASELINE | After initial online sign-in/device provisioning, local core data and transactions continue offline.         |
| **Cloud database**               | SOURCE BASELINE | Supabase PostgreSQL.                                                                                         |
| **Local data stack**             | PROPOSED        | Drift ORM + SQLite on Windows and Android, schema migrations and transactions.                               |
| **Flutter app state**            | ADOPTED         | Riverpod providers/notifiers; feature services contain business and data operations.                        |
| **Icon system**                  | ADOPTED         | Lucide Icons for consistent navigation, actions, status and feature UI iconography.                         |
| **Typography**                   | ADOPTED         | Inter is the application font for headings, labels, body copy and financial values.                          |
| **Deal identity**                | CONFIRMED       | UUID primary key; unique permanent per-device-prefix document number.                                        |
| **Financial sync**               | SOURCE BASELINE | Append-only operations, idempotent merge; no sync of absolute net balances.                                  |
| **Metadata conflict resolution** | PROPOSED        | Field-level revision/LWW only for non-posted, non-financial fields; resolve using trusted revision ordering. |
| **Backup**                       | SOURCE BASELINE | Google Drive on PC + independent Supabase/Postgres recoverable backup; schedule and implementation PROPOSED. |

# 2. Component architecture

The project uses a feature-first architecture. Inside each feature, the dependency flow is:

```text
services → providers → ui
```

- **Services:** feature business logic, validation, repository/database access, sync commands and stable operation results. Services may use `core` infrastructure but must not depend on UI widgets.
- **Providers:** Riverpod providers/notifiers that expose service results, loading states, error states, offline status and user-intent commands to the UI.
- **UI:** Flutter screens and widgets that render provider state and dispatch actions through providers. UI must not directly write to databases, ledgers or Supabase.

Cross-feature infrastructure remains in `core/`: database, accounting, sync, security, errors, utilities and reusable widgets. Reporting reads locally rebuilt projections; uploaded events remain the sync authority, never client-submitted absolute balances.

The application uses **Lucide Icons** as its standard icon library. New screens and reusable widgets should use Lucide icons rather than mixing unrelated icon families. Icons must communicate the action or status clearly, preserve consistent stroke weight and follow the shared theme color tokens.

The application uses **Inter** as its standard font family. New widgets should inherit typography from `AppTheme` and should not introduce a different font family. Financial amounts, weights and rates should use Inter with tabular numeric alignment where supported.

No screen directly mutates ledger totals. Each financial action must pass through a feature service, which validates the operation and commits the required journal, local state and sync outbox entry atomically.

## 2.1 State management — Riverpod

Riverpod is the required state-management solution for the application. Every feature must define its providers inside that feature's `providers/` folder; providers must not be declared inside UI files.

- Use `Provider` for service and dependency wiring.
- Use `FutureProvider` and `StreamProvider` for asynchronous reads and database projections.
- Use `Notifier` or `AsyncNotifier` for user-intent commands and mutable feature state.
- Expose loading, success, empty, error, queued and conflict states explicitly.
- Wrap the application root with `ProviderScope` so providers can be overridden in tests.
- UI widgets use `ConsumerWidget` or `ConsumerStatefulWidget` and dispatch commands through Riverpod providers.
- Providers must call feature services; they must not directly write database rows or bypass accounting and sync rules.
- Do not use ad-hoc global singletons or widget-local `setState` for business state.

# 3. Feature-first folder map

```text
lib/
├── main.dart
├── app/
│   ├── app.dart
│   ├── router/
│   ├── theme/
│   └── shell/
├── core/
│   ├── database/
│   ├── accounting/
│   ├── sync/
│   ├── security/
│   ├── errors/
│   ├── utils/
│   └── widgets/
├── features/
│   ├── authentication/
│   │   ├── services/
│   │   ├── providers/
│   │   └── ui/
│   ├── dashboard/
│   │   ├── services/
│   │   ├── providers/
│   │   └── ui/
│   ├── coal_deals/
│   │   ├── services/
│   │   ├── providers/
│   │   └── ui/
│   ├── purchases/
│   ├── sales/
│   ├── parties/
│   ├── trucks_drivers/
│   ├── dispatch/
│   ├── weighbridge/
│   ├── payments/
│   ├── bank_cash/
│   ├── expenses/
│   ├── owner_drawings/
│   ├── reports/
│   ├── receipts/
│   ├── backup_restore/
│   └── settings/
└── shared/
    ├── models/
    ├── constants/
    └── extensions/
```

Every feature follows the same `services/`, `providers/`, `ui/` convention. Shared models and constants belong in `shared/`; cross-feature technical capabilities belong in `core/`. There is no required global `domain/` or `data/` layer and no per-feature `presentation/`, `application/`, `domain/` or `data/` folder.

# 4. Business entity and aggregate design

| **Aggregate**          | **Identities / essential fields**                                                | **Key invariants**                                                                   |
|------------------------|----------------------------------------------------------------------------------|--------------------------------------------------------------------------------------|
| **Dealer/device**      | dealer_id, device_uuid, device_prefix, next_local_seq, go_live_date              | Prefix unique across installations; one dealer identity; device creation controlled. |
| **Party**              | id, dealer_id, normalized_name, phone, email?, address, notes, archived_at       | Unified role; stable UUID; no automatic name-based merge.                            |
| **Truck/driver**       | UUID, plate_number; driver name/contact; active flag                             | Reusable records; referenced masters archived not hard deleted.                      |
| **Deal**               | id, immutable display_no, purchase_id?, sale_id?, status, revision               | At most one active posted purchase and one active finalized sale per logical deal.   |
| **Purchase**           | UUID, deal_id, supplier_party_id, purchased_MT, rate, cost, purchase_date, mine? | Confirmed purchase creates inventory + party obligation; draft unposted.             |
| **Sale**               | UUID, deal_id, customer_party_id, billable_MT, rate, total, mine_no, sale_date   | Manual finalize; sale status distinct from payment and dispatch status.              |
| **Weighment/delivery** | UUID, deal_id, event_ts, net_MT, gross/tare?, evidence_source, confirmed         | Sale finalization confirms delivery from its explicitly entered delivered weight; no fabricated weighment. Shortage is reviewed in that confirmation. |
| **Account**            | UUID, type CASH/BANK, bank identifiers?, currency, archived flag                 | Cash in Hand singleton; IBAN/name/number/label required on BANK.                     |
| **Payment**            | operation_id, party_id, account_id, deal_ref?, direction, amount, dates          | One account per voucher; optional deal association; no double posting.               |
| **Expense/drawing**    | UUID, expense_lines, direct_deal_id?, account_id, posting_date; owner_drawing    | Paid-only expenses; owner drawings never P&L cost.                                   |
| **Journal**            | entry UUID, operation UUID, posting_date, reversal_of?, lines                    | Debits=credits; after posting append-only; correction by linked reversal.            |
| **Sync events**        | event_uuid, aggregate_uuid, device_uuid, payload, deps, status                   | Transactional outbox/inbox dedup; acknowledgements and retry state.                  |

# 5. Financial posting rules — accounting engine

The signed unified party net is a projection for dealer UX, while the underlying double-entry ledger preserves asset, liability, revenue, equity and contra accounts. One business operation results in one logical journal/voucher with all linked sub-movements atomically committed. Do not post a party ledger row twice merely because it is represented in both an event log and GL projection.

| **Command**                 | **Debit / increase**              | **Credit / decrease**             | **Party net movement**   |
|-----------------------------|-----------------------------------|-----------------------------------|--------------------------|
| **ConfirmPurchase**         | Virtual Coal Inventory            | Supplier payable control          | − purchase total         |
| **FinalizeSale**            | Customer receivable               | Sales revenue                     | \+ sale total            |
| **FinalizeSale COGS**       | COGS                              | Virtual Coal Inventory            | No separate party effect |
| **ReceivePayment**          | Owned bank or cash                | Receivable / advance control      | − received amount        |
| **MakePayment**             | Payable / advance control         | Owned bank or cash                | \+ paid amount           |
| **PaidGeneralExpense**      | General operating expense         | Owned bank or cash                | None                     |
| **PaidDirectCost pre-sale** | Virtual Coal Inventory            | Owned bank or cash                | None                     |
| **InternalTransfer**        | Destination owned account         | Source owned account              | None                     |
| **OwnerDrawing**            | Owner drawings (contra equity)    | Owned bank or cash                | None                     |
| **ReverseVoucher**          | Exact inverse of original journal | Exact inverse of original journal | Negates original once    |

**INV-01 — Inventory and COGS \[Proposed - approval needed\]** (v5 FN-12)

Cost basis allocated to one truckload virtual inventory lot on purchase, inclusive of directly attributable landed costs. On finalized sale release attributable cost to COGS once. Late cost after sale adjusts COGS via an auditable voucher; do not double-expense deal aggregate.

**INV-02 — Dealer-borne shortage \[Confirmed — CT-063/064 and owner update 1 November 2026\]** (v5 OP-04/05)

Difference = max(0, purchased_MT − explicitly entered delivered sale_MT). Review this difference in sale confirmation, recognize dealer loss at approved purchase cost per MT, leave supplier/customer ledgers unchanged, and reclassify rather than duplicate COGS. A previously confirmed delivery must match the sale weight.

**INV-03 — Separate purchase and sale collections \[Proposed - approval needed\]** (derive from v5 FN-05)

Technical clarification for review: a deal has both supplier payable and customer receivable, so keep separate purchase-payment and sale-collection projections when payment references are used. A single ambiguous deal-level Paid badge must be labeled with its side; v5 confirms that unreferenced payments affect neither side’s deal-specific status.

**INV-04 — Paired reversal \[Confirmed\]** (v3 \#2–6)

Posted financial mutations only through compensating reversal/reissue operations. Immutable original, reversal_of reference, correction reason, actor, timestamp, and current open-period posting.

# 6. Transaction state machines

| **Aggregate**        | **Allowed states / transitions**                                                                                                                                      |
|----------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| **Deal**             | Draft (no financial posting) → PendingSale (purchase posted) → Completed (sale posted); correction/reversal carried as audit link, not hard delete.                   |
| **Payment**          | DraftInForm → LocallyCommitted → SyncQueued → SyncAcknowledged; FailedRetryable/Conflict hold for exceptional sync, never duplicate a journal.                        |
| **Receipt document** | Unavailable when sale data missing; PurchaseOnly once purchase confirmed; SaleOnly and Combined once sale fields exist. Render/print never a posted state transition. |
| **Expense**          | Paid voucher posted atomically with one owned-account reduction; no unpaid status in current feature scope.                                                           |
| **Period**           | Open → Closed. Posted closed-period events remain immutable; adjustments post to an open period.                                                                      |
| **Backup**           | NotSelected → Selected → Validated → Confirmed → Restored; failed validation cannot restore.                                                                          |

# 7. Offline-first synchronization protocol (proposed design)

1.  Local command transaction: the feature service validates and writes the business record, balanced journal, projection change and immutable outbox operation in one SQLite transaction.

2.  Outbox record: operation_id UUID, aggregate_id UUID, event_type, schema_version, dealer_id, device_id, device_seq, created_local_at, dependencies\[\], payload hash, retry count, state.

3.  Push: authenticated batch to a transactional Supabase Postgres RPC/API; server enforces dealer isolation, dedups operation_id, checks dependencies/revisions, commits journal and domain event atomically.

4.  Ack: server returns per-operation authoritative commit ID/version and rejection reason; client marks outbox acked and updates read-model versions.

5.  Pull: client requests ordered events after a server-issued cursor/watermark, applies each event idempotently in a local transaction, and rebuilds derived projections.

6.  Conflict: draft/profile changes use revision-aware field-level policy where safe; posted financial events must be rejected or resolved through new compensating operations, never a newer clock overwrite.

7.  Reconnect behavior: retries use bounded backoff; stale/device-clock timestamps are never sufficient authority for financial edits; conflict/error states remain visible and actionable.

8.  Restore interactions: require coordinated version checks and reconciliation of unsent operations; an older backup may not silently replace more recent server or device history.

## 7.1 Example event envelope (proposed)

{ "operation_id": "\<uuid\>", "dealer_id": "\<uuid\>", "device_id": "\<uuid\>", "aggregate_id": "\<uuid\>", "event_type": "payment.received", "schema_version": 1, "base_revision": 12, "occurred_at": "ISO-8601", "posting_date": "YYYY-MM-DD", "dependencies": \[\], "payload": { ... } }. Server response includes status = applied \| duplicate \| rejected \| conflict; server_event_seq; server_revision; error_code.

# 8. Numbering and duplicate safety

- Internal deal/document/voucher primary keys are UUIDs created locally before the initial transaction.

- Provision an installation-unique device prefix, e.g. DSK, MOB, DSK2; format display number as D-\<prefix\>-\<zero-padded local counter\>. Never use a generic DSK prefix on two desktop installations.

- Allocate local sequence in one SQLite transaction; unique index on (dealer_id, deal_display_no). Server rejects accidental duplicates and offers explicit repair before document issuance; no silent renumbering of issued receipts.

- Maintain unique indexes for operation_uuid, journal_uuid and incoming event UUID. Check and return original successful response when operation is replayed.

# 9. Data types, dates, and migrations

| **Type**            | **Recommended implementation**                                                                                                                    |
|---------------------|---------------------------------------------------------------------------------------------------------------------------------------------------|
| **Money**           | Decimal-safe fixed currency precision NUMERIC(18,2), or integer paisa minor units; never compute posted totals using binary float.                |
| **Weight**          | Decimal MT with suggested NUMERIC(14,3), nonnegative and validated; never infer billable/delivered quantities.                                    |
| **Rate per MT**     | NUMERIC(18,2) suggested; amount = quantity × rate rounded by consistently specified rule.                                                         |
| **Dates**           | purchase_date, sale_date, accounting_effective_date, cash_movement_date, weighment_timestamp, created_at, recorded_at kept distinct.              |
| **Timezone**        | Use Asia/Karachi for business-local period labeling (proposed default). Store event timestamps as UTC instants and dates as business local dates. |
| **Go live**         | Global cutoff; opening balances via immutable balanced vouchers; prevent double migration of old transactions.                                    |
| **Database schema** | Versioned Drift and SQL migrations, indexes on party/deal/date, unique operation ID, journal balance checks.                                      |
| **Retention**       | No hard delete of posted GL/events; archives/tombstones for mutable master/draft records only.                                                    |

# 10. Suggested Supabase PostgreSQL transactional boundaries

- RLS on every dealer-owned table; account auth.users.id bound to dealer owner ID or scoped membership. Never use client-supplied dealer_id as authority.

- Post financial events only via a narrowly scoped transaction API/RPC that validates actor ownership, balance constraints, base revision, period lock, and journal balance.

- Transfer and sale-with-immediate-receipt must be all-or-nothing in one database transaction; retry preserves original op UUID and original result.

- Define explicit versioned responses for applied, duplicate, conflict, insufficient_funds, locked_period, invalid_reference, forbidden, and temporarily_unavailable.

- Project party net and account balances using journal-derived views/materialized projections with deterministic reconstruction; reconcile projections against source event ledger.

# 11. Backup, restore, deployment and observability

- Versioned snapshot/export includes database schema version, manifest/checksums, journal/event integrity, and linked business data. Do not export plaintext password/PIN verifiers.

- Google Drive desktop backup requires explicit provider/app authorization; independent Supabase/Postgres restore capability cannot be just a live synchronized table.

- Restore requires validation and clear data-loss boundary; backup current live state first; lock or reconcile other devices, then rebase unsynced outbox safely.

- Use per-environment Supabase project and restricted service keys; builds never embed service_role secrets.

- Observe operation_id, aggregate_id, sync cursor and failure_code; redact PII/credentials from logs; instrument idempotency and balance-integrity alerts.

# 12. Architectural acceptance gates and unapproved details

- All money-affecting use cases prove invariant: journal debits = credits; projection delta matches ledger; retries do not alter totals.

- Offline creation on two installations with same OS yields distinct deal identifiers and human-readable numbers.

- A full immediately paid sale commits sale, COGS, and linked receipt as one operation; an unreferenced later receipt leaves deal Paid/Partial/Unpaid unchanged.

- Concurrent editing of posted journal values cannot be resolved through LWW or direct UPDATE.

- Cross-month inventory remains capitalized until the matching sale recognition; current-period corrections retain original references.

- Open decisions: exact GL chart of accounts and expense capitalization edge cases; secure prefix provisioning strategy; sync batch size/conflict resolution UI; backup restore provider; security recovery policy.
