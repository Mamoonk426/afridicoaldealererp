# Coal Trading ERP UI Redesign Plan

Status: **Step 3 responsive shell implemented — awaiting owner review before screen redesigns**
Prepared: 10 November 2026  
Scope: Flutter presentation layer for Windows and Android

## 1. Guardrails

- Preserve every current feature, provider API, service call, validation path, route result, database interaction, sync behavior, and authentication behavior.
- Keep the existing `ErpColors` palette exactly. New semantic tokens may only be derived from those colors.
- Keep Riverpod state ownership unchanged. UI-only derived providers may be added only when presentation state cannot stay local.
- Preserve the existing feature-first `services -> providers -> ui` dependency direction. UI must not access Drift or Supabase directly.
- Preserve confirmed business distinctions in the UI: draft vs posted, deal state vs payment state, supplier payment vs customer collection, recorded vs unknown values, local commit vs cloud acknowledgement, and immutable reversal history.
- Unknown values remain an em dash; the redesign must not turn missing data into zero or a success state.
- Receipt selection, reporting, previewing, and printing remain pure reads.
- This plan follows CT-003, CT-011, CT-034, CT-039, CT-043, CT-058, CT-067, CT-082, CT-092 and the v5 confirmed requirements. No proposed financial or security policy is introduced.

## 2. Current implementation audit

### Architecture and navigation

- The app currently uses `Navigator`/`MaterialPageRoute`, named `RouteSettings` on many workflows, and a Riverpod `navigationProvider` for workspace destinations. It does not currently use `go_router`; this redesign will not replace the navigation mechanism because that could change behavior.
- `AppShell` owns the responsive workspace. Current breakpoints are `<980` compact and `<600` mobile (with a shortest-side check). The requested redesign will consolidate the visual breakpoint at 900px while preserving the existing mobile safety check and route behavior.
- The source currently exposes ten `AppNavDestination` enum values because `Trucks & Drivers` is a confirmed transport shortcut alongside the nine root surfaces. The redesign must preserve it while presenting the documented nine root destinations plus shortcut accurately.
- Detail and workflow pages already use `ErpWorkspaceRoute`/`ErpWorkflowScreen` to hide the desktop sidebar. This behavior will remain.
- Mobile already groups Deals, Dispatch, and Finance under sub-tabs and exposes a More hub. The redesign will standardize those components rather than rewrite navigation.
- Sync state already comes from real providers and is surfaced through `SyncIndicator`; the redesigned top bar must continue to display actual queued/syncing/error/offline state.

### Theme and styling

- Current theme source: `lib/app/theme/app_theme.dart`.
- Existing palette: canvas/surface blues, charcoal/navy, slate/muted, amber primary, green success, red error, and blue info. These exact colors remain authoritative.
- Existing tokens already cover a 4/8/12/16/24 spacing scale and 10/16px radii, but component dimensions, typography, and semantic surfaces are still repeated in feature code.
- Audit count: approximately 3,920 feature/shell occurrences of local `fontSize`, `Colors`, `Color`, `EdgeInsets`, or `BorderRadius` styling. Step 2 will replace these incrementally with theme extensions and shared widgets.
- Several large UI files mix screen composition with private visual helpers. Refactoring will split widgets without moving business state or provider commands.

### State and responsive coverage

- Most data-driven screens already use Riverpod async state and have at least one loading/error/empty branch. The redesign will normalize them through shared state widgets without changing provider behavior.
- Desktop tables and mobile cards already coexist in Deals, Parties, Dispatches, and reports, but implementations vary. Step 2 will provide one shared responsive data contract.
- Existing mobile pickers use `ErpSelectFormField` and a bottom sheet. This behavior will become the standard dropdown implementation.
- Existing tap targets and form footers are inconsistent. All mobile actions will be at least 48dp and transactional forms will use a shared sticky action bar.

### High-risk presentation hotspots

| File | Current size | Audit finding | Refactor boundary |
|---|---:|---|---|
| `features/deals/ui/deal_detail_screen.dart` | 2,274 lines | Five tab bodies, local cards/badges, many action gates | Split tab widgets only; preserve all provider reads and action conditions |
| `features/backup_restore/ui/backup_restore_screen.dart` | 1,806 lines | Local/Drive/Postgres backup states and embedded connection screen | Split presentation panels; do not alter restore sequencing or validation |
| `features/reports/ui/bank_cash_report_screen.dart` | 1,656 lines | Consolidated and detailed report modes in one file | Split report views/rows; preserve filters and export inputs |
| `features/dashboard/ui/mobile_dashboard_view.dart` | 1,628 lines | Entire mobile dashboard and chart painter | Recompose with shared cards/sections; retain provider data |
| `features/opening_balances/ui/go_live_wizard_screen.dart` | 1,562 lines | Five-step transactional wizard | Split step widgets; preserve draft controllers and submit command |
| `features/reports/ui/party_ledger_report_screen.dart` | 1,548 lines | Directory and detailed ledger modes | Split modes; preserve selection, paging, exports |
| `features/purchases/ui/purchase_draft_screen.dart` | 1,377 lines | Purchase, sale, expense staging, review, and posting | Split sections/action bar only; preserve controllers and atomic commands |
| `features/dispatches/ui/dispatches_screen.dart` | 1,232 lines | Two operational datasets and local item renderers | Shared responsive data view; no operational state changes |
| `features/sync/ui/data_synchronization_screen.dart` | 1,125 lines | Summary, controls, operations, conflicts, details | Split status panels; keep real outbox states and retry behavior |
| `features/receipts/ui/receipt_view_screen.dart` | 1,121 lines | Selector state, document preview, print/export layout | Split preview sections; retain pure-read behavior |

## 3. Shell and application UI inventory

| Screen/widget | Current file | Planned layout change |
|---|---|---|
| `SplashScreen` | `lib/app/splash_screen.dart` | Tokenize spacing/typography and preserve existing branding animation and auth handoff. |
| `AppShell` | `lib/app/shell/app_shell.dart` | Standardize the 900px desktop boundary, keep root selection behavior, and compose the redesigned sidebar/top bar/mobile nav. |
| `ErpWorkspaceRoute` | `lib/app/shell/erp_workspace_route.dart` | Keep surface-only sidebar behavior; standardize workflow chrome and content width. |
| `ErpWorkflowScreen` | `lib/app/shell/erp_workflow_screen.dart` | Use shared workflow header and responsive page container; preserve route names and returned results. |
| `AppHeader` | `lib/app/shell/widgets/app_header.dart` | Persistent real sync badge, page title, lock action, compact back/menu affordance, and consistent 48dp targets. |
| `DesktopSidebar` | `lib/app/shell/widgets/desktop_sidebar.dart` | Cleaner collapsed/expanded states, consistent hierarchy, nine roots plus transport shortcut, and unchanged destination selection. |
| `MobileBottomNavigation` | `lib/app/shell/widgets/mobile_bottom_navigation.dart` | Floating but stable five-group navigation with safe-area handling and unchanged tab mapping. |
| `MobileTabSubBar`, `MobileSubTabItem` | `lib/app/shell/widgets/mobile_tab_sub_bar.dart` | Replace local pill styling with shared segmented tabs and horizontal overflow handling. |
| `MobileMoreScreen` | `lib/app/shell/widgets/mobile_more_screen.dart` | Group reports/settings/data actions with section labels while keeping every current destination and lock action. |
| `NavigationNotifier`, `AppNavDestination`, `MobileTab` | `lib/app/shell/navigation_provider.dart`, `lib/app/shell/models/mobile_tab.dart` | No API or behavior change; UI consumes the same state. |

## 4. Feature screen inventory and redesign map

### Authentication

| Screen/widget | Current file | Planned layout change |
|---|---|---|
| `AuthGate` | `lib/features/authentication/ui/auth_gate.dart` | Standard loading shell only; preserve auth/PIN routing decisions. |
| `AuthBrandPanel` | `lib/features/authentication/ui/auth_brand_panel.dart` | Tokenize brand panel and keep desktop-only supporting content responsive. |
| `AuthWindowBar` | `lib/features/authentication/ui/auth_window_bar.dart` | Align with Windows chrome and tokenized sizing; no window behavior changes. |
| `LoginScreen` | `lib/features/authentication/ui/login_screen.dart` | Calm two-column desktop and compact mobile card; preserve remember device, forgot password, and PIN navigation. |
| `PinSetupScreen` | `lib/features/authentication/ui/pin_setup_screen.dart` | Standard six-cell input, inline validation, and responsive action placement. |
| `PinUnlockScreen` | `lib/features/authentication/ui/pin_unlock_screen.dart` | Improve keypad hierarchy, attempt feedback, and mobile reachability without changing attempt logic. |
| `PinRecoveryScreen` | `lib/features/authentication/ui/pin_unlock_screen.dart` | Extract to its own file in implementation; preserve credential recovery and lockout behavior. |
| `ForgotPasswordScreen` | `lib/features/authentication/ui/forgot_password_screen.dart` | Standard auth card, error state, and action hierarchy. |
| `CheckEmailScreen` | `lib/features/authentication/ui/check_email_screen.dart` | Consistent confirmation state; never imply an email was sent unless provider state confirms it. |
| `CreateNewPasswordScreen` | `lib/features/authentication/ui/create_new_password_screen.dart` | Standard password fields, requirements, inline errors, and action bar. |

### Dashboard

| Screen/widget | Current file | Planned layout change |
|---|---|---|
| `DashboardScreen` | `lib/features/dashboard/ui/dashboard_screen.dart` | Shared page header, KPI grid, quick actions, chart cards, and state panels using current projections. |
| `MobileDashboardView` | `lib/features/dashboard/ui/mobile_dashboard_view.dart` | Break into small sections/cards; retain all existing mobile data, date filters, actions, and recent activity. |
| `DashboardTradingCharts` | `lib/features/dashboard/ui/dashboard_trading_charts.dart` | Place existing custom chart data in tokenized chart cards; no data/calculation changes. |

### Deals, purchases, sales, and receipts

| Screen/widget | Current file | Planned layout change |
|---|---|---|
| `DealsScreen` | `lib/features/deals/ui/deals_screen.dart` | Desktop sticky-header table, mobile expandable cards, shared filters/KPIs/states, and unchanged deal opening behavior. |
| `PendingSalesScreen` | `lib/features/deals/ui/pending_sales_screen.dart` | Standard queue KPIs, filters, table/cards, and empty state without inferred customer/sale data. |
| `DealDetailScreen` | `lib/features/deals/ui/deal_detail_screen.dart` | Preserve five tabs; redesign summary header and extract Financial, Purchase/Sale, Payments, Operations, and Audit tab widgets. Reversal/read-only action gates remain identical. |
| `DealLedgerDetailsDialog` | `lib/features/deals/ui/deal_ledger_details_dialog.dart` | Use shared review/detail components and responsive full-height mobile presentation; keep data read-only. |
| `PurchaseDraftScreen` | `lib/features/purchases/ui/purchase_draft_screen.dart` | Sectioned responsive form, shared selectors/fields, staged expenses and optional sale sections, plus sticky Cancel/Save/Confirm actions. Preserve all validation and atomic commands. |
| `FinalizeSaleScreen` | `lib/features/sales/ui/finalize_sale_screen.dart` | Two-column desktop/review layout and stacked mobile layout; preserve delivered/billable weight, shortage review, and receipt handling. |
| `ReceiptSelectorDialog` | `lib/features/receipts/ui/receipt_selector_dialog.dart` | Consistent three-option selector with internal Combined warning; no posting side effects. |
| `ReceiptViewScreen` | `lib/features/receipts/ui/receipt_view_screen.dart` | Responsive document canvas and toolbar; preserve print/PDF logic and recorded-only fields. |

### Dispatch, delivery, weighbridge, trucks, and drivers

| Screen/widget | Current file | Planned layout change |
|---|---|---|
| `DispatchesScreen` | `lib/features/dispatches/ui/dispatches_screen.dart` | Shared KPIs, segmented Weighments/Deliveries view, desktop tables, expandable mobile cards, and normalized states. |
| `TrucksDriversScreen` | `lib/features/trucks_drivers/ui/trucks_drivers_screen.dart` | Shared segmented tabs, consistent directory rows/cards, and extracted truck/driver entry workflow while preserving archive/delete rules. |
| `RecordWeighmentScreen` | `lib/features/weighbridge/ui/record_weighment_screen.dart` | Responsive form/review panel with shared weight fields and sticky actions; preserve measurement calculation and source fields. |
| `ConfirmDeliveryScreen` | `lib/features/deliveries/ui/confirm_delivery_screen.dart` | Shared form sections and review card; preserve duplicate/matching-weight validations. |
| `ShortageReviewScreen` | `lib/features/deliveries/ui/shortage_review_screen.dart` | Clear expected/actual/difference hierarchy and danger confirmation while preserving approved valuation and posting command. |
| `PayFreightScreen` | `lib/features/expenses/ui/pay_freight_screen.dart` | Present as logistics cost workflow with shared account/amount/weight fields; preserve both calculation modes and payment behavior. |

### Parties and unified ledgers

| Screen/widget | Current file | Planned layout change |
|---|---|---|
| `PartiesScreen` | `lib/features/parties/ui/parties_screen.dart` | Shared KPIs/filter bar, desktop table, expandable mobile cards, role chips, and normalized states. |
| `PartyFormScreen` | `lib/features/parties/ui/party_form_screen.dart` | Consistent required markers, duplicate warning, responsive preview, and sticky actions; preserve current validation/provider API. |
| `PartyLedgerScreen` | `lib/features/parties/ui/party_ledger_screen.dart` | Prominent signed balance with text label plus sign/color, responsive ledger table/cards, and unchanged payment/deal links. |

### Bank, cash, payments, expenses, and opening balances

| Screen/widget | Current file | Planned layout change |
|---|---|---|
| `BankingScreen` | `lib/features/banking/ui/banking_screen.dart` | Shared account KPIs/actions, desktop account table, mobile account cards, and normalized states. |
| `_BankEntryScreen` | `lib/features/banking/ui/banking_screen.dart` | Extract to a dedicated file; shared required fields and preview while preserving account creation command. |
| `AccountStatementScreen` | `lib/features/bank_cash/ui/account_statement_screen.dart` | Signed money columns, sticky desktop header, mobile movement cards, date presets, and normalized states. |
| `ReceivePaymentScreen` | `lib/features/payments/ui/receive_payment_screen.dart` | Shared transaction form and impact preview; retain optional deal reference semantics and command. |
| `MakePaymentScreen` | `lib/features/payments/ui/make_payment_screen.dart` | Shared transaction form and impact preview; retain one-account and insufficient-funds rules. |
| `TransferFundsScreen` | `lib/features/payments/ui/transfer_funds_screen.dart` | Clear source/destination flow, responsive impact preview, and sticky actions; preserve atomic command. |
| `OwnerDrawingScreen` | `lib/features/payments/ui/owner_drawing_screen.dart` | Distinct equity language and warning treatment; preserve separate owner-drawing command. |
| `PaymentImpactPreview`, `TransferImpactPreview` | `lib/features/payments/ui/payment_impact_preview.dart` | Consolidate into shared preview cards with signed labels; no calculation changes. |
| `ExpensesScreen` | `lib/features/expenses/ui/expenses_screen.dart` | Shared KPIs/filter/list states and clear direct/general scope; retain all existing actions. |
| `AddDirectExpenseScreen` | `lib/features/expenses/ui/add_direct_expense_screen.dart` | Itemized line editor, shared owned-account picker, review panel, and sticky actions; preserve staged and posted modes. |
| `AddGeneralExpenseScreen` | `lib/features/expenses/ui/add_general_expense_screen.dart` | Same transaction form language as direct expense; preserve itemization and paid-only behavior. |
| `GoLiveWizardScreen` | `lib/features/opening_balances/ui/go_live_wizard_screen.dart` | Extract five responsive step widgets and shared review rows; preserve cutoff, balance, inventory, and submission logic. |
| `OpeningBalanceAdjustmentScreen` | `lib/features/opening_balances/ui/opening_balance_adjustment_screen.dart` | Shared adjustment form/preview with explicit audit language; preserve immutable original workflow. |

### Reports

| Screen/widget | Current file | Planned layout change |
|---|---|---|
| `ReportsScreen` | `lib/features/reports/ui/reports_screen.dart` | Searchable, grouped report cards using shared section/card components; preserve all destinations. |
| `PurchaseReportScreen` | `lib/features/reports/ui/purchase_report_screen.dart` | Shared report shell, purchase-date filters, KPIs, sticky table/mobile cards, and unchanged exports. |
| `SalesReportScreen` | `lib/features/reports/ui/sales_report_screen.dart` | Shared report shell, sale-date filters, KPIs, responsive data views, and unchanged exports. |
| `PendingSalesReportScreen` | `lib/features/reports/ui/pending_sale_report_screen.dart` | Shared report shell without fabricated sale values; preserve completion links and exports. |
| `ProfitabilityReportScreen` | `lib/features/reports/ui/profitability_report_screen.dart` | Clear income statement and deal schedule modes, signed money components, and unchanged projections. |
| `PartyLedgerReportScreen` | `lib/features/reports/ui/party_ledger_report_screen.dart` | Split directory/statement views, shared filters and responsive ledgers, and unchanged exports. |
| `BankCashReportScreen` | `lib/features/reports/ui/bank_cash_report_screen.dart` | Split consolidated/statement views, signed movement columns, shared filters, and unchanged exports. |
| `ExpenseReportScreen` | `lib/features/reports/ui/expense_report_screen.dart` | Shared report shell, category breakdown cards, responsive items, and unchanged exports. |
| `DispatchReportScreen` | `lib/features/reports/ui/dispatch_report_screen.dart` | Shared report shell, operational timestamps/weights, responsive records, and unchanged exports. |

### Settings, synchronization, backup, and recovery

| Screen/widget | Current file | Planned layout change |
|---|---|---|
| `SettingsScreen` | `lib/features/settings/ui/settings_screen.dart` | Group security, business, backup, sync, installation, corrections, and opening-balance sections with consistent cards; preserve navigation/actions. |
| `EditBusinessProfileScreen` | `lib/features/settings/ui/edit_business_profile_screen.dart` | Shared profile form and sticky actions; preserve service/provider behavior. |
| `FinancialReversalScreen` | `lib/features/settings/ui/financial_reversal_screen.dart` | Strong immutable-history and impact-review hierarchy; preserve reversal/reissue command and period rules. |
| `DataSynchronizationScreen` | `lib/features/sync/ui/data_synchronization_screen.dart` | Shared real-status summary, queue/conflict/error sections, responsive operation records, and unchanged retry/detail actions. |
| `FreshInstallRecoveryScreen` | `lib/features/sync/ui/fresh_install_recovery_screen.dart` | Standard blocking/loading/error state while preserving recovery decisions. |
| `SyncIndicator` | `lib/features/sync/ui/widgets/sync_indicator.dart` | Restyle as the persistent top-bar sync badge; continue using real sync providers only. |
| `BackupRestoreScreen` | `lib/features/backup_restore/ui/backup_restore_screen.dart` | Split local/Google Drive/Postgres panels and history sections; preserve validation, safety snapshot, and restore sequence. |
| `_GoogleDriveConnectionScreen` | `lib/features/backup_restore/ui/backup_restore_screen.dart` | Extract presentation to its own file; preserve OAuth and adapter behavior. |
| `RestoreImpactDialog` | `lib/features/backup_restore/ui/widgets/restore_impact_dialog.dart` | Shared high-risk review dialog with mobile full-height behavior; preserve explicit approval requirements. |

## 5. Shared widget inventory and consolidation plan

### Approved canonical-widget decisions

The design-system implementation uses one rendering implementation per visual primitive. Compatibility names do not create a second style family.

| Public primitive | Canonical implementation decision | Compatibility decision |
|---|---|---|
| `AppCard` | New canonical bordered surface built on theme tokens. | Existing Material `Card` remains framework-level; shared ERP surfaces migrate to `AppCard`. |
| `KpiCard` | New canonical KPI implementation. | `ErpMetricCard` is deprecated and delegates to `KpiCard`; `ErpMetricGrid` remains the layout adapter during migration. |
| `SectionHeader` | New canonical section heading. | `ErpPageHeader` remains the distinct page-level heading; `MobileSectionHeader` remains a compact layout adapter until its screen group migrates. |
| `MoneyText`, `WeightText` | New canonical typed value renderers using `PkrAmount` and `WeightMt`. | No prior typed shared renderer existed. Raw feature formatting is removed only when each screen migrates. |
| `StatusChip` | New canonical visual chip with semantic tones and custom compatibility constructor. | `CardStatusBadge` is deprecated and delegates to `StatusChip`. `ErpAnimatedStatusBadge` remains an animation wrapper, not a competing chip. |
| `RoleBadge`, `SyncBadge` | Typed wrappers over canonical `StatusChip`. | Current feature-specific `SyncIndicator` keeps provider ownership and will render `SyncBadge` when the shell group migrates. |
| `PrimaryButton`, `SecondaryButton`, `DangerButton` | New canonical action wrappers with 48dp targets. | Existing raw Material buttons remain compatible until the owning screen migrates. |
| `AppTextField` | New canonical outlined text input. | Existing raw `TextFormField` use remains until screen migration. |
| `AppDropdownField` | Public alias to the evolved canonical `ErpSelectFormField`; no second selector implementation. | `ErpSelectFormField` keeps its API and adaptive mobile bottom sheet. |
| `AppTable` | Public alias to the evolved canonical `ErpDataGrid`; no second table implementation. | `ErpDataGrid` keeps existing callbacks and desktop/mobile behavior. |
| `AppListCard` | Public alias to the evolved canonical `ExpandableDataCard`. | `ExpandableDataCard` keeps expansion and action callbacks. |
| `SegmentedTabs` | New canonical segmented selector. | Mobile shell sub-tabs migrate to it in Step 3; no navigation behavior changes. |
| `AppLoadingState`, `AppEmptyState`, `AppErrorState` | New canonical async-state family. | `ErpEmptyState` is deprecated and delegates to `AppEmptyState`. |
| `TransactionActionBar` | New canonical Cancel / Save Draft / Confirm composition. | `MobileActionFooter` remains a generic footer utility, not a competing transaction action API. |

Large-file work will be committed in two phases per approved amendment: a no-visual-change extraction commit with green tests, followed by a separate restyle commit. Golden tests are limited to selected stable core widgets on one platform; screen coverage uses widget assertions, semantics, target-size, and overflow tests.

| Existing widget(s) | Current file | Step 2 action |
|---|---|---|
| `ErpResponsiveRow`, `ErpPageHeader`, `ErpInfoBanner` | `lib/core/widgets/erp_components.dart` | Keep APIs where practical; retheme and split into one-widget files behind a compatibility export. |
| `ErpMetric`, `ErpMetricCard`, `ErpMetricGrid` | `lib/core/widgets/erp_components.dart` | Evolve into the standard KPI card/grid with label, value, icon chip, subtitle, and semantic value style. |
| `ErpEmptyState` | `lib/core/widgets/erp_components.dart` | Expand to shared empty/loading/error state family with retry/action slots. |
| `ErpSectionGrid`, `ErpResponsiveTile` | `lib/core/widgets/erp_components.dart` | Standardize section cards and responsive tile geometry. |
| `ErpDataGrid` | `lib/core/widgets/erp_components.dart` | Add sticky header, hover/focus state, numeric alignment, and semantic column configuration without changing row callbacks. |
| `ErpFormColumns`, `ErpFormPreview` | `lib/core/widgets/erp_components.dart` | Standard two-column/stacked transactional form layout and review panel. |
| `ResponsivePageContainer`, `ResponsiveKpiGrid`, `ResponsiveActionGroup` | `lib/core/widgets/responsive_layout.dart` | Consolidate breakpoint, content width, spacing, wrapping, and action sizing. |
| `ResponsiveFormSection`, `ResponsiveInfoRow`, `ResponsiveFilterBar` | `lib/core/widgets/responsive_layout.dart` | Retheme as shared sections/filter surfaces with no feature literals. |
| `MobileSectionHeader`, `MobileActionFooter` | `lib/core/widgets/responsive_layout.dart` | Make 48dp-safe headers and sticky form action bar used across transactional screens. |
| `CardStatusBadge`, `CardDetailField`, `CardActionBar`, `CardSummaryItem` | `lib/core/widgets/responsive_data_view.dart` | Unify semantic chips, signed values, mobile details, and actions. |
| `ExpandableDataCard`, `ResponsiveDataView` | `lib/core/widgets/responsive_data_view.dart` | Become the canonical desktop-table/mobile-card adapter while preserving expansion and action callbacks. |
| `ErpSelectItem`, `ErpSelectFormField` | `lib/core/widgets/erp_selectors.dart` | Standard outlined field; desktop menu and searchable mobile bottom sheet with the same values and callbacks. |
| `ErpReviewDialog`, `ErpReviewSection`, `ErpReviewRow`, `ErpReviewBullet`, `ErpReviewNotice` | `lib/core/widgets/erp_review_dialog.dart` | Apply shared spacing/type/buttons and full-height compact layout; preserve confirmation semantics. |
| `ErpEntrance`, `ErpHoverCard`, `ErpPressable`, `ErpAnimatedValue`, `ErpAnimatedStatusBadge`, `ErpSuccessIndicator`, `ErpExpandableSection`, `ErpDispatchTruck` | `lib/core/widgets/erp_motion.dart` | Retain motion behavior, align durations/focus states with tokens, and respect reduced motion. |
| `ErpToastType` and toast implementation | `lib/core/widgets/erp_toast.dart` | Tokenize semantic colors/iconography and retain current public helpers. |
| Shell widgets | `lib/app/shell/widgets/*` | Consume the same theme tokens/shared badges/tabs/buttons as feature UI. |

### New shared primitives required

- `AppCard` and `SectionHeader` built from the existing surface/border/radius tokens.
- `KpiCard` compatibility layer over `ErpMetricCard` rather than a parallel visual system.
- `MoneyText` accepting `PkrAmount?`, explicit signed/receivable/payable/neutral semantics, tabular figures, alignment, and a text label or sign so color is never the only cue.
- `WeightText` accepting `WeightMt?`, consistently formatting MT and unknown values.
- One semantic `StatusChip` system for deal/payment/role/sync states; `RoleBadge` and `SyncBadge` are typed wrappers.
- `PrimaryButton`, `SecondaryButton`, and `DangerButton` wrappers that retain callback/disabled semantics.
- `AppTextField` and `AppDropdownField` wrappers over current Material inputs and `ErpSelectFormField`.
- `SegmentedTabs` as the shared implementation for mobile sub-navigation and feature tabs.
- `AppLoadingState`, `AppEmptyState`, and `AppErrorState` with accessible messages and optional retry.
- `TransactionActionBar` for Cancel / Save Draft / Confirm with mobile sticky behavior.
- `WidgetGalleryScreen`, reachable only through a debug/development entry so production navigation remains unchanged.

## 6. Theme consolidation plan

Step 2 will preserve `ErpColors` values and add named derived tokens rather than new literals:

- spacing: 4, 8, 12, 16, 24 plus responsive page gutters;
- radii: control, card, dialog, pill;
- sizes: 40/44 desktop controls, minimum 48 mobile controls, icon chips, sidebar widths, content max widths;
- typography: page title, section title, card label, body, supporting text, table header, numeric value;
- semantic surfaces/borders derived from existing amber/success/error/info colors;
- component themes for buttons, inputs, cards, chips, tables, tabs, dialogs, tooltips, menus, and focus rings;
- a theme extension so feature code reads tokens from context and contains no hard-coded color, font size, spacing, or radius.

The initial migration will keep `lib/app/theme/app_theme.dart` as a compatibility export if tokens are moved into `lib/core/theme/`, avoiding broad import breakage in one commit.

## 7. Implementation sequence after approval

1. **Design system:** theme extensions, shared primitives, compatibility wrappers, and widget gallery. Run analysis/tests and visual review before feature migration.
2. **Shell/navigation:** responsive sidebar/top bar/bottom navigation/segmented tabs with current destinations and route behavior.
3. **Auth.**
4. **Dashboard.**
5. **Deals:** list, pending queue, detail, purchase draft, sale finalization, receipts.
6. **Dispatch/transport:** dispatches, trucks/drivers, weighment, delivery, shortage, freight.
7. **Parties/ledgers.**
8. **Bank/cash, payments, expenses, opening balances.**
9. **Reports.**
10. **Settings, sync, backup/recovery, and mobile More.**
11. **Polish:** desktop shortcuts, focus traversal, reduced motion, 48dp targets, overflow audit, and dead style removal.

Each feature group stops for review and must pass `flutter analyze`, relevant widget tests, the full existing test suite, desktop-size widget checks at 1440x900 and 1366x768, and compact checks at 360x800. Windows runtime validation must be performed on Windows; Android runtime validation requires an available emulator/device.

## 8. Behavior-preservation checklist for every screen migration

- Record the existing providers watched/read and commands dispatched before editing.
- Preserve controller values, validation messages, disabled states, confirmation dialogs, returned route results, and refresh/invalidation calls.
- Add golden/widget assertions for loading, empty, error, normal, narrow, and wide states before replacing local layout.
- Verify money/weight formatting against the existing value objects; do not convert through `double`.
- Verify every financial action still produces one user intent and cannot double-submit.
- Verify unknown values remain unknown and sync labels reflect actual provider state.
- Verify back navigation returns to the same root surface and selected mobile group.
- Verify no feature/service/provider/database/sync/auth file changes are included in a UI migration unless an explicitly approved UI-only provider is necessary.

## 9. Step 1 completion criteria

- [x] Read the five numbered project documents and the v5 confirmed requirements.
- [x] Audit all current feature UI files, shell/navigation files, and public shared widgets.
- [x] Map every route-level screen/workflow to a planned presentation-only change.
- [x] Identify styling duplication, large-file hotspots, responsive behavior, and state coverage.
- [x] Define behavior-preservation and validation gates.
- [x] Owner review/approval of this plan before Step 2.

## 10. Step 2 completion record

- [x] Consolidated the unchanged `ErpColors` palette, spacing, radii, sizes, typography, semantic surfaces, and component themes under `lib/core/theme` using `ErpThemeTokens`.
- [x] Kept `lib/app/theme/app_theme.dart` as a compatibility export.
- [x] Added canonical shared primitives and documented every compatibility/deprecation decision above.
- [x] Added a debug-only Navigator route for the widget gallery; no `go_router` dependency or routing rewrite was introduced.
- [x] Covered the gallery at 1440x900, 1366x768, and 360x800 with widget assertions and no-overflow checks.
- [x] Added the per-file style-literal baseline guard and the zero-literal migrated-file allowlist.
- [x] Passed `flutter analyze` and the full test suite.
- [x] Owner review/approval before Step 3 shell/navigation work.

## 11. Step 3 completion record

- [x] Kept Navigator/`MaterialPageRoute`, destination routes, returned results, selection state, and terminal locking behavior unchanged.
- [x] Added the inclusive 900px desktop boundary while retaining the shortest-side mobile safety check.
- [x] Redesigned the expanded/collapsed desktop sidebar, shared top bar, compact top bar, floating five-tab navigation, grouped segmented sub-tabs, and More hub.
- [x] Kept the `Trucks & Drivers` shortcut alongside all existing destinations.
- [x] Mapped the top-bar badge to real sync providers with concise Synced / Pending N / Offline / Error states.
- [x] Added all shell Dart files to the migrated style-guard list at zero guarded literals.
- [x] Added shell assertions for 1440x900, 1366x768, the 900px boundary, 360x800, navigation selection, Back behavior, sync states, 48dp targets, and overflow.
- [x] Kept the behavior-preserving extraction and visual restyle in separate commits.
- [ ] Owner review/approval before Step 4 authentication screens.

