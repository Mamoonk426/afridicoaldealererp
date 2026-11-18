# COAL TRADING ERP
Frontend & Integration Specification
Flutter UI design tokens, screen contracts, routing, validation, state and backend boundaries

| **DOCUMENT CONTROL** | **VALUE**                                                                        |
|----------------------|----------------------------------------------------------------------------------|
| **Document**         | 04 / FRONTEND                                                                    |
| **Version**          | 1.0 – AI-agent implementation pack                                               |
| **Status**           | Working draft / confirmed rules + clearly marked proposals                       |
| **Prepared**         | 23 October 2026                                                                  |
| **Authority**        | v5 confirmed decisions \> v3 changes \> original 44; proposals explicitly marked |

Source basis: Coal Trading ERP Requirements & Architecture v5 (23 Oct 2026), Architecture & Business Rules v3, and Business Requirements 1-44. Later user-approved clarifications in v5 take precedence. Proposed choices are not represented as dealer approvals.

# 1. UI and product-contract principles

- One desktop + Android experience with the SAME domain operations and input validations; adapt component arrangement instead of changing accounting rules.

- A page reads normalized view models and dispatches one command per operator intention. The UI does not write SQL, change balances directly, or independently post each side of a payment.

- Provide explicit state for offline/queued/synced/conflict; do not show network or posted-success messages without actual confirmed results.

- When source data is unknown, display an em dash rather than invented zero balances; actual zero must be shown as a real numeric zero.

- At-sale payments are separate linked sub-events; no payment reference → no deal-status update; receipt-format switch never creates a sale.

# 2. Design tokens — current approved Stitch baseline

## 2.1 Typography

Inter is the required font family throughout the application. Use it for headings, labels, form controls, table content, buttons and financial values. New screens should inherit the centralized `AppTheme` typography instead of setting a different font family locally. Numeric financial values should use tabular alignment where supported.

## 2.2 Iconography

Lucide Icons are the standard icon system for the project. Use Lucide icons for navigation, buttons, form affordances, empty states, status indicators and feature actions. Keep icon sizing, stroke weight and color aligned with the surrounding text and the shared theme tokens. Do not introduce a second icon library for new UI without an explicit design decision.

| **Token**             | **Desktop value / rule**                                                                                                    |
|-----------------------|-----------------------------------------------------------------------------------------------------------------------------|
| **Sidebar**           | Fixed 240 px, \#111827 charcoal, nine navigation items, Amber active state.                                                 |
| **Workspace**         | Background \#F8FAFC, 24px content padding; white surfaces \#FFFFFF.                                                         |
| **Primary accent**    | \#F59E0B amber gold; text \#111827, supporting \#334155; success \#059669, error \#DC2626.                                  |
| **Type**              | Inter; page heading 26–28 px; section headings 17–18; labels/rows 13–14 px.                                                 |
| **Components**        | 14–16px card radius, 10px controls, 44–48px controls, 8px spacing grid, Lucide-like line icons.                             |
| **Elevation**         | 75% restrained enterprise SaaS + 25% subtle soft neumorphism on OUTER cards; flat forms and tables.                         |
| **Desktop targets**   | Design at 1440×900; remain usable at 1366×768 with natural scroll; no tiny fonts.                                           |
| **Android**           | Same features and validation where feasible; responsive navigation (proposed bottom/rail/drawer), no fixed desktop sidebar. |
| **Amounts and units** | PKR (Rs), MT; numeric formatting with real null/unknown as —; input validation uses precise decimal arithmetic.             |
| **Accessibility**     | Keyboard reachable, visible focus, screen-reader labels, dialog focus return, readable contrast, no color-only status.      |

# 3. Fixed desktop navigation and route guards

| **Sidebar order**        | **Route family / active context** |
|--------------------------|-----------------------------------|
| **01 Dashboard**         | /dashboard                        |
| **02 Coal Deals**        | /deals                            |
| **03 Pending Sales**     | /pending-sales                    |
| **04 Dispatches**        | /dispatches                       |
| **05 Parties & Ledgers** | /parties                          |
| **06 Bank & Cash**       | /bank-cash                        |
| **07 Expenses**          | /expenses                         |
| **08 Reports**           | /reports                          |
| **09 Settings**          | /settings                         |

**Sidebar transport shortcut [Confirmed — owner instruction, 31 October 2026]:** Show “Trucks & Drivers” beside Dispatches in the expanded sidebar and collapsed icon rail. It opens the existing Truck & Driver Directory as a navigable workflow page at `/transport/trucks-drivers`; remove its card from Settings. The nine main destinations remain unchanged, and Back returns to the prior surface.

Route guard order (proposed): has signed-in owner session → has enrolled device → unlocked PIN → required initial balance/go-live setup if posting is requested → permitted transaction/period state. Read-only screens may show safe incomplete-accounting indicators where authorization is valid. Never use the sidebar role label as the only access control.

**Workspace chrome [Confirmed — owner instruction, 18 November 2026]:** Remove the duplicated global feature/folder title bar on mobile and desktop surfaces and detail wrappers. Retain page-specific headings, accessible Back controls, the grouped mobile sub-navigation and compact/tablet drawer access. Sync status remains available in the desktop sidebar and mobile More menu; terminal lock remains accessible in those same navigation surfaces. All headings continue to use the bundled Inter typography specified in §2.1.

## 3.1 Workflow navigation — owner confirmed, 30 October 2026

Party ledgers, account statements, transaction entry, master-data entry, settings forms, and operational review workflows open as proper navigable pages rather than modal dialogs. Each page has Back navigation and returns saved or cancelled results to its caller. Keep the nine root destinations and preserve the parent screen when returning. PIN recovery remains outside the protected workspace. Small selection/date pickers, explicit confirmations, destructive-action confirmations, and restore-impact approval remain modal. This presentation decision does not change financial posting, validation, security policy, or synchronization behavior.

**Surface-only sidebar [Confirmed — latest owner instruction, 30 October 2026; supersedes detail icon rail]:** Detail, report and workflow pages hide the sidebar completely, including the icon rail, drawer and expand/hide controls. Sidebar controls work only on the nine main surface/folder screens. Desktop surfaces retain the existing 240px expanded / 72px collapsed option and preserve the chosen state across folder changes and detail-page round trips. Compact surfaces retain the open/close drawer control. Back returns from details to the unchanged surface navigation state.

# 4. Complete 38-screen baseline map + v5 adjustments

Owner-supplied branding: `assets/icons/Sunset Coal Loading Site.png` is used in the animated startup splash, expanded/collapsed sidebar and receipt previews/PDFs. The splash fades/scales in over 2.2 seconds before replacing itself with the existing authentication gate. `assets/icons/Afridi Coal Dealer Loader Icon.png` supplies the Android density-specific launcher icons and Windows ICO. Android's initial launch background matches the splash charcoal. Receipt branding remains a pure read operation and does not change saved business identity or financial records. Native launcher-icon changes require rebuilding the application.

| **No. / screen**              | **Suggested route**      | **Required adjustment / invariant**                                       |
|-------------------------------|--------------------------|---------------------------------------------------------------------------|
| **01 Login**                  | /auth/login              | Initial Supabase authentication; online enrollment.                       |
| **02 PIN Setup**              | /auth/pin/setup          | Local six-digit enrollment.                                               |
| **03 PIN Unlock**             | /auth/pin/unlock         | Five attempts approved; lockout recovery proposed.                        |
| **04 Forgot Password**        | /auth/forgot             | Verified email reset; policy pending.                                     |
| **05 Check Your Email**       | /auth/check-email        | No fake sent status.                                                      |
| **06 Create New Password**    | /auth/password-reset     | Token/session validation.                                                 |
| **07 Dashboard**              | /dashboard               | Correct scope-aware real KPIs.                                            |
| **08 Coal Deals Management**  | /deals                   | Draft / Pending Sale / Completed; device-prefixed display number.         |
| **09 New Coal Deal Entry**    | /deals/new               | Draft unposted, purchase rate×MT.                                         |

| **10 Pending Sales**          | /pending-sales           | Purchase posted; sale still unfinalized.                                  |
| **11 Complete Pending Sale**  | /deals/:id/complete-sale | Mine No., actual sold weight, manual confirm; optional immediate receipt. |
| **12 Coal Deal Details**      | /deals/:id               | Three print variants; GL and sale/payment status links.                   |
| **13 Dispatch & Truck**       | /deals/:id/dispatch      | Reusable truck/driver masters; no multi-attempt feature.                  |
| **14 Weighbridge & Delivery** | /deals/:id/weighments    | Net/timestamp, shortage review, measured vs billed distinct.              |
| **15 Parties Directory**      | /parties                 | Unified party identity, duplicate warning.                                |
| **16 Unified Party Ledger**   | /parties/:id/ledger      | Signed net, each voucher once.                                            |
| **17 Bank & Cash Overview**   | /bank-cash               | Owned accounts + Owner Drawings action.                                   |
| **18 Account Statement**      | /bank-cash/accounts/:id  | Actual posted account movements only.                                     |
| **19 Internal Transfer Form** | /bank-cash/transfers/new | Two owned accounts, one logical transfer.                                 |

| **No. / screen**                  | **Suggested route**     | **Required adjustment / invariant**                                    |
|-----------------------------------|-------------------------|------------------------------------------------------------------------|
| **20 Receive Payment**            | /payments/receive       | One account, optional deal reference; no auto deal status if empty.    |
| **21 Make Payment**               | /payments/pay           | One account; optional deal ref; block insufficient funds.              |
| **22 Expense Management**         | /expenses               | Itemized paid-only cost and separate general expenses.                 |
| **23 Record New Expense**         | /expenses/new           | REMOVE Unpaid toggle; require paying account; Owner Drawings separate. |
| **24 Reports Center**             | /reports                | Eight report families.                                                 |
| **25 Deal Profitability**         | /reports/profitability  | Inventory/COGS and cross-period rules; avoid net profit guessing.      |
| **26 Settings**                   | /settings               | Auth, business, backup, sync controls.                                 |
| **27 Add / Edit Party**           | /parties/new            | Email optional; Notes mandatory per older rule until changed.          |
| **28 Add Bank Account**           | /bank-cash/accounts/new | Require bank/number/label/IBAN; Cash in Hand separate.                 |
| **29 Backup & Restore**           | /settings/backup        | Validate restore and preserve unsynced data.                           |
| **30 Data Synchronization**       | /settings/sync          | Status from real queue; immutable financial conflicts.                 |
| **31 Edit Business Preferences**  | /settings/business      | Editable identity; PKR / MT baseline.                                  |
| **32 Purchase Report**            | /reports/purchases      | All recorded purchases (including pending sale).                       |
| **33 Sales Report**               | /reports/sales          | Finalized sales only; sold weight must be real.                        |
| **34 Pending Sales Report**       | /reports/pending        | No invented price or profit.                                           |
| **35 Party Ledger Report**        | /reports/parties        | Signed balances only if records are complete.                          |
| **36 Bank & Cash Report**         | /reports/bank-cash      | Do not infer funds from sales.                                         |
| **37 Expense Report**             | /reports/expenses       | Aggregate costs not duplicate items.                                   |
| **38 Dispatch & Delivery Report** | /reports/dispatch       | No inferred delivery/weight from purchased data.                       |

ADDITIONAL WORKFLOWS (not among the original 38 screens, proposed UX coverage): Go-Live Opening Balance setup; Driver/Truck Directory & editor; transaction reversal/adjustment; Owner Drawings form; three-format receipt selector/preview; accounting period close. Implement as pages, drawers or dialogs only after UX approval.

**Purchase expense flow [Confirmed — owner instruction, 31 October 2026]:** New/Edit Purchase Draft offers “Add Expense” before confirmation for optional direct landed costs. Save Draft retains entered expense details without posting. Confirm & Post validates funds and posts the purchase and each paid expense voucher atomically, with one owned account per voucher. Deal Details remains available for later auditable costs, but is not required for costs entered during purchase.

**Purchase-to-sale flow [Confirmed — owner instruction, 1 November 2026]:** New/Edit Purchase Draft offers an optional sale section. When enabled, require a customer distinct from the supplier, Mine No., manually entered sold MT, sale rate and date. Save Draft stores an unposted sale linked to the draft deal. Offer both “Confirm & Post” for purchase only and “Confirm Purchase & Finalize Sale” for direct completion. The latter reviews the operation, commits purchase and any staged expenses, then finalizes the one linked sale atomically. A saved sale remains prefilled in the later Pending Sale completion screen when the dealer posts purchase only.

# 5. Reusable Flutter components and interaction states

| **Widget / pattern**       | **Contract**                                                                                    |
|----------------------------|-------------------------------------------------------------------------------------------------|
| **AppShell**               | Exactly nine sidebar items; role label Dealer; route-aware active state; mobile parity.         |
| **AmountField**            | Exact fixed-point input, Rs prefix, explicit null vs zero; min/max by use case.                 |
| **WeightField**            | MT, suggested 3 decimals; cannot silently copy purchased to sold/delivered.                     |
| **PartySearch**            | One unified party lookup; duplicate-warning when creating; no customer/supplier roles.          |
| **OwnedAccountPicker**     | Actual owned account only; Cash and Bank; no fabricated balances.                               |
| **DealReferencePicker**    | Optional unless invoked by sale-time payment; clear choice means no deal-status effect.         |
| **TransactionFooter**      | Save Draft or Confirm/Post; disabled until valid; duplicate click suppression.                  |
| **ReversalDialog**         | Requires reason, source reference, open-period policy; never DELETE a posted journal.           |
| **SyncIndicator**          | States queued/syncing/acknowledged/conflict; labels must reflect actual operation state.        |
| **StatusBadge**            | Deal state separate from purchase supplier-payment state and sales collection status.           |
| **ReportFilterBar**        | Use correct date scope by report, preserve filters for export.                                  |
| **ReceiptVariantSelector** | Exactly Purchase Only / Sale Only / Combined; read-only; Combined internal/authorized.          |
| **DocumentExport**         | PDF and XLSX with real scope, document number and filtering; no hidden mutations.               |
| **BlockingState**          | Clearly show locked/revoked/not initialized/unsupported offline action with user recovery path. |

# 6. Form validation / visibility matrix

| **Workflow**          | **Fields required**                                                                             | **Posting rule / UI response**                                                          |
|-----------------------|-------------------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------|
| **Confirm purchase**  | Supplier, truck/driver, purchase date, weight MT, per-MT rate, applicable costs                 | Draft may omit required posting fields. Confirm computes amount and posts once.         |
| **Finalize sale**     | Existing purchased deal, customer, Mine No., delivered/billable MT, per-MT sale rate, sale/delivery date, manual confirm | Confirm delivery from that weight, show shortage and dealer cost adjustment for review; immediate payment remains optional. |
| **Receive payment**   | Party, owned account, positive amount, movement date; deal reference optional                   | No deal reference → show info that deal statuses remain unchanged.                      |
| **Make payment**      | Party, owned account, amount, movement date; deal reference optional                            | Block insufficient available funds; one owned account only.                             |
| **Direct expense**    | Paid amount, itemized description(s), deal, paying account, transaction date                    | No Unpaid toggle; do not double-count deal aggregate.                                   |
| **General expense**   | Paid amount, description(s), paying account, date; no deal required                             | No cash change twice; no arbitrary deal allocation.                                     |
| **Owner drawing**     | Amount, paying account, date; reason optional                                                   | Equity/drawings movement; not an expense.                                               |
| **Bank registration** | Bank name, account label, account number, IBAN; branch optional                                 | Store identifiers as text; no opening balance auto deposit.                             |
| **Party creation**    | Name, phone, address, Notes (older required); email optional                                    | Name duplicate warning; notes policy awaiting approval.                                 |
| **Weighment**         | Deal, actual net MT, timestamp; gross/tare optional with source                                 | A weighment alone does not mark Delivered. Sale finalization confirms delivery from its explicitly entered weight. |

**Sale delivery integration [Confirmed — owner instruction, 1 November 2026]:** Both the Pending Sale completion screen and direct purchase-to-sale action label the entered MT as delivered/billable weight and present purchased-versus-delivered shortage before confirmation. Sale, delivery, and any purchase-cost shortage reclassification commit atomically. If a delivery was already confirmed, its weight must match; an approved shortage is never posted twice. The reviewed sale/delivery date supplies the delivery date when the sale creates the delivery record.
| **Print receipt**     | Existing deal + selected variant; sale required for sale-only/combined                          | No posting. Combined may expose commercial costs.                                       |

# 7. Application command and result contracts (proposed)

Use typed Dart request and response models independent of UI widgets. Feature services own these commands and integration calls; providers expose their state to the UI. The server authoritative API shape below is a proposed integration boundary; it is not an existing endpoint and must be implemented and versioned. Wire format is implementation-specific.

| **Command**               | **Request essentials**                                                                 | **Successful result / errors**                                                                |
|---------------------------|----------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------|
| **ConfirmPurchase**       | operation_uuid, draft_uuid, supplier_id, truck_id, purchase_date, MT, rate, cost_lines | deal_id, document_no, journal_id, sync_state; invalid_input, locked_period, conflict          |
| **FinalizeSale**          | operation_uuid, deal_uuid, customer_id, mine_no, sold_MT, rate, date, optional receipt | sale_id, journal_ids, collection_status; missing_purchase, invalid_weight, insufficient_funds |
| **PostPartyPayment**      | operation_uuid, party_id, account_id, amount, direction, date, deal_id?                | voucher_id, party_projection, account_projection; duplicate, invalid_deal, insufficient_funds |
| **PostExpense**           | operation_uuid, lines\[\], scope, account_id, deal_id?, date                           | expense_id, voucher_id; invalid_scope, duplicate_cost, insufficient_funds                     |
| **PostOwnerDrawing**      | operation_uuid, owner_account_id, amount, date, note?                                  | drawing_id, journal_id; insufficient_funds                                                    |
| **RecordWeighment**       | operation_uuid, deal_id, timestamp, net_MT, gross/tare?, source                        | weighment_id, potential_difference; invalid_measurement                                       |
| **ReverseFinancialEvent** | operation_uuid, original_uuid, reason, open_period_date                                | reversal_id, effect_summary; already_reversed, locked_period                                  |
| **SyncPush/SyncPull**     | operation_id batch / server cursor                                                     | applied\|duplicate\|conflict\|rejected and watermark; auth_expired                            |

# 8. Integration handling and offline UX

- All button handlers dispatch one provider command backed by a feature service and show local commit state separately from remote sync acknowledgement; do not label “Bank transfer successful.”

- Compose Supabase JWT/auth headers using verified client SDK sessions; token refresh and auth errors handled by one adapter. RLS determines remote access; local PIN does not authorize cloud RPC.

- Use local Drift streams exposed through Riverpod `StreamProvider`/`FutureProvider` for screen state; loading/error/empty/queued/conflict states are first-class and testable.

- A network failure must not roll back an already valid offline local operation; maintain its outbox state and show retry indicator.

- On server rejection for a locally posted financial event, do not silently discard or rewrite it. Hold for review/reconciliation with clear error code.

- Receipt and report PDF/XLSX output is a pure query/render pipeline, not a financial write. Document download/print uses current saved data only.

- An empty table must say no records in current filter or preview, not fake zero balances; avoid illustrative data in production.

# 9. Error codes, testing and accessibility

| **Error family**         | **UX pattern / test**                                                                          |
|--------------------------|------------------------------------------------------------------------------------------------|
| **invalid_input**        | Inline validation; keep form values; accessible label; never submit.                           |
| **insufficient_funds**   | Block command, show selected account and required amount (only with actual known balances).    |
| **duplicate_operation**  | Show original operation reference/status; do not reapply financial effect.                     |
| **locked_period**        | Explain current-period adjustment/reversal path; direct edit blocked.                          |
| **missing_dependency**   | Queue dependent event or direct operator to missing purchase/sale; never invent parent record. |
| **conflict_financial**   | Stop auto-resolution; offer reconciliation workflow with preserved original event.             |
| **sync_unavailable**     | Keep local valid transaction queued; indicate not yet cloud-confirmed.                         |
| **auth_expired**         | Protect session and prompt reauth for remote work; preserve local unsent changes.              |
| **restore_incompatible** | No overwrite; display validation reason, no partial restore.                                   |

# 10. Frontend acceptance checklist

- 1440×900 desktop shows correct nine-item dark sidebar without invented “Weighbridge” item; 1366×768 and Android do not clip fields.

- All forms visibly distinguish Draft/Posted, Pending/Completed, Deal Payment Status, account sync status.

- Receipt variant selector changes only rendered document fields; NEVER inserts sale or purchase.

- When payment is submitted without a deal ref, the UI shows party/account update but specific deal status remains unchanged.

- Expense form always requires paid account; no Unpaid status; owner withdrawal not hidden in expenses.

- All major reports export using correct scope/dates and do not fabricate sold or delivered weight.

- Keyboard navigation, visible focus, errors with text explanations, accessible dialog focus and table headers.
