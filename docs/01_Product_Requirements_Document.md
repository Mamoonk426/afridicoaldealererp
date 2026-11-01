# COAL TRADING ERP
Product Requirements Document
Product vision, approved business rules, workflow behavior, acceptance criteria

| **DOCUMENT CONTROL** | **VALUE**                                                                        |
|----------------------|----------------------------------------------------------------------------------|
| **Document**         | 01 / PRD                                                                         |
| **Version**          | 1.0 – AI-agent implementation pack                                               |
| **Status**           | Working draft / confirmed rules + clearly marked proposals                       |
| **Prepared**         | 23 October 2026                                                                  |
| **Authority**        | v5 confirmed decisions \> v3 changes \> original 44; proposals explicitly marked |

Source basis: Coal Trading ERP Requirements & Architecture v5 (23 Oct 2026), Architecture & Business Rules v3, and Business Requirements 1-44. Later user-approved clarifications in v5 take precedence. Proposed choices are not represented as dealer approvals.

# 1. Product definition

A single-dealer Coal Trading ERP for Windows desktop and Android. Operate fully offline after authorized initial setup, then synchronize valid business events to Supabase PostgreSQL. Model a direct truckload trading workflow with purchase first, later sale finalization, operational movements, financial ledgers, paid expenses, and audit-preserving corrections.

# 2. User, problem, and outcomes

| **Area**                        | **Requirement / measure**                                                                                                                                                             |
|---------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| **Primary persona**             | One owner/dealer who enters and reviews coal purchasing, selling, trucking, accounts, and reports; not a staff multi-role ERP.                                                        |
| **Problem**                     | Disconnected records create duplicate payments, incorrect expense recognition, ambiguous balances, and difficulty reconciling truck quantities across devices.                        |
| **Outcome**                     | Every business operation maps to a dated, traceable event and correct financial effect, with clear provisional versus finalized states.                                               |
| **Success measures (proposed)** | Zero duplicate posted operation IDs; balance-consistent local/cloud projections after sync; 100% coverage of critical financial acceptance tests; no silent posted-ledger overwrites. |
| **Platforms**                   | Flutter Windows Desktop and Android with common business rules and functional parity where feasible; platform-native print and storage interactions.                                  |
| **Non-goals**                   | Permanent warehouse/WMS, employee role hierarchy, online banking connections, GPS live tracking, media attachments, multi-customer split from one load, multi-attempt delivery.       |

# 3. Decision authority and terminology

- CONFIRMED: User-approved v5 rules take precedence, including UUID/device-prefixed numbering, three receipt formats as printing views, optional deal-linked payments, and owner drawings.

- SOURCE BASELINE: v3 declares draft rules, reversals, paid-only expenses, virtual inventory, Supabase PostgreSQL, truck/driver reuse, and dealer-borne shortages.

- PROPOSED: Drift/SQLite local storage, exact decimal precision, sync conflict exceptions, PIN recovery, retention schedule, and some GL implementation details.

- OPEN: Whether party Notes must be mandatory; exact measurement responsibility and shortage sale-price policy; report invoice numbering beyond the deal reference; concrete business identity and logo.

# 4. Business workflows and functional requirements

**PRD-DEAL-01 — New purchase and draft \[Confirmed\]** (v3 \#1, \#21; base \#1–3; formula details proposed)

Enter supplier, selected/created truck and driver, purchase date, purchased weight (MT), rate per MT, and applicable deal cost. Amount = weight × rate. Draft can be edited/discarded and posts nothing. On confirmation create purchased deal, linked supplier effect, and virtual inventory asset.

**PRD-DEAL-02 — State machine \[Confirmed\]** (v5 DL-02/03; state implementation proposed)

Draft → Pending Sale upon purchase confirmation → Completed on manually finalized linked sale. Reversal/cancellation is an auditable condition, never hard deletion of posted events. One active purchase and one active finalized sale per truckload deal; one customer.

**PRD-DEAL-03 — Sale finalization \[Proposed - approval needed\]** (v3 \#4/#27; v5 DL-06)

Select unified customer and enter Mine No., sale rate and actual billable sold weight; never infer sale weight from purchased weight. Manually confirm one sale; post revenue, receivable movement, and matched COGS, with optional immediate receipt.

**Same-deal party restriction [Confirmed — owner instruction, 30 October 2026]:** A deal's customer must have a different party UUID from its supplier. Block both sale recording and finalization before any writes, including an immediate receipt. A unified party may still act as supplier and customer on different deals. Existing posted transactions retain their immutable history.

**PRD-DEAL-04 — Permanent document identifier \[Confirmed\]** (v5 DL-08)

Immutable UUID plus unique install prefix and local sequence, e.g. D-DSK-000001, D-MOB-000001. Never renumber after sync; different installations need different prefixes even on same platform.

**PRD-DOC-01 — Document variants \[Confirmed\]** (v5 DL-03, MD-04)

For one recorded deal, choose Purchase Only, Sale Only, or Purchase + Sale Combined print/PDF receipt. No Sale-Only data-entry mode. Use the same deal reference, never write new financial events when generating documents. Combined view default internal/explicitly authorized.

**PRD-PARTY-01 — Unified party identity \[Confirmed\]** (base \#9/#11–12; v5 FN-01)

One party UUID and one signed net view for buying and selling; positive receivable, negative payable/advance, zero settled. Do not create separate customer/supplier master profiles.

**PRD-PARTY-02 — Party profile \[Source baseline\]** (base \#37–38; v3 \#26; v5 MD-01)

Name/phone/address/notes required by earlier requirement; email explicitly optional in v3. Prevent accidental duplicate names via normalized warning and stable UUID, without silent merge. Notes-optional proposal remains open.

**PRD-PAY-01 — Unified payment \[Confirmed\]** (v5 FN-04)

Record receive/pay as one voucher linked to one owned bank or Cash in Hand account and one party, optional specific deal. Receipt decreases signed party net and increases owned account; payment made reverses these effects. Posting exactly once.

**PRD-PAY-02 — Deal payment status \[Confirmed\]** (v5 FN-05/06)

Paid/Partial/Unpaid derives ONLY from unreversed, explicitly deal-referenced payments. Unreferenced payments change party ledger and owned account but NEVER any deal status. Full/partial at-sale receipt yields Paid/Partial; none yields Unpaid.

**PRD-PAY-03 — Sequential accounts \[Confirmed\]** (v3 \#20; v5 FN-07)

Each payment uses a single owned account. For paying with two accounts, enter two separate payment vouchers, optionally referencing the same deal. Block insufficient account funds; no two-account split voucher.

**PRD-PAY-04 — Cheques/overpayments \[Source baseline\]** (base \#11/#13; v3 \#30)

Allow advances and overpayments in signed party net per source; on bounced cheque issue linked reversal, not edit/delete. Exact cheque clearing behavior is simplified as direct posting plus reversal.

**PRD-FIN-01 — Expenses and drawings \[Confirmed\]** (v3 \#4; v5 FN-11)

Itemized direct and general expenses are paid at entry from one owned account; no unpaid expense form in current scope. Direct costs hit virtual inventory until sold or correct COGS if sold. Owner personal withdrawals are separate Owner Drawings and NEVER operating expense.

**Purchase expense entry [Confirmed — owner instruction, 31 October 2026]:** The purchase flow collects optional itemized direct expenses before purchase confirmation. Saving a purchase draft retains these expense details without a payment, journal or inventory effect. Confirming the purchase posts its purchase and paid expense vouchers together; the dealer does not have to open Deal Details to add initial landed costs. Each expense voucher uses one selected owned account and remains separately traceable.

**Direct deal finalization [Confirmed — owner instruction, 1 November 2026]:** Purchase entry may also collect optional customer sale details: customer, Mine No., explicitly entered sold weight, sale rate and sale date. Save Draft retains both sides without any posting. After review, the dealer may confirm the purchase and finalize that sale in one flow. Posting still occurs in purchase-then-sale order within one local transaction, including staged direct expenses. Confirming only the purchase leaves the saved sale unfinalized for later review.

**PRD-FIN-02 — Accounting periods \[Source baseline\]** (v3 \#2–6)

Month-close preserves posted history. Changes to posted financial values require linked reversal/re-issue; corrections for closed periods are posted in current unlocked period and refer to original records.

**PRD-FIN-03 — Opening migration \[Source baseline\]** (v3 \#16–19; implementation details proposed)

Dealer enters signed starting balances for each party and owned account and pending coal positions once at go-live cutoff. Dedicated balanced opening vouchers and adjustments; no reimport of previous legacy operations.

**PRD-OPS-01 — Trucks and driver registry \[Confirmed\]** (base \#5/#23; v3 \#8)

Maintain reusable driver/truck data for selection. Each truckload belongs to one customer in normal lifecycle; multiple delivery attempts feature removed.

**PRD-OPS-02 — Weighbridge and delivery \[Source baseline\]** (base \#25; v5 OP-02)

Capture actual net weight and timestamps for actual weighments. Purchased and destination weighbridge measurements remain distinct. **Confirmed owner update (1 November 2026):** The manually entered sale-finalization weight is the delivered and billable weight. Confirming that sale also confirms delivery using the reviewed sale/delivery date; it does not create a weighment value. An existing delivery confirmation must match the sale weight.

**PRD-OPS-03 — Dealer shortage \[Confirmed — owner update 1 November 2026\]** (v3 \#23; v5 OP-04/05; CT-063/064)

Dealer bears verified shortages. Require review/confirmation; value physical loss at the approved purchase-cost basis, post an adjustment once, and do not automatically change supplier/customer balances. Any later customer invoice change requires a separate approved correction.

**Confirmed owner update (1 November 2026):** A shortage between purchased and delivered sale weight is reviewed in the sale confirmation and recognized there using the already approved CT-063/CT-064 purchase-cost policy. The invoice uses delivered weight × sale rate. The shortage voucher reclassifies cost out of COGS after sale, or retains a pre-sale approved adjustment without double counting. Neither supplier payable nor customer receivable is automatically reduced for the loss.

**PRD-REP-01 — Reporting and exports \[Source baseline\]** (base \#42–43; v5 DT-02)

Purchase, sales, pending sale, profitability, unified party, Bank & Cash, expenses, dispatch and delivery reports. Major reports export PDF and XLSX. Use context-specific date fields, not purchase date for all financial movements.

**PRD-ARCH-01 — Offline-first and sync \[Source baseline\]** (v3 \#29–33; v5 SY-03/04)

Desktop and Android maintain local records and synchronize event operations to Supabase PostgreSQL after connectivity returns. Posted financial events cannot be overwritten by timestamp-LWW; use stable idempotent operations and corrections.

**PRD-SEC-01 — Auth and recovery \[Source baseline\]** (base \#36; v5 SY-07)

Supabase email/password for initial authentication, six-digit device PIN for local unlock. Five attempts and nonexpiry confirmed; specific lockout/recovery/inactivity defaults proposed, not approved.

**PRD-RES-01 — Backup and restore \[Source baseline\]** (v3 \#34–35; v5 SY-09/10)

Google Drive desktop exports plus independently recoverable Supabase/Postgres backup. Validate, confirm, and safely restore; sync is not a substitute for independent backup. Exact retention, key custody and provider setup remain proposed.

# 5. Key user journeys

## J1. New truck purchase → later sale

- Select or create supplier, truck, and driver.

- Enter date, MT quantity, per-MT purchase rate; confirm calculation.

- Save Draft without posting, or Confirm Purchase to create payable and inventory.

- When sold, choose customer, enter Mine No., sold weight and rate, then manually finalize sale and COGS.

- Optional immediate sale-linked receipt determines that deal’s payment status.

## J2. Receive a later payment

- Choose unified party, receiving owned account, amount, date.

- Optionally reference a specific eligible deal; absence of deal reference must remain possible.

- Post once and update party net and owned account.

- Recalculate only explicitly referenced deal’s payment state, never unrelated deals.

## J3. Paid expense vs. owner drawing

- Select direct deal expense or general expense; itemize and choose paying account.

- Direct cost should adjust inventory/COGS correctly without duplicate deal totals.

- If money is for dealer personal use, use a separate Owner Drawings voucher rather than Expense.

## J4. Offline correction and synchronization

- Post operations with UUID and local atomic journal + outbox.

- After reconnect, sync by idempotent operation ID with dependency ordering.

- If posted financial value changes, create reversal/new voucher, not overwrite.

- If a remote conflict remains unresolved, show actionable conflict status rather than silent data loss.

# 6. Acceptance criteria and quality gates

- No Draft affects cash, party ledger, virtual inventory or GL before confirmation.

- Same operation retried after offline sync must result in exactly one logical financial posting.

- All journals balance and all projected balances reconcile with committed events.

- Immediate full/partial/no cash collection correctly yields Paid/Partial/Unpaid on linked sale; unreferenced payment never changes deal state.

- A purchase awaiting sale stays in inventory; matched cost transfers to COGS only on finalized sale.

- Generating any of three receipt variants is read-only and does not create a transaction.

- A paid direct cost is not counted once in the expense register and again in deal total.

- Owner drawings reduce owned funds/equity but not operating profit, sales, or party balance.

- All five unapproved security/backup and contact-policy defaults remain visible as OPEN/PROPOSED decisions in agent tickets.

# 7. Scope and open approval register

| **Status**   | **Item / decision needed**                                                                                            |
|--------------|-----------------------------------------------------------------------------------------------------------------------|
| **Open**     | Exact PIN lockout, inactivity timeout and recovery after five failures; first sign-in must be online.                 |
| **Open**     | Required vs. optional party Notes; party phone/address required according to earlier list.                            |
| **Open**     | Shortage adjustment approval/valuation, weight source priority, whether customer sale is adjusted.                    |
| **Open**     | Customer receipt fields, invoice legal header, business name/logo, and document numbering per variant if required.    |
| **Proposed** | Drift/SQLite local DB, monetary precision, remote sync contracts and sync conflict UI.                                |
| **Proposed** | Backup schedule, retention, encryption key custody, Google Drive connection method, cloud restore behavior.           |
| **Open**     | Distinguish purchase-side supplier payment status from sale-side collection status on the same deal.                  |
| **Open**     | Other financial account restrictions, advanced tax/regulatory requirements, and exact commercial shortage tolerances. |

Implementation note: Every AI coding session should load the PRD plus the relevant Technical Architecture, Security, Frontend, and ticket entry. An agent must not treat Proposed items as already approved.
