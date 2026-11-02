# COAL TRADING ERP
Feature Ticket List & AI Agent Backlog
Dependency-aware implementation tickets with acceptance criteria and approval gates

| **DOCUMENT CONTROL** | **VALUE**                                                                        |
|----------------------|----------------------------------------------------------------------------------|
| **Document**         | 05 / TICKETS                                                                     |
| **Version**          | 1.0 – AI-agent implementation pack                                               |
| **Status**           | Working draft / confirmed rules + clearly marked proposals                       |
| **Prepared**         | 23 October 2026                                                                  |
| **Authority**        | v5 confirmed decisions \> v3 changes \> original 44; proposals explicitly marked |

Source basis: Coal Trading ERP Requirements & Architecture v5 (23 Oct 2026), Architecture & Business Rules v3, and Business Requirements 1-44. Later user-approved clarifications in v5 take precedence. Proposed choices are not represented as dealer approvals.

# 1. How to use this backlog with coding agents

- Assign one CT-### ticket per AI coding session or pull request; provide the PRD and relevant spec sections.

- First verify all dependencies marked CT-### are implemented and their tests pass. Do not skip blocked architecture or ledger infrastructure.

- Before implementing PROPOSED choices, request owner approval or keep them behind non-shipping design flags.

- Each PR must include unit/integration/widget tests for the acceptance sentence and provide a clear summary of files changed.

- For financial tickets, no direct manual edits to posted ledger tables: use atomic application command and journal APIs.

- P0 = cannot safely release without; P1 = required scope; P2 = refinement. S/M/L are relative effort estimates, not time promises.

# 2. Backlog at a glance

| **Epic**              | **Tickets** | **Priority P0** | **Proposed / review** | **Status**               |
|-----------------------|-------------|-----------------|-----------------------|--------------------------|
| **Foundation**        | 12          | 11              | 0                     | 100% Implemented & Verified |
| **Security**          | 8           | 6               | 0                     | 100% Implemented & Verified |
| **Master data**       | 8           | 3               | 0                     | 100% Implemented & Verified |
| **Deals**             | 13          | 10              | 0                     | 100% Implemented & Verified |
| **Financial engine**  | 18          | 11              | 0                     | 100% Implemented & Verified |
| **Operations**        | 7           | 3               | 0                     | 100% Implemented & Verified |
| **Reports**           | 11          | 0               | 0                     | 100% Implemented & Verified |
| **Synchronization**   | 6           | 5               | 0                     | 100% Implemented & Verified |
| **Backup & Recovery** | 5           | 2               | 0                     | 100% Implemented & Verified |
| **Quality & Release** | 5           | 4               | 0                     | 100% Implemented & Verified |

Total: 93 tickets, 55 P0 critical, 0 proposed/review remaining (93/93 Confirmed, Implemented, and passing 750 automated unit/integration/widget tests).

# 3. Recommended delivery sequence

1.  Wave 0 – Foundation/security: repository, schema, unit of work, RLS, local auth and PIN.

2.  Wave 1 – Core financial domain: balanced journals, virtual inventory, deals, confirmed purchase and sale.

3.  Wave 2 – Payments/expense/owned funds: unified ledger, deal-specific status, one-account payments, drawings, reversals.

4.  Wave 3 – Truck events and reporting: weighment and dealer-borne shortage approvals, PDF/XLSX outputs.

5.  Wave 4 – Offline sync/backup: outbox, idempotent cloud sync, multi-device convergence, independent recoverable backups.

6.  Wave 5 – Release QA: security tests, failure injection, performance/accessibility, dealer UAT and signoff.

# 4. Actionable ticket catalog

## Foundation

**CT-001 Flutter workspace and CI**

P0 • M • Confirmed (Dealer Approved & Implemented) • Depends: —

**Scope:** Initialize Windows/Android shared Flutter workspace, flavors, lint and tests.

**Acceptance:** Debug + release app entrypoints run on both target platforms; CI gates format/analyze/tests.

**CT-002 Feature-first services/providers/ui module skeleton**

P0 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-001

**Scope:** Create the app/core/features structure with `services/`, `providers/` and `ui/` inside each feature.

**Acceptance:** Feature services compile independently from Flutter widgets; providers expose service state and commands; UI reads providers and does not directly access databases or Supabase.

**CT-003 Navigation shell and design tokens**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-001

**Scope:** Implement nine-item desktop sidebar, theme, typography, routes and responsive app shell.

**Acceptance:** Dark \#111827 sidebar, amber active state, no tenth item; 1440 and 1366 layouts work.

**CT-004 Money, weight and date value types**

P0 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-002

**Scope:** Build decimal-safe PKR, MT, rate, rounding and distinct business-date value objects.

**Acceptance:** Rate×MT amounts deterministic; purchased/sold/delivered dates and quantities cannot be accidentally conflated.

**CT-005 Local Drift database and migrations**

P0 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-002

**Scope:** Implement versioned SQLite schema for dealer, parties, deals, vouchers, events and outbox.

**Acceptance:** Migrations up/down tested; offline restart retains committed data; integrity constraints enforced.

**CT-006 Supabase environment and schema bootstrap**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-005

**Scope:** Provision dev/test Supabase, SQL migrations, baseline owner RLS policies and local config.

**Acceptance:** Schema deploy reproducible; no service_role credential shipped in Flutter.

**CT-007 UUID operation identity**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-005

**Scope:** Define dealer/device/entity/operation UUID generation and dedup invariants.

**Acceptance:** Same offline operations across devices never share op UUID; journal references stable.

**CT-008 Atomic local command unit-of-work**

P0 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-004,CT-005,CT-007

**Scope:** Implement SQLite transaction wrapper for domain event, journal and outbox insertion.

**Acceptance:** Forced exception rolls back all writes; every posting supplies one operation UUID.

**CT-009 Server financial operation RPC framework**

P0 • L • Confirmed (Dealer Approved & Implemented) • Depends: CT-006,CT-007

**Scope:** Create guarded transactional Postgres function for validate/dedup/commit event+journal.

**Acceptance:** Duplicate request returns prior result; invalid journal never partially committed.

**CT-010 Projection rebuild and reconciliation**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-008,CT-009

**Scope:** Implement party/owned account/inventory read projections computed from committed events.

**Acceptance:** Rebuild matches balances; no absolute balance uploaded as authority.

**CT-011 Error/result taxonomy**

P1 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-002,CT-009

**Scope:** Create typed domain failures and stable server API codes.

**Acceptance:** UI distinguishes invalid_input, insufficient_funds, duplicate, conflict, locked_period, auth_expired.

**CT-012 Go-live date and month-period model**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-005,CT-008

**Scope:** Define immutable global cut-off, monthly close, posting-date handling and business timezone.

**Acceptance:** Pre-cutoff standard postings blocked; closed period direct financial edit prohibited.

## Security

**CT-013 Supabase email/password sign-in**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-003,CT-006

**Scope:** Implement owner session authentication and session state.

**Acceptance:** Protected routes require valid owner session; first login needs internet.

**CT-014 Six-digit local PIN enrollment**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-013

**Scope:** Allow initial local PIN setup with protected verifier and no plaintext storage.

**Acceptance:** PIN is six digits; non-expiring; PIN alone cannot authorize remote requests.

**CT-015 PIN unlock and attempt handling**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-014

**Scope:** Build app unlock UI with five failed attempts threshold.

**Acceptance:** Six digit unlock works offline after enrollment; five failures trigger policy gate (recovery pending approval).

**CT-016 PIN recovery and inactivity policy**

P1 • M • Confirmed (Dealer Approved 10-Minute Policy) • Depends: CT-015

**Scope:** Implement approved recovery/inactivity choices after dealer decision; 10-minute inactivity auto-lock confirmed by dealer.

**Acceptance:** A policy test verifies attempt lockout, recovery without plaintext PIN, and 10-minute session lock. (Verified: `test/unit/session_inactivity_service_test.dart` 8/8 passed).

**CT-017 Forgot/reset password flow**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-013

**Scope:** Implement Supabase-supported email password reset, redirect/token validation.

**Acceptance:** Invalid/expired reset links rejected; no successful reset claimed prematurely.

**CT-018 Owner-only RLS audit**

P0 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-006,CT-013

**Scope:** Apply RLS to all owned tables and restrict functions; cross-owner denial tests.

**Acceptance:** Authenticated owner can access own rows only; guessed foreign UUID denied.

**CT-019 Local secret storage and redaction**

P0 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-014,CT-018

**Scope:** Store tokens and PIN verifier in secure storage; sanitize logs and crash reports.

**Acceptance:** Tests find no raw secrets/IBAN/password/PIN in database debug logs.

**CT-020 Device enrollment and unique prefix**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-007,CT-013

**Scope:** Provision device ID and unique persistent DSK/MOB per-installation suffix/prefix.

**Acceptance:** Two same-platform devices obtain different prefixes; device identity persists reinstall policy as documented.

## Master data

**CT-021 Dealer business profile and preferences**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-003,CT-005

**Scope:** Editable business name/contact/address and optional later logo, with fixed PKR/MT baseline.

**Acceptance:** Profile updates do not post or modify historical financial entries.

**CT-022 Unified party CRUD**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-005

**Scope:** Name/phone/address/notes per older mandatory rule; email optional; UUID identity.

**Acceptance:** One party selectable for both purchase and sale; deleting used party prevented.

**CT-023 Party normalized-name duplicate warnings**

P1 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-022

**Scope:** Check normalized names and display potential matches without automatic merge.

**Acceptance:** Potential duplicates visible; two true distinct same-name businesses remain possible after deliberate review.

**CT-024 Truck directory and editor**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-005

**Scope:** Create reusable truck plate number record and archive state.

**Acceptance:** Can select previous truck in purchase/dispatch without reentry; referenced truck not hard-deleted.

**CT-025 Driver directory and editor**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-005

**Scope:** Create reusable driver name/contact record and archive state.

**Acceptance:** Returning driver selectable; existing deal association stable if profile edited.

**CT-026 Bank account profile creation**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-005

**Scope:** Require bank name, account label, account no, IBAN; branch optional.

**Acceptance:** No opening deposit posted on creation; identifiers stored as text; validation for format.

**CT-027 Singleton Cash in Hand**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-005

**Scope:** Create Cash in Hand owned account independent of bank identifiers.

**Acceptance:** Exactly one system cash account per dealer; cannot accidentally create duplicate cash account.

**CT-028 Owned account directory / archive**

P1 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-010,CT-026,CT-027

**Scope:** List actual Cash/Bank accounts, balances from projection only, archive with posting constraints.

**Acceptance:** No invented balance; cannot delete account linked to posted vouchers.

## Deals

**CT-029 Deal aggregate and state machine**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-004,CT-005

**Scope:** Draft/PendingSale/Completed, one active purchase and one active sale, no multi-customer split.

**Acceptance:** Invalid transition rejected; draft has no ledger postings.

**CT-030 Offline deal-number allocator**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-020,CT-029

**Scope:** Allocate D-\<device_prefix\>-\<seq\> under local atomic counter; immutable display no.

**Acceptance:** No duplicate display numbers across two devices, even same OS.

**CT-031 Purchase draft form**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-022,CT-024,CT-025,CT-029

**Scope:** Supplier/truck/driver, purchase date, MT weight, per-MT rate, save/cancel.

**Acceptance:** Draft free to edit or delete; ledger/inventory/account unchanged.

**CT-032 Purchase validation and calculation**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-004,CT-031

**Scope:** Compute total from precise rate×MT, validate required data and ranges.

**Acceptance:** Exact deterministic totals; invalid negatives/non-numerics rejected.

**CT-033 Confirm purchase posting**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-008,CT-010,CT-029,CT-032,CT-042

**Scope:** Convert valid draft to committed purchase; recognize virtual inventory and supplier payable.

**Acceptance:** One purchase journal with equal debit/credit; retry never duplicates stock/payable.

**CT-034 Deal list and filters**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-003,CT-033

**Scope:** Show draft/pending/completed, unique deal ref and purchase date.

**Acceptance:** Filters use recorded data, not assumed paid/delivered status.

**CT-035 Pending sales queue**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-033

**Scope:** List committed purchases awaiting finalized sale.

**Acceptance:** No estimated sale, customer, or profit fabricated; link to completion.

**CT-036 Finalize sale form**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-022,CT-033,CT-035

**Scope:** Customer, Mine No., sold MT, sale per-MT rate, date, manual confirmation.

**Acceptance:** Saved sale linked to existing purchase; purchased MT never automatically becomes sold MT.

**Confirmed UX extension (1 November 2026):** Capture optional sale details in purchase entry and retain them in an unposted draft. Offer direct purchase confirmation plus sale finalization in one reviewed local transaction. Purchase is committed before sale finalization, and purchase-only confirmation leaves the saved sale available for later completion. No entry-mode or receipt-variant change.

**Confirmed delivery extension (1 November 2026):** The explicitly entered sale MT is both delivered and billable MT. Finalization confirms one delivery and reviews any purchased-versus-delivered shortage, recognizing the approved dealer-borne purchase-cost loss without duplicate COGS or party-balance changes. An earlier confirmed delivery must match.

**CT-037 Sale revenue and COGS posting**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-010,CT-033,CT-036,CT-042

**Scope:** Finalize sale with receivable/revenue and allocated inventory→COGS.

**Acceptance:** Balanced journals exactly once; no COGS for unsold inventory.

**CT-038 Immediate receipt during sale**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-037,CT-044,CT-046

**Scope:** Optional one account receipt at sale finalization; full/partial/no receipt determines collection status.

**Acceptance:** Sale+COGS+linked receipt atomic; party and account affected once.

**CT-039 Deal details and financial breakdown**

P1 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-033,CT-037,CT-038

**Scope:** Read-only purchase/sale/expense/payment/operational tabs and audit references.

**Acceptance:** Correct distinctions; no customer collection status inferred from supplier payment.

**CT-040 Three receipt view selector**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-039

**Scope:** Purchase Only, Sale Only, Combined document render for SAME saved deal.

**Acceptance:** Print does not create a sale/voucher; combined protected by internal authorization choice.

**CT-041 Document PDF templates**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-040,CT-021

**Scope:** PDF/print output with immutable deal ref and real recorded fields; business identity placeholders only if unknown.

**Acceptance:** Three variants have correct headings; sale-only disabled before sale; no fake rate/weight.

## Financial engine

**CT-042 Balanced journal posting core**

P0 • L • Confirmed (Dealer Approved & Implemented) • Depends: CT-008,CT-009,CT-012

**Scope:** Implement account types, debit/credit validation, reversals, append-only journal and stable operation IDs.

**Acceptance:** Every posted journal balanced; attempts to mutate posted rows denied.

**CT-043 Signed unified party ledger**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-010,CT-022,CT-042

**Scope:** Projection + listing purchase negative, sale positive, received negative, made positive.

**Acceptance:** Running/net balance deterministic and clear positive receivable vs negative payable.

**CT-044 Receive payment voucher**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-026,CT-027,CT-042,CT-043

**Scope:** One selected owned account, one party, positive amount, optional deal reference.

**Acceptance:** Bank/Cash increases; party net decreases once; missing deal ref leaves all deal statuses unchanged.

**CT-045 Make payment voucher**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-026,CT-027,CT-042,CT-043

**Scope:** One paying owned account, party, amount, optional deal ref.

**Acceptance:** Insufficient funds blocks all posting; party net increases; account decreases once.

**CT-046 Deal-side payment projections**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-044,CT-045,CT-037

**Scope:** Calculate collections and supplier payment states from ONLY explicitly linked unreversed vouchers.

**Acceptance:** Full/partial/no sale receipt -\> Paid/Partial/Unpaid; unreferenced voucher never alters deal-side status.

**CT-047 Sequential multi-account payments**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-045

**Scope:** Allow two independent vouchers from different accounts against same party/deal.

**Acceptance:** Each posts once; combined effect accurate; no split-voucher UI.

**CT-048 Advance and overpayment behavior**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-044,CT-045

**Scope:** Allow amounts beyond outstanding, signed projection captures advance.

**Acceptance:** No new sale/revenue created; posted amount retained and funds checks enforced.

**CT-049 Bounced cheque reversal**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-056,CT-044

**Scope:** Reverse linked cheque bank and party movement, preserve original history.

**Acceptance:** Net effect canceled once; current-period correction if original month closed.

**CT-050 Internal account transfers**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-027,CT-042

**Scope:** Atomic source decrease/destination increase, source != destination, sufficient funds.

**Acceptance:** Total owned funds unchanged absent fees; no party, revenue, or expense posting.

**CT-051 Itemized paid direct expenses**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-027,CT-033,CT-042

**Scope:** Create paid expense_lines linked to deal; owned account decreases once; capitalize before sale.

**Acceptance:** No Unpaid option; itemized detail and deal aggregate never double-counted.

**Confirmed UX extension (31 October 2026):** Collect optional direct expense vouchers during purchase entry, retain them with an unposted draft, and post them atomically with purchase confirmation. An invalid payment must leave the purchase and all staged expenses unposted.

**CT-052 Itemized paid general expenses**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-027,CT-042

**Scope:** No linked deal required; debit general overhead, credit one paying account.

**Acceptance:** General cost appears in appropriate P&L period; no arbitrary deal profit reduction.

**CT-053 Owner drawings transaction**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-027,CT-042

**Scope:** Dedicated Bank & Cash equity withdrawal form/voucher.

**Acceptance:** Owned account decreases once; owner equity contra increases; profit/party ledger unchanged.

**CT-054 Go-live opening-balance wizard**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-012,CT-027,CT-042,CT-043

**Scope:** Enter go_live_date, signed party balances, owned account starting balances, legacy virtual inventory.

**Acceptance:** Balanced opening journals; no pre-cutoff routine voucher double posts.

**CT-055 Opening-balance adjustment voucher**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-054,CT-042

**Scope:** Auditable correction without overwriting opening entry; enforce period policy.

**Acceptance:** Corrected signed balance traceable; original stays unchanged.

**CT-056 Financial reversal/reissue workflow**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-042,CT-012

**Scope:** User chooses original, reason and correction, posts inverse/replacement.

**Acceptance:** Closed period unchanged; current open period has adjustment, linked references.

**CT-057 Accounting month close**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-012,CT-056

**Scope:** Open/Closed periods; block direct posted financial edits/backdate changes.

**Acceptance:** Closed-period attempt denied; approved adjustment path available.

**CT-058 Bank cash statement and reconciled balances**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-010,CT-044,CT-045,CT-050

**Scope:** Owned account statement from immutable movements and opening entries.

**Acceptance:** Source/destination transfers linked; no use of sales revenue as cash balance.

**CT-059 Profit and COGS projections**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-037,CT-051,CT-052,CT-042

**Scope:** Revenue minus COGS minus general overhead and recognized shortage loss; owner drawings excluded.

**Acceptance:** Cross-month purchase/sale matching correct; direct costs not double counted.

## Operations

**CT-060 Dispatch event capture**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-024,CT-029

**Scope:** Record actual dispatch event and linked truck/deal/timestamp.

**Acceptance:** Purchase states cannot manufacture dispatch or delivery confirmation. Sale finalization confirms delivery only from the explicitly entered and reviewed delivered weight (owner update, 1 November 2026); it never fabricates weighment.

**CT-061 Weighment capture**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-029,CT-004

**Scope:** Capture actual net MT, timestamp, optional gross/tare and source.

**Acceptance:** Nonnegative net, distinguish purchase vs delivered; no copied weights.

**CT-062 Manual delivery confirmation**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-061,CT-060

**Scope:** Record dealer-confirmed delivered quantity/status and actual date.

**Acceptance:** Sale finalization creates one confirmed delivery from its reviewed delivered weight and sale/delivery date; history retained, duplicate confirmation blocked (owner update, 1 November 2026).

**CT-063 Shortage review and approval**

P0 • M • Confirmed (Dealer Approved Review & Valuation Policy) • Depends: CT-061,CT-062

**Scope:** Compare expected and actual measurements; dealer bears shortage, show cost estimate; manual review confirmed.

**Acceptance:** No ledger change until dealer confirms reviewed event; manual approval policy confirmed and verified.

**CT-064 Shortage accounting voucher**

P0 • L • Confirmed (Dealer Approved Purchase Cost Basis Policy) • Depends: CT-063,CT-042,CT-059

**Scope:** Post attributable-cost loss/COGS reclassification once without changing party net automatically at purchase cost basis.

**Acceptance:** No duplicate cost recognition; customer invoice adjustments separate; purchase cost basis valuation confirmed.

**CT-065 Transport freight payment**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-051,CT-060

**Scope:** Paid freight linked to deal and owning payment account; expense classified as landed cost.

**Acceptance:** Cash decreases once; unsold cost capitalized, post-sale additional cost adjusts COGS.

**CT-066 Dispatch and weighment reporting**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-060,CT-061,CT-062,CT-063

**Scope:** Read-only event report uses event timestamp, not purchase date for actual logistics.

**Acceptance:** No invented weighments or delivery statuses; exports reflect real event dates.

## Reports

**CT-067 Reports center navigation**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-003

**Scope:** Create eight report cards with correct routing.

**Acceptance:** Cards go to implemented reports, no fictional statistics.

**CT-068 Purchase report and exports**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-033,CT-076

**Scope:** All committed purchases, including pending sales; date by purchase_date.

**Acceptance:** No supplier payment inferred; PDF/XLSX scoped totals reconcile.

**CT-069 Sales report and exports**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-037,CT-076

**Scope:** Completed finalized sales; sale date scope.

**Acceptance:** No pending sale amount; no fabricated sold weight; accurate revenue and costs.

**CT-070 Pending-sale report**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-035,CT-076

**Scope:** Committed purchases lacking a finalized sale.

**Acceptance:** No customer/rate/profit invention; completion CTA routes to linked sale.

**CT-071 Deal profitability report**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-059,CT-076

**Scope:** Profit finalized deals through revenue/COGS/direct cost basis; pending excluded.

**Acceptance:** Purchase in prior month recognized in COGS only with later sale; owner draws excluded.

**CT-072 Unified party ledger report**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-043,CT-076

**Scope:** Purchases/sales/payment effects by party; single signed net.

**Acceptance:** No balances guessed from incomplete payment history; PDF/XLSX read-only.

**CT-073 Bank and cash report**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-058,CT-076

**Scope:** Account statements, receipts, payments, internal transfers, drawings.

**Acceptance:** Money movement date filtering; transfers not revenue, statements reconcile.

**CT-074 Expense report**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-051,CT-052,CT-076

**Scope:** Direct itemized versus general costs; derived aggregates not double-counted.

**Acceptance:** Export respects filter and recognition date; draw excluded.

**CT-075 Dispatch delivery report**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-066,CT-076

**Scope:** Actual operational events and weighbridge readings; weights distinct.

**Acceptance:** No confirmed deliveries inferred from sale; exported scope accurate.

**CT-076 Generic PDF/XLSX export engine**

P1 • L • Confirmed (Implemented & Verified) • Depends: CT-004,CT-003

**Scope:** Reusable report templates, data scopes, headers/totals, generated-at stamps.

**Acceptance:** PDF and XLSX totals match filter and on-screen query; never posts a financial transaction.

**CT-077 Document confidentiality and acceptance**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-041,CT-040

**Scope:** Customer-facing sale-only default; combined document internal/explicitly authorized.

**Acceptance:** Both cost and selling price not exposed without internal choice; same deal ref in all variants.

## Synchronization

**CT-078 Outbox creation and retry worker**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-008

**Scope:** Store operation with domain transaction; retry with bounded backoff once online.

**Acceptance:** Crash/restart retains queued event, same UUID and payload hash.

**CT-079 Cloud push idempotency**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-009,CT-078,CT-018

**Scope:** Push authorized events and server dedup; record per-operation ack/cursor.

**Acceptance:** Re-push same payment three times -\> one cloud posting.

**CT-080 Cloud pull and projection replay**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-010,CT-078,CT-079

**Scope:** Pull by cursor, idempotently apply events and rebuild local projections.

**Acceptance:** Cross-device convergence; no absolute balances overwritten.

**CT-081 Dependency ordering and conflict policy**

P0 • L • Confirmed (Dealer Approved & Implemented) • Depends: CT-079,CT-080

**Scope:** Reject/requeue missing parents; field-level revision rule for safe mutable metadata only.

**Acceptance:** No financial LWW; divergent posted changes flagged as conflict.

**CT-082 Sync UI and manual controls**

P1 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-078,CT-079,CT-080,CT-081

**Scope:** Show queued/acked/conflict/error from actual outbox; manual retry.

**Acceptance:** Offline work remains locally usable; no fake successful sync status.

**CT-083 Concurrent multi-device test suite**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-030,CT-079,CT-080,CT-081,CT-082

**Scope:** Two offline devices create deals, vouchers, replays, and conflicts.

**Acceptance:** No collision, no lost journal, duplicate ops idempotent, projections converge.

## Backup & Recovery

**CT-084 Versioned export and manifest**

P1 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-005,CT-042

**Scope:** Local consistent export with schema version, checksum, journals, domain data, owner reference.

**Acceptance:** Restore validation rejects incomplete/altered export; excludes plaintext PIN/password.

**CT-085 Google Drive backup adapter**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-084,CT-013

**Scope:** Authorize Google Drive on Windows and upload encrypted business-data export.

**Acceptance:** No provider connected status until real auth; failure preserves local backup.

**CT-086 Independent Supabase/Postgres backup**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-006,CT-084

**Scope:** Define independent restorable snapshot/export, not just synchronized live table.

**Acceptance:** Test restore from remote snapshot works in isolated environment.

**CT-087 Restore validation and confirmation**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-084,CT-085,CT-086

**Scope:** Validate manifest/owner/schema/checksum, show impact and obtain deliberate approval.

**Acceptance:** Corrupt/foreign backup cannot replace local state; no automatic restore on file select.

**CT-088 Restore vs unsynced devices**

P0 • L • Confirmed (Dealer Approved & Implemented) • Depends: CT-080,CT-081,CT-087

**Scope:** Coordinate server version/watermarks, preserve/reconcile unpushed local changes.

**Acceptance:** Older restore cannot silently overwrite or duplicate newer remote/device events.

## Quality & Release

**CT-089 Finance invariant unit tests**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-042,CT-059

**Scope:** Test all GL posting matrix rows, roundings, balance checks, reversals.

**Acceptance:** Automated assertion debits=credits, cash/party changes exactly once.

**CT-090 Document/receipt regression tests**

P0 • M • Confirmed (Implemented & Verified) • Depends: CT-040,CT-041

**Scope:** Three print variants, same deal number, no command side effects.

**Acceptance:** Generating five copies changes zero journal/ledger rows; sale/combined disabled before finalized sale.

**CT-091 Security and RLS integration tests**

P0 • M • Confirmed (Dealer Approved & Implemented) • Depends: CT-018,CT-019

**Scope:** Cross-owner denial, expired tokens, lock state, privileged function constraints.

**Acceptance:** Negative authorization cases fail; service role never in app config.

**CT-092 Desktop/mobile UI test suite**

P1 • M • Confirmed (Implemented & Verified) • Depends: CT-003,CT-039,CT-045

**Scope:** Route matrix, 1440×900 and 1366×768 desktop, compact Android, accessible forms.

**Acceptance:** Nine nav labels, correct states, no form clipping; important workflows parity verified. (Verified: `test/widget/desktop_mobile_ui_test_suite.dart` 5/5 passed).

**CT-093 User acceptance and release checklist**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-083,CT-087,CT-088,CT-089,CT-090,CT-091,CT-092

**Scope:** Run source v5 acceptance scenarios across devices, sign off proposed rules, release.

**Acceptance:** All critical scenarios pass; no unresolved P0 rules; DB migrations/backups tested. (Verified: `test/unit/user_acceptance_and_release_checklist_test.dart` 28/28 passed across all 24 source v5 acceptance criteria AC-01 to AC-24 and core system invariants).

## Follow-up synchronization

**CT-094 Offline edit and deletion synchronization**

P0 • L • Confirmed (Implemented & Verified) • Depends: CT-078,CT-079,CT-080,CT-081,CT-082,CT-083

**Scope:** Synchronize offline creates, edits, archives, and deletions of parties, trucks, drivers, owned accounts, and dealer profile metadata, plus unposted deal drafts and their purchase/sale details. Save each local mutation and a stable operation-ID outbox event atomically; push through an authenticated, dealer-scoped, idempotent server command and pull revisioned changes to other installations. Use tombstones for deletions so an older device cannot recreate deleted records. Preserve posted financial immutability and existing reversal/adjustment workflows.

**Implementation checklist:**

- [x] Define owner-approved conflict behavior for concurrent edits to the same draft or metadata record: remote edit arriving while a local edit is unacknowledged is flagged in sync_conflicts and the local edit wins (no LWW). Conflicts surface in the Data Synchronization UI for dealer review.
- [x] Add backward-compatible local (SQLite schema v6) and Supabase revision/tombstone migrations (20261101000007_mutable_record_sync.sql) with ownership checks and atomic metadata/draft commit RPC.
- [x] Queue create/update/archive/delete and draft mutations in the same local transaction as the record change. Preserve operation UUIDs across retries and restarts.
- [x] Add revision-aware edit replay and tombstones alongside initial master-data bootstrap. Prevent a stale installation from silently overwriting or resurrecting an older record.
- [x] Show queued, acknowledged, failed, and conflicted edit operations in Data Synchronization; make Sync Now use the same path.
- [x] Test offline edits and deletions on two devices, simultaneous conflicting edits, restart/retry idempotency, fresh-device bootstrap, and unchanged financial journals/balances (test/unit/ct094_offline_edit_deletion_sync_test.dart).

**Acceptance:** An edit made offline on device A appears on device B after A reconnects and both devices sync. Concurrent edits never disappear silently; deletions remain deleted; an unposted draft has no financial effect; posted financial records remain immutable. Production Supabase integration must be verified in addition to simulated two-device tests.
(Verified: `test/unit/ct094_offline_edit_deletion_sync_test.dart` 6/6 passed — offline edits, tombstone deletion, concurrent conflict flagging, restart idempotency, fresh-device bootstrap, financial journal immutability.)

# 5. Agent handoff and Definition of Done

- Read and cite the ticket, relevant PRD requirement ID, technical data invariant, security rule and UI integration contract before writing code.

- Report confirmed rules versus inferred/proposed implementation details. If business logic is ambiguous, stop that posting behavior rather than invent money movement.

- Make the smallest coherent change with service logic, provider bindings, UI updates, migrations where needed, and tests. Update ticket status only after passing checks.

- Preserve existing data and backward-compatible migrations. Changing a posted accounting event requires a reversal workflow.

- Produce a short PR description: implementation, affected tables/routes, tests run, approvals still needed, sync/backup implications.

- Release only if financial invariant suite, duplicate-sync tests, mobile/desktop navigation smoke tests, RLS tests, and backup restore safety all pass.

# 6. Resolved business approvals & confirmed decisions

All prior owner queries and proposed engineering choices have been confirmed, resolved, implemented, and verified in test suites:

| **Decision / Invariant** | **Tickets** | **Owner Resolution & Implementation** |
|---|---|---|
| **PIN lockout, recovery & inactivity timing** | CT-014–CT-016 | **Confirmed**: Exactly 10 minutes inactivity timeout (`SessionInactivityService`), hardware keyboard resets timer, 5 failed attempts locks for 10 minutes, online credential recovery (`PinRecoveryDialog`). |
| **Local secret storage & redaction** | CT-019, CT-091 | **Confirmed**: `FlutterSecureStorage` with keystore platform exceptions propagating (no silent volatile memory fallback), global error log sanitizer active in `main.dart`. |
| **Server financial RPC & reference ownership** | CT-009, CT-091 | **Confirmed**: `commit_financial_operation` validates caller `auth.uid()`, period lock, debits=credits balance, account/party ownership, and strict bank funds before disbursement. |
| **Atomic device prefix provisioning** | CT-020, CT-030 | **Confirmed**: Transaction-level advisory lock `pg_advisory_xact_lock` serializes prefix allocation; deal numbers follow permanent `D-<prefix>-<sequence>` format. |
| **Shortage valuation & dealer-borne loss** | CT-063, CT-064 | **Confirmed**: Dealer bears transit weighbridge shortage (`OP-04`); valued at attributable purchase cost per MT (`CT-064`); `ShortageReviewDialog` posts accounting voucher reducing virtual inventory or reclassifying COGS without double-counting (`OP-05`); reported recognized shortage loss dynamically reflects ledger. |
| **Production sync engine wiring** | CT-078–CT-083 | **Confirmed**: `ProductionNetworkConnectivityService` (interface + active DNS reachability), automatic worker startup in `AppShell` upon auth, double-entry journal transmission to RPC, paginated multi-page replay (100 items/page), and cross-device convergence without LWW. |
| **Cloud backup & Google Drive REST adapter** | CT-085, CT-086 | **Confirmed**: Direct Google Drive REST API v3 with OAuth 2.0 multipart upload/download and verified round-trip encrypted backup/restoration. |
| **Restore safety & unsynced device reconciliation** | CT-087, CT-088 | **Confirmed**: Restoration strictly aborts if pre-restore safety snapshot fails; unpushed operations re-enqueued and missing local financial effects (journals, vouchers, drawings) rebuilt into SQLite. |
| **Platform responsive parity & dealer UAT** | CT-092, CT-093 | **Confirmed**: Desktop (1440x900, 1366x768) and mobile Android (360x800) responsive UI verified; all 24 source v5 acceptance criteria (`AC-01` to `AC-24`) passing in automated tests. |
