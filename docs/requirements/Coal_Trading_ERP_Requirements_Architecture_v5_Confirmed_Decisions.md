**COAL TRADING ERP**

Consolidated Business Rules  
& Technical Architecture

Version 5 — Four Decisions Confirmed \| 23 October 2026

Input sources: “Business System Requirements (1–44)” and “Coal Trading System Architecture and Business Rules — v3 (1–30)”.

**STATUS: FOUR PRIORITY DECISIONS APPROVED — OTHER PROPOSED DEFAULTS PENDING REVIEW**

Purpose: consolidate the earlier 44 requirements and v3 business rules, retain the complete v4 architecture, and incorporate four explicit dealer approvals. The revisions distinguish transaction entry from receipt printing, confirm safe deal numbering, define payment-state behavior, and separate owner drawings from business expenses. All other proposed defaults remain proposals until approved.

## Reading guide

| **Label**        | **Meaning**                                                                                   |
|------------------|-----------------------------------------------------------------------------------------------|
| CONFIRMED        | Directly supported by the uploaded requirements, including later revisions.                   |
| PROPOSED DEFAULT | Recommended completion of a missing rule; adopt only after dealer review.                     |
| OPEN / DECISION  | An ambiguity or conflict that needs explicit final approval; a preferred default is provided. |

## Executive assessment

The dealer has approved device-prefixed UUID-backed deal numbers, three receipt/print formats (purchase, sale, combined) rather than sale-only entry, deal-specific payment-status behavior, and owner drawings as an equity movement. These replace the relevant open items from v4. Draft/reversal rules, paid-only expenses, virtual inventory and COGS, and protected offline financial events remain baseline requirements. Further recommendations remain marked as proposals.

# 1. Decision precedence and critical reconciliation

Precedence: where the newer v3 explicitly replaces an earlier answer, the newer instruction governs. Recommendations below fill missing details without silently changing stated decisions.

| **Conflict or ambiguity**                                             | **Recommended resolution**                                                                                                                                                                                                   |
|-----------------------------------------------------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Old two-account split vs. v3 \#20                                     | NO split-payment UI. User enters two distinct payment vouchers if paying from two accounts. Each voucher updates ledger and its selected account only once.                                                                  |
| Old multiple attempts vs. v3 \#8                                      | Multiple delivery/transaction attempts removed from current scope. Keep one primary load/unload process per deal.                                                                                                            |
| D1, D2 numbering vs. v3 \#9/#24/#27                                   | APPROVED: UUID internal IDs + device-prefixed permanent readable deal numbers. Prefix must be unique per app installation; D-DSK-000001 / D-MOB-000001 are examples, with distinct assigned prefixes for additional devices. |
| v3 \#12 defines every voucher date as cash-movement date              | Financial records need an accounting/effective date even without cash movement. Use separate dates for purchase, sale, weighment, recognition and actual money movement.                                                     |
| Field-level LWW vs. posted financial immutability                     | Restrict last-write-wins to safe non-financial draft/profile fields; use append-only financial events and reversals for posted records.                                                                                      |
| v3 \#23 dealer bears shortages vs. original \#26 party ledger changes | Shortage costs fall on dealer by default; do not automatically change supplier/customer balances. A separately approved commercial adjustment is required for any party-ledger change.                                       |
| v3 \#27 “Purchase Only / Sale Only / Both”                            | CLARIFIED AND APPROVED: These are three selectable RECEIPT/PRINT views of the same deal, not purchase-only/sale-only/combined entry modes. No orphan Sale-Only entry flow. Both-sided print should be internal/authorized.   |
| Accrual accounting vs. expenses always paid                           | For current scope, general expenses are paid upon entry; expense recognition follows appropriate accounting date. Deferred/unpaid general expenses are out of scope unless policy changes.                                   |

# 2. Deal model and transaction lifecycle

**DL-01 Internal identities \[CONFIRMED\]** *v3 \#9, \#24*

Every business entity and event has an immutable UUID generated locally before saving, with globally unique synchronization operation IDs. Avoid user-visible UUIDs except in support/export diagnostics.

**DL-02 Deal/container semantics \[CONFIRMED\]** *v3 \#27; dealer clarification 23 Oct 2026*

One logical truckload deal has a stable deal UUID and may contain one active recorded purchase and one linked active finalized sale, alongside separately linked expenses, vouchers, weighments, dispatches and reversal history. “Purchase Only / Sale Only / Purchase + Sale” are receipt-display options, NOT three entry modes. A reversal never deletes the historical transaction.

**DL-03 Transaction entry vs. receipt formats \[CONFIRMED\]** *dealer clarification 23 Oct 2026*

A new deal is entered through the purchase workflow (Draft until committed, then Pending Sale). Sale completion records the sale against the same purchased deal. DO NOT create a Sale-Only transaction-entry workflow because the dealer meant SALE-ONLY RECEIPT. The document/print workflow has exactly three selectable formats: Purchase Only, Sale Only, or Purchase + Sale Combined. All formats read existing deal data, do not create further purchases or sales, and do not alter ledgers.

**DL-04 States and posting \[PROPOSED DEFAULT\]** *base \#3/#7, v3 \#1–3*

Draft = unposted, fully editable, discardable. Pending = purchase committed, sale incomplete. Completed = sale committed. Reversed/Cancelled = separately identified audit condition, not silent deletion. Record payment state separately from deal/sale state.

**DL-05 Purchase amount \[PROPOSED DEFAULT\]** *base \#1–2, v3 \#21*

Supplier, truck, date, purchased weight, rate/MT and dealer-paid relevant charges are required as defined by business. Dealer enters rate and weight as price inputs; the application calculates the monetary total as weight × rate. Purchase confirmation posts virtual-inventory asset and party payable.

**DL-06 Sale completion \[PROPOSED DEFAULT\]** *base \#4/#27, v3 \#22*

Require existing purchase/cost basis, customer, Mine No., sold weight and sale rate/MT, with manual confirmation. Never infer sold weight from purchase weight. Confirming a sale posts revenue/party receivable and releases allocated inventory cost to COGS.

**DL-07 One truckload/one customer \[CONFIRMED\]** *base \#5, v3 \#8*

Retain one customer and one standard loading/unloading cycle per deal. The former optional multiple-delivery-attempt feature is removed. Do not silently split one truckload across several customer sales.

**DL-08 Numbering policy \[CONFIRMED\]** *base \#7; v3 \#9/#24; dealer approval 23 Oct 2026*

Internally identify deals, vouchers and business events with immutable UUIDs. Assign permanent, human-readable offline-safe deal numbers from a unique provisioned per-installation prefix and increasing local sequence: e.g., D-DSK-000001 and D-MOB-000001 for the first uniquely identified desktop/mobile installations. If another device uses the same platform, provision a DISTINCT prefix (e.g., D-DSK2-000001) rather than reuse D-DSK. Enforce database uniqueness; do not renumber issued receipts after synchronization. All three receipt formats show the SAME deal number and a different document heading.

**DL-09 Calculated precision \[PROPOSED DEFAULT\]** *recommended*

Recommend quantity NUMERIC(14,3) MT; rate NUMERIC(18,2) PKR/MT; posted money NUMERIC(18,2) PKR; round once to two decimal PKR (half-up) consistently in app/server, not floating-point currency calculations. Store original input and posted amount.

# 3. Ledger, payments, opening balances and accounting

## 3.1 Posting matrix (dealer perspective)

| **Operation**                   | **Debit / increase**             | **Credit / decrease**               | **Party signed-net effect**       |
|---------------------------------|----------------------------------|-------------------------------------|-----------------------------------|
| Confirmed purchase              | Virtual Coal Inventory           | Supplier obligation / payable       | Negative movement                 |
| Sale finalized                  | Receivable from party            | Sale Revenue                        | Positive movement                 |
| COGS on sale                    | Cost of Goods Sold               | Virtual Coal Inventory              | No direct additional party change |
| Payment received                | Owned Cash/Bank                  | Party receivable or advance control | Negative movement                 |
| Payment made                    | Party payable or advance control | Owned Cash/Bank                     | Positive movement                 |
| Paid general expense            | General Operating Expense        | Owned Cash/Bank                     | None                              |
| Paid direct landed cost, unsold | Virtual Coal Inventory           | Owned Cash/Bank                     | None                              |
| Internal transfer               | Destination Owned Account        | Source Owned Account                | None                              |
| Owner personal withdrawal       | Owner Drawings / Equity          | Owned Cash/Bank                     | None                              |

Note: The unified signed party balance is a dealer-facing net view. Underlying receivable/payable and advance accounting should remain traceable; showing one net amount is not itself a legally approved setoff. Exact GL control design is recommended, not separately specified by the original user.

**FN-01 Signed party ledger \[CONFIRMED\]** *base \#9/#11–12, v3 \#17*

Signed net balance = opening signed balance + finalized sales − purchases − receipts + supplier/party payments + approved adjusting movements. Positive = receivable; negative = payable/advance net position; zero = settled.

**FN-02 Opening migration \[PROPOSED DEFAULT\]** *base \#9–10, v3 \#16–19*

One go_live_date, per-party signed opening balance, per-owned-account opening balance, and any unsold coal inventory opening positions. Post each opening voucher with balancing equity/opening-clearing entries so total debits equal credits. Avoid normal historic entries dated before go-live.

**FN-03 Post-setup opening corrections \[CONFIRMED\]** *v3 \#19*

Opening vouchers are immutable after acceptance. Correct by linked opening-adjustment vouchers, with reason, actor, device ID, original reference and posting date. Closed-period corrections post in the current open period.

**FN-04 Unified payments and optional deal reference \[CONFIRMED\]** *base \#12; v3 \#7/#20; dealer approval 23 Oct 2026*

Each posted payment creates ONE voucher linked to exactly one selected owned cash/bank account and one unified party ledger. Its amount affects both the owned account and signed party balance exactly once. Deal reference is OPTIONAL: when present it also contributes to that deal’s payment status; when absent it updates only the owned account and the unified party ledger, with NO change to any specific deal’s payment status. Default to the current deal when payment is entered directly within sale finalization, without requiring separate invoice-allocation steps.

**FN-05 Deal payment status \[CONFIRMED\]** *base \#7/#11; dealer approval 23 Oct 2026*

Deal-level Paid / Partial / Unpaid is derived ONLY from actual, unreversed payments explicitly associated with that specific deal, including immediate sale-time receipts. Payment total \>= amount due -\> Paid (excess remains an advance, not revenue); payment total \> 0 and \< due -\> Partial; no linked payments -\> Unpaid. A later unreferenced payment changes the unified party net balance and the selected financial account but leaves ALL individual deal statuses unchanged, even if the party net reaches zero. A later explicitly deal-referenced payment may update that deal status.

**FN-06 Immediate-payment sale \[CONFIRMED\]** *v3 \#7; dealer approval 23 Oct 2026*

When the dealer manually finalizes a sale and records immediate receipt, save sale, revenue/COGS posting and its explicitly linked received-payment voucher as one atomic operation. A full amount received at finalization -\> Paid; a positive part received -\> Partial; zero received -\> Unpaid. Record sale and payment as distinct auditable sub-events; sale revenue is not posted twice, and receipt reduces the unified party balance once. Without an immediate receipt, completing the sale does NOT mark Paid.

**FN-07 Two tries, not a split voucher \[CONFIRMED\]** *base \#14, v3 \#20*

Do not implement multi-account allocation inside one payment. The dealer may make two sequential payments, each from one source account, both referencing the same party/deal where relevant. Insufficient available funds block each payment.

**FN-08 Advances and overpayments \[PROPOSED DEFAULT\]** *base \#11*

Allow amounts greater than current signed outstanding, subject to available owned-account funds. Preserve full voucher and resulting signed net balance. Identify the payment as an advance/overpayment in reports where appropriate without silently modifying deal terms.

**FN-09 Cheque bounce \[PROPOSED DEFAULT\]** *base \#13, v3 \#30*

A cheque is recorded as an immediate bank/cash movement per the chosen simple workflow. If returned, create a linked reversal of both the owned account and party-ledger effects; no deleting or editing the original. Closed periods use a current-period reversing voucher.

**FN-10 Paid-only expenses \[PROPOSED DEFAULT\]** *base \#15–18, v3 \#4/#15*

For current scope every new itemized expense is Paid and must specify its paying account; do not generate Unpaid expense/payable statuses. General expenses need no deal_id; direct expenses are tied to a deal. Cost recognition and settlement dates remain recorded for period reporting.

**FN-11 Owner drawings \[CONFIRMED\]** *base \#17; dealer approval 23 Oct 2026*

Dealer personal withdrawals must be recorded as Owner Drawings (equity reduction), NOT General Business Expense, direct deal cost or COGS. Record one dated drawing voucher against one dealer-owned cash/bank account; reduce that account once and increase the Owner Drawings debit/equity contra balance, with reason/notes optional. Drawings never reduce net profit or alter any supplier/customer party ledger. Provide a distinct Owner Drawings entry/action under Bank & Cash rather than hiding it inside expense categories.

**FN-12 Virtual inventory & cost \[PROPOSED DEFAULT\]** *base \#16/#24, v3 \#21–22*

At purchase, capitalize purchase cost plus directly attributable landed costs to virtual inventory. On sale finalization, move matched cost from inventory to COGS. If dealer freight is recorded after sale, post a linked COGS correction, not a second gross cost; never double-count direct expense summaries.

**FN-13 Net business profit \[PROPOSED DEFAULT\]** *base \#18–20*

Report operating net profit as recognized revenue minus COGS, recognized general operating expenses and separately recognized operational losses/adjustments. Never count purchase expenses twice or include personal drawings as expenses. Period recognition follows posting and matching rules.

**FN-14 Backdated corrections \[CONFIRMED\]** *v3 \#2–6*

Direct edits allowed only on unposted drafts or specifically authorized non-financial metadata in open periods. Any posted amount, rate, weight or financial effect is corrected by reversal and re-issue; closed periods use current-period adjustments with an original event reference.

# 4. Transport, weighment, shortage and delivery

**OP-01 Reusable master records \[PROPOSED DEFAULT\]** *base \#23*

Maintain reusable truck and driver master records for lookup on repeated visits; stable UUIDs and archived/deactivated flags rather than destructive deletion when referenced. Suggested truck number + driver name/phone mandatory; transporter and other details optional.

**OP-02 Weighment schema \[PROPOSED DEFAULT\]** *base \#25*

Every weighment records actual net weight and time with an event identifier. Recommend gross and tare when available, net = gross − tare; if direct net is entered, record measurement source and require nonnegative value. Origin/destination measurements remain distinct records, not assumed equal.

**OP-03 No multiple delivery attempts \[CONFIRMED\]** *v3 \#8*

One intended loading/unloading cycle and one customer per deal; do not design a multi-attempt delivery feature. Correct measurement errors via append-only correction records as needed.

**OP-04 Dealer-borne shortage \[PROPOSED DEFAULT\]** *v3 \#23*

Dealer bears any actual verified shortage. Show expected vs verified delivered quantity, shortage = MAX(0, expected − delivered). A difference first produces a review item; only a confirmed event posts a recognized operational loss or commercial pricing adjustment. No automatic supplier/customer ledger adjustment.

**OP-05 Shortage valuation without duplication \[PROPOSED DEFAULT\]** *base \#26, v3 \#21–23*

Value dealer-borne physical loss at attributable cost per MT (including allocated landed costs where relevant), not at assumed sale margin. If cost was already released to COGS, reclassify rather than expense the same units twice. Any customer invoice price adjustment must be a separate sale correction.

**OP-06 Revenue/weight finalization \[PROPOSED DEFAULT\]** *base \#4/#27*

Recommended: sale finalization records agreed billable weight and rate, while actual delivery weight remains a separate later verified event. Differences trigger reviewed sale-reversal/adjustment vouchers when contract price is weight-based; never silently rewrite finalized invoices.

# 5. Dates, accounting periods and reporting

**DT-01 Distinct date semantics \[PROPOSED DEFAULT\]** *v3 \#12–14*

Each posted financial operation has an accounting_effective_date (voucher date). A purchase also has purchase_date; a sale has sale_date/finalized_at; weighments have event timestamp; payments have actual funds_movement_date. Do not define every voucher date as a cash-flow date when no money moved.

**DT-02 Reporting scopes \[PROPOSED DEFAULT\]** *base \#43, v3 \#13–14*

Deal/Purchase Reports default to purchase_date per original choice; Sales Reports use sale recognition/sale_date; operational dispatch/weight reports use actual event date; Bank/Cash Reports use movement date; paid general expenses use expense posting date; P&L uses recognition period. Clearly label active scope.

**DT-03 Monthly close \[PROPOSED DEFAULT\]** *base \#19/#21, v3 \#5–6*

Business timezone defaults to Asia/Karachi. Reports use local calendar months. Period close prohibits direct changes to posted amounts, dates and rates; reverse/correct in a current unlocked period while preserving historic effective and original dates.

**DT-04 Go-live migration cutoff \[PROPOSED DEFAULT\]** *v3 \#16–19*

One global go_live_date; block ordinary historic transactions before it. Legacy pending coal loads enter as explicit opening inventory/deal imports; a legacy obligation must not be imported both as signed opening balance and as a new purchase.

# 6. Offline-first architecture, sync and security

**SY-01 Local and cloud stores \[PROPOSED DEFAULT\]** *base \#29–32*

Propose Drift over SQLite on Windows and Android for local offline transactions; Supabase PostgreSQL is the remote database and Supabase Auth handles initial account access. Authentication alone does not grant unrestricted read/write access: enforce RLS/user scoping and server validations.

**SY-02 Outbox/events \[PROPOSED DEFAULT\]** *v3 \#9–11*

Business event and its local outbox record commit together in one SQLite transaction. Every outbox operation uses an immutable operation UUID, entity UUID, type, payload, dependency IDs, device ID, local timestamp and retry status. Postgres must reject duplicate operation UUIDs.

**SY-03 Append-only financial events \[CONFIRMED\]** *v3 \#10*

Synchronize event inserts/corrections, not absolute party balances or stock totals. Locally compute projections deterministically from opening entries and committed events; rebuilding/reconciling projections must not post new transactions.

**SY-04 Safe conflict policy \[PROPOSED DEFAULT\]** *v3 \#3/#11*

Field-level LWW only for independent mutable non-financial profile/draft fields, with revisions and a deterministic server-approved resolution order. Posted financial records, finalized sale amount/weight/rate and ledger journals NEVER use LWW; use compensating events or explicit conflict review. Avoid trusting unsynchronized device clocks alone.

**SY-05 Atomic linked postings \[PROPOSED DEFAULT\]** *v3 \#10*

A receipt/payable settlement, account debit/credit, COGS release, reversal and two-sided internal transfer must be all-or-nothing per operation. Use local DB transactions and a server-side PostgreSQL transaction/RPC or equivalent transactional API for sync confirmation.

**SY-06 Convergence and deletion \[PROPOSED DEFAULT\]** *recommended*

Use revision/operation watermarks, retry/backoff, dependency ordering and tombstones for removed drafts/archived masters. Avoid hard deletion of posted financial history. Remote restore requires a rebase/reconciliation of offline queues rather than reuploading stale transactions blindly.

**SY-07 PIN and recovery default \[PROPOSED DEFAULT\]** *base \#36, v3 \#25*

PIN remains 6 digits, non-expiring, device-local. Recommend 5 wrong attempts → device lockout until successful online email/password reauthentication, then locally reset PIN. Forgot password via verified Supabase Auth email reset. Auto-lock after 10 minutes of inactivity; protect PIN verifier in platform-secure storage; never save plaintext PIN.

**SY-08 Offline access \[PROPOSED DEFAULT\]** *base \#29–32*

After successful initial online authentication/device setup, permit ordinary offline work and local PIN unlock. If PIN lockout requires reauthentication, restoration of access may need internet; explain that exception rather than claiming fully offline password recovery.

**SY-09 Dual backup \[PROPOSED DEFAULT\]** *base \#34–35, v3 \#34–35*

Use locally consistent versioned business snapshots; upload encrypted exports to user-authorized Google Drive on PC when connected, and maintain an independently restorable PostgreSQL backup/export or supported database-backup service. A live Supabase database is NOT itself a backup.

**SY-10 Backup/restore safety \[PROPOSED DEFAULT\]** *recommended*

Recommend daily backup when connected plus manual backup, retention 7 daily + 4 weekly + 6 monthly, integrity checksum, schema version, export encryption, test restores. Before restore, back up current state, preview data-loss boundary, validate source, obtain confirmation, restore atomically and reconcile offline devices.

# 7. Master data, documents and interface rules

**MD-01 Party data \[PROPOSED DEFAULT\]** *base \#37–38, v3 \#26*

Respect the newest explicit change: Email is OPTIONAL. Existing earlier mandatory rule continues for name, phone, address and notes unless deliberately amended. RECOMMEND making Notes optional too, since required notes can produce meaningless filler; this is a proposal, not a silent change.

**MD-02 Party duplicate safety \[PROPOSED DEFAULT\]** *base \#38*

Use normalized party-name comparison to show possible duplicate matches, but do not silently merge profiles or use names as primary keys. Stable party UUID and deliberate duplicate review; historical ledger references never change on name edits.

**MD-03 Bank fields \[PROPOSED DEFAULT\]** *base \#39*

Bank Name, Account Number, Account Label and IBAN are REQUIRED; Branch optional. Store identifiers as text (preserve leading zeros); validate IBAN format/check digits when provided. Cash in Hand is a system account and does not require bank-only identifiers. Account Title and Notes can be optional.

**MD-04 Deal receipts and confidentiality \[CONFIRMED\]** *base \#41; v3 \#28; dealer clarification 23 Oct 2026*

Provide a PRINT / PDF DOCUMENT SELECTOR for the SAME deal with EXACTLY THREE views: (1) Purchase Only — known supplier, purchase date, truck, mine/weight/rate/total and other recorded purchase details; (2) Sale Only — known customer, sale date, truck, agreed billable weight/rate/total and other recorded sale details; (3) Purchase + Sale Combined — both recorded sides together with approved totals/costs. Use the immutable deal number on every view; document variant is differentiated by the printed title, not an extra deal or transaction. Permit purchase-only printing once purchase is recorded; enable sale-only/combined sale details only when actually recorded, otherwise disable or show missing-data notice. NEVER fabricate missing fields or change accounting when printing. Treat Combined as INTERNAL/explicitly authorized because it exposes supplier cost alongside customer selling price; default customer-facing print to Sale Only.

**MD-05 Report export and receipt printing \[PROPOSED DEFAULT\]** *base \#42–43; dealer clarification 23 Oct 2026*

Support PDF and XLSX export for major reports, including filters/period/totals. Provide PDF/print output for all three confirmed purchase/sale/combined deal receipt views with consistent branding and the immutable deal reference. Report and receipt output must be read-only; generated documents do not create new purchase, sale, payment, or expense events. Printing date and accounting date remain distinguishable where needed.

**MD-06 Branding and attachments \[PROPOSED DEFAULT\]** *base \#40/#44, v3 \#29*

Business name and logo are configurable later. “No receipt scans/images/attachments” applies to business transaction evidence; a single optional application/business logo is an explicit branding exception, not a general attachments module.

**MD-07 Mobile/desktop parity \[PROPOSED DEFAULT\]** *base \#29*

Same business rules, data validation and reporting abilities on desktop and Android, using layouts appropriate to each form factor. Device-specific capabilities (Google Drive desktop folder selection, printing) may use platform-native equivalents.

# 8. Recommended conceptual data model

The following is a logical specification, not a mandatory physical SQL schema. Exact names and constraints should be chosen during implementation.

| **Entity / table**                             | **Purpose and high-level invariants**                                                                                                                                                                                         |
|------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| dealer_profile, settings, devices              | Single owner; business timezone/go-live date; device UUID and prefix; versioned business settings.                                                                                                                            |
| parties, drivers, trucks, bank_accounts        | Reusable master data; UUID keys; status/archival; bank fields and name duplication validation.                                                                                                                                |
| deals, purchases, sales                        | Deal UUID; one active posted purchase with optional linked posted sale; draft/pending/completed lifecycle; unique permanent per-device-prefixed deal number; receipt views are read-only document rendering, NOT entry modes. |
| weighments, dispatch_events, delivery_events   | Physical event time, observed weights, source, linked deal; no inferred confirmations.                                                                                                                                        |
| expenses, expense_lines, owner_drawings        | Paid-only expenses; direct/indirect type; optional deal reference for general expenses; personal drawings separate.                                                                                                           |
| payment_vouchers, internal_transfers           | UUID payment operation ID; one owned account per voucher; optional deal reference; linked unified party and account effects; original/reversal references; no deal-status effect without explicit deal linkage.               |
| journal_entries, journal_lines                 | Balanced double-entry operations; accounting date, original date, reversal_of, immutable after posting.                                                                                                                       |
| opening_vouchers, inventory_lots, allocations  | Opening equity balancing; virtual inventory assets, cost allocation and COGS mapping.                                                                                                                                         |
| outbox, inbox_dedup, sync_conflicts, audit_log | Idempotent event sync, retries, conflict workflow, actor/device metadata, immutable history.                                                                                                                                  |
| backup_manifests, accounting_periods           | Snapshot metadata/checksums, closure dates, status and adjustment windows.                                                                                                                                                    |

# 9. Acceptance scenarios for implementation

| **ID** | **Pass criterion**                                                                                                                                                                                             |
|--------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| AC-01  | Save draft purchase; delete draft. No party, GL, inventory or account balance changes.                                                                                                                         |
| AC-02  | Confirm purchase of 28 MT at agreed rate; create one inventory asset and one payable effect. Do not recognize COGS before sale.                                                                                |
| AC-03  | Finalize the corresponding sale; release matched virtual inventory cost to COGS exactly once.                                                                                                                  |
| AC-04  | Enter a paid direct freight cost; owned account decreases once; cost capitalizes if unsold or adjusts COGS if sold.                                                                                            |
| AC-05  | Cash/spot sale with full immediate payment: atomic sale + COGS + separately linked receipt; deal Paid, party balance cancels correctly without double revenue.                                                 |
| AC-06  | Post-sale payment with NO deal reference updates unified party signed-net balance and exactly one owned cash/bank account, but DOES NOT update the deal payment status.                                        |
| AC-07  | Make two separate payments from different owned accounts against one party; both are valid vouchers, neither is double counted.                                                                                |
| AC-08  | Attempt payment larger than an available cash/bank balance; block posting and leave balances unchanged.                                                                                                        |
| AC-09  | Overpay a party legally permitted amount; keep full signed-net advance with no duplicate sale/revenue.                                                                                                         |
| AC-10  | Bounce a cheque; generate linked current-period reversal, including the bank and party postings.                                                                                                               |
| AC-11  | Change finalized sale rate in open month; original journal reversed and replacement posted, not overwritten.                                                                                                   |
| AC-12  | Correct a prior closed-month sale; post adjustment to open period while preserving historic reports.                                                                                                           |
| AC-13  | Verify 30 MT purchased, 29 MT delivered, dealer responsible; review loss, post once, no automatic party-ledger adjustment.                                                                                     |
| AC-14  | Create a purchase and sale offline on two devices; both UUIDs and document numbers stay unique on synchronization.                                                                                             |
| AC-15  | Sync the same payment operation three times; cloud ledger records exactly one logical payment.                                                                                                                 |
| AC-16  | Edit a non-financial note on two devices while offline; resolve at field/revision level, never overwrite a posted rate or amount.                                                                              |
| AC-17  | Restore from valid older backup while another device has queued offline work; prevent old state or duplicate events from overwriting newer committed business records.                                         |
| AC-18  | Migration day: import party, bank and pending inventory balances once; ensure opening trial balance is balanced and pre-cutoff entries are blocked.                                                            |
| AC-19  | Purchase in September, sale in October: September inventory remains on balance sheet; October recognizes sale/COGS, adjusted by actual dates.                                                                  |
| AC-20  | Print Purchase Only, Sale Only and Purchase + Sale Combined for the SAME existing deal and SAME deal reference; no new deal or ledger entries; default customer-facing view excludes supplier cost and profit. |
| AC-21  | Create deals offline on multiple devices of the same type; provision unique device prefixes, produce no collisions in human-readable deal numbers or UUID keys after synchronization.                          |
| AC-22  | Enter an Owner Drawings voucher: reduce selected owned account once, post equity drawing, leave general expenses, profit, customer/supplier ledgers unchanged.                                                 |
| AC-23  | Partially pay at sale finalization -\> Partial. Pay remaining amount later with explicit deal reference -\> Paid. An unrelated/unreferenced ledger receipt must not alter this deal status.                    |
| AC-24  | Print purchase receipt when no finalized sale exists; sale/combined print must not create a sale and must respect available recorded fields.                                                                   |

# 10. Google Stitch / Flutter screen revisions

| **Screens**        | **Required revision from v3 and completion defaults**                                                                                                                                                                                       |
|--------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| 09, 11             | Purchase entry is not a Sale-Only entry mode; Draft vs Pending; mine number; calculated purchase; linked later sale completion; offline-safe permanent deal IDs. Three receipts are separate PRINT formats.                                 |
| 13–14, 38          | Reusable truck/driver records; timestamped net weighment; dealer-borne shortage review; no multi-attempt UI.                                                                                                                                |
| 16, 20–21, 35      | Unified signed ledger; OPTIONAL deal-linked payment reference; at-sale full/partial receipt determines deal status; post-sale unreferenced receipt does not; separate payments instead of a split-account payment voucher; cheque reversal. |
| 17–19, 28, 36      | Opening-balance setup for owned accounts; cash/account separation; required bank account no. and IBAN; transfer posting invariants.                                                                                                         |
| 22–23, 37          | Itemized always-paid expenses (remove Unpaid mode); owned paying account required; direct landed costs vs general overhead; Owner Drawings as SEPARATE Bank & Cash equity workflow.                                                         |
| 25, 32–34          | Virtual inventory, COGS, cash/transaction-date scopes, pending-deal inclusion rules and no invented profit/delivery.                                                                                                                        |
| 26, 29–31          | PIN recovery/lockout; daily backup/restore safety; metadata-only conflict LWW; draft-safe offline sync; business logo later.                                                                                                                |
| 27                 | Email optional; identify whether Notes requirement should be relaxed; name-based duplicate warning.                                                                                                                                         |
| Additional screens | Opening Balances & Go-Live; Driver/Truck Directory; Reversal & Adjustment; THREE receipt/print variants for one deal; Owner Drawings entry. Add print-selector action to Deal Details; sale-only receipt is NOT a new sale-entry screen.    |

# 11. Decision register: confirmed approvals and remaining proposed defaults

Confirmed by dealer on 23 October 2026: device-prefixed UUID-backed deal numbering, purchase/sale/combined receipt PRINT formats (not sale-only entry), optional deal references with explicit deal-status effects, and Owner Drawings as equity. Entries labelled PROPOSED DEFAULT below (PIN recovery, notes policy, backup retention and similar points) remain available for separate future approval.

| **Topic**                                      | **Preferred default**                                                                                                                                                         | **Impact**                                                                                                   |
|------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|--------------------------------------------------------------------------------------------------------------|
| Human deal number \[CONFIRMED\]                | Immutable UUID internally + permanent per-installation unique D-DSK / D-MOB style human reference, never renumbered after sync.                                               | Approved device-safe numbering; extra same-type devices get unique installed-device prefixes.                |
| Receipt type vs entry mode \[CONFIRMED\]       | Purchase Only, Sale Only, Purchase + Sale Combined are PRINT/RECEIPT variants for the SAME deal, not three transaction entry modes.                                           | Removes the proposed Sale-Only entry. Combined receipt is internal/authorized by default.                    |
| Money/weight dates                             | Distinct accounting date, cash movement date, sale date and weighment date.                                                                                                   | Clarifies v3 \#12 cash-date wording.                                                                         |
| Deal payment statuses \[CONFIRMED\]            | Immediate sale-linked full receipt -\> Paid; partial -\> Partial; no linked payment -\> Unpaid. Later unreferenced payment affects party and bank/cash only, NOT deal status. | Approved optional deal references and exact status behavior; later deal-linked payment can update that deal. |
| General expenses vs personal use \[CONFIRMED\] | Personal withdrawals = Owner Drawings (equity), separate from expense entries and never deducted from operating net profit.                                                   | Approved dedicated Bank & Cash workflow with auditable account movement.                                     |
| Posted record conflict policy                  | No LWW for posted financial operations; revisions and compensating vouchers.                                                                                                  | Restricts v3 \#11.                                                                                           |
| Dealer-borne shortage                          | Valued at attributable cost; approved event adjusts inventory/COGS, not party ledgers automatically.                                                                          | Reconciles base \#26 and v3 \#23.                                                                            |
| Party Notes                                    | Prefer optional; email already optional by confirmed rule.                                                                                                                    | Would relax base \#37.                                                                                       |
| PIN recovery                                   | After five failures require online account reauthentication; 10-minute inactivity auto-lock.                                                                                  | Fills v3 \#25 and base \#36.                                                                                 |
| Backup retention                               | Daily when connected, 7 daily/4 weekly/6 monthly; encrypted and tested.                                                                                                       | Operational policy not supplied by user.                                                                     |

## Definition of ready for implementation

A module is ready to implement when input validations, states, financial journal effects, original/posted dates, local UUID and document numbering, duplicate safety, reversal rules, receipt selection, offline convergence and acceptance tests are approved. Confirmed decisions are marked as such; unapproved refinements remain explicit proposals and should not be represented as dealer-specified facts.

Prepared from the two uploaded requirement documents. No bank records, contact details, live balances or transactions were fabricated. User-confirmed statements and added recommendations have been distinguished throughout.

# 12. Approval record — 23 October 2026

The four decisions below were explicitly approved by the dealer after reviewing v4. Remaining v4 PROPOSED DEFAULT entries are still recommendations, not automatically confirmed policy.

| Decision                  | Status   | Rule                                                                                                                                   |
|---------------------------|----------|----------------------------------------------------------------------------------------------------------------------------------------|
| Deal numbering            | APPROVED | UUID internal IDs; permanent device-prefixed numbers; installation prefixes unique.                                                    |
| Document output           | APPROVED | Purchase Only, Sale Only, Combined receipt/print options; not transaction entry modes.                                                 |
| Deal payment state        | APPROVED | Only deal-linked payments change the deal status; full receipt at sale -\> Paid; no reference -\> only party ledger and owned account. |
| Owner personal withdrawal | APPROVED | Owner Drawings/Equity, not business expense or profit adjustment.                                                                      |

Confidentiality rule: a combined purchase-and-sale receipt may expose internal purchase cost. Print it only for an authorized internal purpose; customer-facing output defaults to Sale Only.
