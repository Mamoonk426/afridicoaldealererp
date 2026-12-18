# Transaction Reversal & Correction Matrix

This matrix records the audited implementation state before the unified correction-history work and the target workflows for each posted transaction type. Posted financial rows and journals remain immutable: every correction is represented by a linked reversal and, when needed, a replacement transaction posted through its approved domain workflow.

## Classification

- **Reversible**: can be reversed without replacement through the linked journal reversal workflow.
- **Correctable**: can be reversed and replaced through a domain service.
- **Restricted**: reversal/correction is allowed only after dependent transactions are resolved or through the complete-deal workflow.
- **Journal-only**: has no domain record; replacement is limited to a balanced standalone journal entry.

## Matrix

| Transaction type | Existing implementation | Reversible? | Correctable? | Target workflow | Accounting / inventory / party / bank impact | Dependencies and validation | Required tests |
|---|---|---|---|---|---|---|---|
| Purchase | `DealService.confirmPurchasePosting`, `FinancialReversalService`; generic journal replacement is blocked | Yes, if no active sale, delivery, payments, expenses or shortages | Restricted: correction creates a new deal + purchase | Reverse the original purchase journal (releases the virtual inventory lot, marks purchase/deal reversed), then allocate a new deal number and post the corrected purchase through `DealService` | Dr. Virtual Inventory / Cr. Supplier Payable reverses; supplier balance returns to pre-purchase; inventory lot released; corrected deal creates new lot and payable | Block active sale, delivery, unreversed deal payments, unreversed deal expenses, approved shortage; new deal allocation requires enrolled device | Pure reversal; replacement creates new deal; linked dependency rejection; rollback on replacement failure |
| Sale | `DealService.finalizeSalePosting`, `FinancialReversalService`; sale reversal reopens deal to `pending_sale` | Yes, if no active receipts/expenses/approved shortage | Yes | Reverse the original sale journal (reopens deal, restores virtual inventory lot), then finalize corrected sale through `DealService`; append a corrected delivery record when sold weight changes | Original revenue/receivable/COGS/inventory legs reverse; corrected sale reposts revenue, receivable and COGS; inventory released again; customer balance reflects replacement only | Block active customer receipts, unreversed deal expenses, approved shortage; delivery correction must match corrected sold weight; sale cannot change customer to supplier | Pure reversal; rate correction; weight correction with appended delivery; dependency rejection; rollback on failure |
| Customer receipt | `PaymentService.postReceivePaymentVoucher`, `FinancialReversalService` | Yes | Yes | Reverse the original receipt journal (marks voucher reversed), then post replacement receipt through `PaymentService` | Bank/cash and customer balance reflect only replacement; unreferenced vouchers never alter deal status; deal-referenced vouchers update deal payment status through projections | Require reason; replacement validated by `ReceivePaymentDraft`; insufficient funds irrelevant for receipts; deal reference optional | Reversal restores balances; replacement updates accounts/party only once; unreferenced receipt does not change deal; retry does not duplicate |
| Supplier payment | `PaymentService.postMakePaymentVoucher`, `FinancialReversalService` | Yes | Yes | Reverse original payment voucher, then post replacement payment through `PaymentService` | Paying account and supplier party balance reflect only replacement; deal payment status updated only through projections | Insufficient funds check applies to replacement; mandatory party and positive amount; optional deal reference; archived account/party rejected | Reversal of genuine payment is explicit and auditable; replacement funds check; balances correct; no duplicate journal |
| Expense (direct / freight) | `ExpenseService.postDirectExpenseVoucher` / `postTransportFreightPayment`, `FinancialReversalService` | Yes, if no mixed/general sharing | Yes | Reverse original expense voucher, then post replacement direct expense for the same deal through `ExpenseService` | Unsold deal: reverse inventory capitalization; sold deal: reverse COGS adjustment; paid mode restores bank/cash; on-account mode removes payable; replacement reposts according to current deal state | Shared/mixed expense vouchers require separate correction; deal must be posted; on-account payee must be active transporter/service provider; insufficient funds for paid replacement | Pure reversal unsold and sold deal; replacement paid/on-account; shared-expense rejection; balances and COGS correct |
| Expense (general operating) | `ExpenseService.postGeneralExpenseVoucher`, `FinancialReversalService` | Yes | Yes | Reverse original voucher, then post replacement general expense through `ExpenseService` | Bank/cash and operating expense reflect only replacement; no party or deal impact | Paid-only, active account, sufficient funds, itemized positive lines | Reversal restores bank/cash and overhead; replacement posts correct amount; no deal/party changes |
| Owner drawing | `PaymentService.postOwnerDrawingVoucher` (stored in `payment_vouchers` as `owner_drawing`), `FinancialReversalService` | Yes | Yes | Reverse original drawing journal/voucher, then post replacement drawing through `PaymentService` | Paying account and owner equity contra reflect only replacement; never operating expense or party balance | Active account, positive amount, sufficient funds | Reversal reduces equity contra and restores funds; replacement does not affect profit or party ledgers; funds check |
| Shortage adjustment | `DeliveryService.approveShortage` (`deal.shortage_approved`), `FinancialReversalService` currently resolves as journal-only | Yes, once shortage target is resolved | Yes | Resolve delivery target from outbox/memo, reverse shortage journal, return delivery to shortage-review state, then re-approve with corrected review date/notes through `DeliveryService` | Reverses shortage loss and COGS reclassification/inventory reduction; replacement reposts at purchase cost basis; supplier/customer balances unchanged | Only approved delivery with positive shortage; purchase must exist; sale state determines COGS vs inventory credit; preserve delivery history | Pure shortage reversal restores delivery status; replacement re-approves once; COGS/inventory/shortage loss correct; no party effect |
| Internal transfer | `PaymentService.postInternalTransferVoucher`, `FinancialReversalService` | Yes (both legs together) | Yes | Reverse the single transfer voucher/journal, then post replacement transfer between source/destination accounts | Source and destination account balances reflect only replacement; total owned funds unchanged; no party/revenue/expense effect | Source and destination accounts distinct and active; sufficient source funds for replacement | Reversal moves both legs back together; replacement validates funds; total owned funds invariant; no party entries |
| Journal-only | `FinancialReversalService.reverseAndReissue` with optional replacement draft | Yes | Yes, balanced replacement only | Post one linked reversal/reissue journal containing inverse original legs plus balanced replacement legs | Only journal entries/lines change; no domain side effect | Reject generic replacement for domain transactions; validate balanced replacement; closed-period policy applies | Pure reversal; balanced replacement; unbalanced rejection; domain-target replacement rejection; closed period adjustment |

## Discovered functionality

- `FinancialReversalService` already posts immutable linked reversal journals, optionally combined with a replacement journal for journal-only entries.
- Reversal resolution supports purchase, sale, payment voucher, expense voucher, legacy owner-drawing table and journal-only targets.
- Complete-deal reversal preview and cancellation exist for all remaining deal postings.
- Existing reversal UI is available from ledgers, voucher lists and deal detail screens; purchase/sale actions are routed to the complete-deal workflow where required.
- No unified correction-history table, replacement workflow controller, or correction-history UI existed before this change.

## Discovered gaps

- No persisted chain linking `Original → Reversal → Replacement` with correction reason/date/status/sync references.
- No service or UI to reverse and replace a payment voucher, expense voucher, sale or drawing through domain services in one atomic transaction.
- Shortage journals have no explicit domain target and were exposed only as journal entries, not as delivery corrections.
- Sale re-finalization rejects changed weights because existing delivery weights are immutable in the current workflow.
- Correction history and sync status were not visible to users.

## Implemented slice

- Added `transaction_corrections` table and schema v9 migration.
- Added `TransactionCorrectionService` with atomic reverse-only and reverse-and-replace workflows, correction-history persistence, and sync-status lookup.
- Added explicit shortage reversal domain targeting and delivery re-review reset.
- Added append-only delivery correction records for sale weight corrections.
- Added correction-history providers and UI entry point.
- Added unit tests for correction history, replacement atomicity, dependencies and rollback.
