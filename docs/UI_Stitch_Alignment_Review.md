# Stitch UI alignment review

Reviewed 2026-10-30 against the local `stitch_coal_trading_erp_design/` HTML and PNG exports. Maintenance slice: **CT-092**, desktop/mobile UI coverage. Its prerequisites CT-003, CT-039, and CT-045 are marked confirmed and implemented in the ticket list. No database migration or new posting policy is introduced by this UI work.

## Authoritative baseline

The five numbered project documents and the owner's v5 confirmed decisions govern behavior. The approved frontend tokens take precedence over conflicting typography in generated mockups: bundled Inter, Lucide icons, 240px charcoal sidebar, nine navigation items, amber actions, #F8FAFC workspace, white surfaces, 24px gutters, and responsive controls. Inter is bundled with its OFL license so typography works offline.

Follow-up: ledger, statement, form, and review workflows now use full pages with Back navigation; see [workflow page migration](UI_Workflow_Screen_Migration.md).

Shared components now cover page headings, metrics, banners, responsive rows/tiles, form/preview columns, report tables with visible horizontal scrollbars, dialogs, tabs, and report workspace routes. Desktop forms use a main form plus preview where appropriate; compact forms stack and scroll. Confirmation dialogs retain intrinsic sizing support.

## Screen matrix

Each numbered screen below is included in the automated render/scroll matrix at **1440×900, 1366×768, 800×1000, and 390×844**. This is responsive render validation, not a pixel-diff claim. Existing workflow tests separately check validation, navigation, and posting behavior.

| Stitch screen | Flutter surface | Alignment and retained behavior |
|---|---|---|
| 01 Login | `LoginScreen` | Split authentication layout, bundled typography, amber controls; real authentication retained. |
| 02 PIN setup | `PinSetupScreen` | Shared authentication styling and six-digit input. |
| 03 PIN unlock | `PinUnlockScreen` | Responsive lock screen, keypad and recovery actions. |
| 04 Password recovery | `ForgotPasswordScreen` | Authentication form hierarchy and validation. |
| 05 Check email | `CheckEmailScreen` | Confirmation layout and recovery navigation. |
| 06 New password | `CreateNewPasswordScreen` | Password form styling and validation. |
| 07 Dashboard | `DashboardScreen` | Six financial KPIs, operational cards, quick actions, saved-data monthly charts, recent-deal table. |
| 08 Coal deals | `DealsScreen` | Summary cards, status/search controls, desktop table and compact cards. |
| 09 New coal deal | `PurchaseDraftScreen` | Purchase form, aligned inputs, responsive sections and draft lifecycle. |
| 10 Pending sales | `PendingSalesScreen` | Inventory metrics, search/filter controls, desktop table and compact details; finalization retained. |
| 11 Complete pending sale | `FinalizeSaleScreen` | Purchase context, customer/sale fields, receipt section, preview and confirmation. Supplier cannot be the customer on the same deal. |
| 12 Deal detail | `DealDetailScreen` | Financial cards, itemized costs, purchase/sale, payments, logistics, audit tabs, receipt action. Both exported detail variants map to the same saved deal. |
| 13 Dispatch/trucks | `DispatchesScreen` | Operational filters, saved dispatch details and responsive actions. |
| 14 Weighbridge | `RecordWeighmentScreen` | Actual recorded weight form with shared dialog/input theme. |
| 15 Parties | `PartiesScreen` | Balance summary, searchable directory and party actions. |
| 16 Unified ledger | `PartyLedgerScreen` | Signed balance, statement layout and responsive actions; animated variant shares this implementation. |
| 17 Bank/cash | `BankingScreen` | Owned-funds metrics, account cards and account actions. |
| 18 Account statement | `AccountStatementScreen` | Scrollable account details and transaction table; compact-width fix. |
| 19 Internal transfer | `TransferFundsScreen` | Wide form and live source/destination balance preview; stacked compact layout. |
| 20 Receive payment | `ReceivePaymentScreen` | Form and live signed-balance preview; amount/date fields stack on compact devices. |
| 21 Make payment | `MakePaymentScreen` | Form and live signed-balance preview; both exported variants share the one-account voucher workflow. |
| 22 Expenses | `ExpensesScreen` | Expense summary and actions, shared theme and operational copy. |
| 23 Record expense | `AddGeneralExpenseScreen` | Expense-entry styling; paid itemized workflow retained. |
| 24 Reports center | `ReportsScreen` | Searchable report cards grouped into trading, financial and operations sections; operator-facing descriptions. |
| 25 Profitability | `ProfitabilityReportScreen` | Report workspace, filters and existing financial breakdowns. |
| 26 Settings | `SettingsScreen` | Responsive settings grid, security/business/backup/device groups and clear actions. |
| 27 Party entry | `PartyFormScreen` | Wide contact form, live contact preview, compact stack. |
| 28 Bank entry | Banking account form | Wide account form, live entered-field preview and scroll support. |
| 29 Backup/recovery | `BackupRestoreScreen` | Responsive recovery controls, validation/impact/confirmation dialogs and simplified labels. |
| 30 Synchronization | `DataSynchronizationScreen` | Responsive status and queue controls using actual sync state. |
| 31 Business preferences | `EditBusinessProfileScreen` | Wide business form and live preview; saved profile remains authoritative. |
| 32 Purchase report | `PurchaseReportScreen` | Desktop data grid and compact cards, metrics, purchase-date filters and export actions. |
| 33 Sales report | `SalesReportScreen` | Desktop data grid and compact cards, finalized sales and actual collection states. |
| 34 Pending report | `PendingSalesReportScreen` | Inventory metrics, desktop data grid, compact details and Complete Sale action. |
| 35 Party report | `PartyLedgerReportScreen` | Unified signed balances, statement table and report navigation. |
| 36 Bank/cash report | `BankCashReportScreen` | Owned-funds summary, account directory and statement drilldown. |
| 37 Expense report | `ExpenseReportScreen` | Expense categories, itemized table and excluded owner drawings. |
| 38 Dispatch/delivery report | `DispatchReportScreen` | Desktop grid and compact cards; purchased, weighed and delivered quantities remain distinct. |

Additional render coverage includes owner drawings, direct expenses, freight payment, go-live/opening balances, opening adjustments, financial reversals, trucks/drivers, delivery confirmation, receipt preview, and all four additional deal-detail tabs: **57 surfaces × 4 sizes = 228 checks**. Each scrollable vertical region is exercised below the initial viewport.

## Intentional requirements-led differences

- Mockup numbers, bank details, delivery values and chart series are not copied into application data. Missing values remain unknown. Dashboard monthly charts aggregate saved purchases and finalized sales; the profit series is explicitly trading profit, rather than implying monthly net profit from incomplete data.
- Purchase Only / Sale Only / Combined remain receipt variants. The purchase entry form does not invent transaction modes.
- Pending coal has no invented customer, sale amount or profit. The dashboard shows actual virtual inventory rather than equating purchased, sold and delivered quantities.
- Payments retain one owned account and the confirmed signed party-balance effects. Unreferenced payments do not mark a deal paid. Preview panels only read data.
- Expense entry retains the approved paid workflow. Owner drawings remain separate from operating expenses. No mockup toggle introduces an unapproved posting rule.
- Backup, PIN and synchronization actions use implemented services. Decorative mockup controls do not substitute for actual security or recovery behavior.

## Verification and reproduction

The current alignment and workflow-page migration passed **1,011 tests**, including **228 render/scroll checks**. Static analysis is clean. See [workflow page migration](UI_Workflow_Screen_Migration.md) for navigation and keyboard coverage.

```sh
flutter analyze lib test
flutter test --timeout 45s
flutter test test/widget/desktop_mobile_ui_test_suite.dart --timeout 45s
STITCH_CAPTURE_DIR=/tmp/coal-ui-review flutter test test/widget/stitch_screen_review_test.dart --timeout 30s
```

The capture command writes numbered PNGs grouped by width. It uses isolated in-memory data and offline connectivity; review fixtures are not production records. `payment_impact_preview_test.dart` additionally verifies signed party balances, owned-funds changes, live edits and invalid input. Existing service tests cover postings, reversals, retries and offline invariants.

No new owner approval is required for these presentation changes. Native Windows/Android device acceptance and final owner visual sign-off remain release checks under CT-093; widget rendering does not replace them.
