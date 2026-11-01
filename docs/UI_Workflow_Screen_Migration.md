# Workflow dialogs converted to pages

Owner instruction: party ledgers and similar workflows throughout the application must be proper screens. This is a CT-092 navigation/UI maintenance slice; CT-003, CT-039 and CT-045 prerequisites are confirmed and implemented. The owner's instruction is recorded in frontend specification §3.1. No schema, repository, accounting command, or new security policy is introduced.

## Page behavior

`ErpWorkflowScreen` provides a full Scaffold, page heading and Back navigation. Its `open<T>` helper pushes a normal `MaterialPageRoute<T>` with a named route, preserving typed save/cancel results. Detail pages use `ErpWorkspaceRoute` without sidebar navigation; PIN recovery explicitly excludes the protected workspace. Parent routes remain mounted, preserving list/filter state and supporting nested navigation such as party list → ledger → receipt → ledger → party list.

Latest owner instruction supersedes the earlier detail icon rail: detail, report and workflow routes have no sidebar, icon rail, drawer or sidebar toggle. Expand/hide controls are preserved on the main surface screens only. The desktop surface retains its 240px expanded / 72px collapsed choice across folder navigation and Back from details; phone/tablet surfaces retain their drawer control. Deal, purchase/sale, receipt, backup, sync and transport-directory entry points also use the navigation-free detail layout.

The former widgets and files were renamed from `*Dialog` / `*_dialog.dart` to `*Screen` / `*_screen.dart`, and all application/test imports and callers were migrated. Dialog width/height constraints and close icons were removed from these workflows. Forms and statements use the available page area with scrolling; compact footer actions and bank-account tiles wrap instead of overflowing.

## Converted workflows

| Workflow | Page / route |
|---|---|
| Party ledger | `PartyLedgerScreen` · `/parties/:id/ledger` |
| Account statement | `AccountStatementScreen` · `/bank-cash/:id/statement` |
| Add/edit party | `PartyFormScreen` · `/parties/new`, `/parties/:id/edit` |
| Receive payment | `ReceivePaymentScreen` · `/payments/receive` |
| Make payment | `MakePaymentScreen` · `/payments/make` |
| Transfer funds | `TransferFundsScreen` · `/bank-cash/transfer` |
| Owner drawing | `OwnerDrawingScreen` · `/bank-cash/owner-drawing` |
| General expense | `AddGeneralExpenseScreen` · `/expenses/new` |
| Direct expense | `AddDirectExpenseScreen` · `/deals/:id/expenses/new` |
| Freight payment | `PayFreightScreen` · `/deals/:id/freight` |
| Go-live opening balances | `GoLiveWizardScreen` · `/settings/opening-balances` |
| Opening adjustment | `OpeningBalanceAdjustmentScreen` · `/settings/opening-balances/adjust` |
| Financial reversal | `FinancialReversalScreen` · `/settings/reversals` |
| Business profile | `EditBusinessProfileScreen` · `/settings/business-profile` |
| Confirm delivery | `ConfirmDeliveryScreen` · `/deals/:id/delivery` |
| Review shortage | `ShortageReviewScreen` · `/deals/:id/shortage-review` |
| Record weighment | `RecordWeighmentScreen` · `/dispatches/weighments/new` |
| Add bank account | Banking entry page · `/bank-cash/accounts/new` |
| Add/edit truck | Transport entry page · `/transport/trucks/new`, `/transport/trucks/edit` |
| Add/edit driver | Transport entry page · `/transport/drivers/new`, `/transport/drivers/edit` |
| Google Drive configuration | Backup connection page · `/settings/backup/google-drive` |
| Inspect sync operation | Sync detail page · `/settings/sync/operations/:operationId` |
| PIN recovery | `PinRecoveryScreen` · `/auth/pin/recovery`; no protected workspace |

## Remaining dialogs

The application-wide call-site audit leaves only purchase/sale posting confirmations, deletion confirmations, receipt-variant selection, combined-receipt authorization, restore-impact approval, and sync-conflict acknowledgement, plus framework date/file pickers. Reports were already full pages. No ledger, account statement, transaction form, master-data form, or settings/review workflow is launched with `showDialog`.

## Verification

Current validation: **1,011 tests passed**, including all **29 workflow-navigation/sidebar/keyboard tests** and **228 render/scroll checks**. The separate five-check nine-module navigation suite also passed. Static analysis reports **no issues**; `git diff --check` is clean. Current desktop and phone detail previews without any sidebar are under `/tmp/erp-detail-no-sidebar/{1440,390}/`.

`workflow_screen_navigation_test.dart` checks real party/account entry points on desktop and phone, nested Back navigation, preselected party preservation, parent state preservation, named PageRoute presentation, authenticated workspace visibility, isolated PIN recovery, typed route results, keyboard-safe expense entry, and no journal/voucher/outbox changes from opening or cancelling workflows. It also exercises each public workflow opening API. Existing expense-entry tests additionally verify successful save and return to the calling screen.

Sidebar cases verify that details expose no sidebar, drawer or navigation toggle; surface expansion/collapse at 1440 and 1366 desktop widths; preservation of both surface states through nested details and Back; and surface-folder navigation without resetting the chosen state. Phone/tablet cases verify that the drawer remains usable on the surface, disappears on details, and works again after Back.

`stitch_screen_review_test.dart` covers 57 page/tab surfaces at 1440×900, 1366×768, 800×1000 and 390×844, including scrolled content: 228 checks. Additional screens include PIN recovery, Google Drive configuration, truck/driver forms, sync-operation inspection and shortage review. Its records are isolated test fixtures created through domain services.

```sh
flutter analyze lib test
flutter test --timeout 45s
flutter test test/widget/desktop_mobile_ui_test_suite.dart --timeout 45s
STITCH_CAPTURE_DIR=/tmp/erp-workflow-pages flutter test test/widget/stitch_screen_review_test.dart --timeout 30s
```

No new owner approval is outstanding for this navigation change. Native Windows/Android acceptance remains a release verification step under CT-093; widget checks do not replace device testing.
