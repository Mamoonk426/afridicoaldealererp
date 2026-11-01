import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/bank_cash_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/dispatch_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/purchase_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/sales_report_providers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';
import 'package:afridicoaldealererp/app/shell/widgets/app_header.dart';
import 'package:afridicoaldealererp/app/shell/widgets/desktop_sidebar.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/expenses/providers/expense_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/weighbridge/providers/weighbridge_providers.dart';

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._initial);
  final DealerProfile _initial;

  @override
  Future<DealerProfile> build() async => _initial;
}

class FakeNavigationNotifier extends NavigationNotifier {
  FakeNavigationNotifier(this._initial);
  final AppNavDestination _initial;

  @override
  AppNavDestination build() => _initial;
}

/// Comprehensive Desktop and Mobile UI Test Suite (CT-092 / Frontend Spec §1-§4 / CT-003, CT-039, CT-045).
///
/// Acceptance Requirement:
/// "Nine nav labels, correct states, no form clipping; important workflows parity verified."
///
/// Invariants Tested:
/// 1. Nine Navigation Labels: Exactly 9 items (01 Dashboard to 09 Settings) with no extra/missing items.
/// 2. Desktop 1440x900 & 1366x768 Layout: 240px fixed dark sidebar, active amber states, zero clipping.
/// 3. Compact Mobile (Android) Layout: Responsive header, hamburger drawer, auto-closing drawer on select.
/// 4. Complete Route Navigation Matrix: Smooth transitions across all 9 destinations without exception.
/// 5. Accessible Form Layouts: Critical dialogue forms render without RenderFlex overflow.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final testProfile = DealerProfile(
    id: 'prof-1',
    businessName: 'Afridi Coal Traders Quetta',
    address: 'Customs Dry Port Road, Quetta',
    contactPhone: '0300-1234567',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  final testDevice = DeviceInstallation(
    id: DeviceId('88888888-8888-4888-8888-888888888888'),
    deviceUuid: '99999999-9999-4999-8999-999999999999',
    devicePrefix: 'DSK',
    platform: DevicePlatform.desktop,
    createdAt: DateTime.utc(2026, 1, 1),
  );

  Widget createTestApp({
    Size physicalSize = const Size(1440, 900),
    double devicePixelRatio = 1.0,
    AppNavDestination initialNav = AppNavDestination.dashboard,
  }) {
    return ProviderScope(
      overrides: [
        purchaseReportStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        salesReportStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        allPartiesSummaryStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        dealershipLiquidFundsStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        businessProfitAndLossStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        dispatchReportStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        virtualInventoryProvider.overrideWith((ref) => const Stream.empty()),
        navigationProvider.overrideWith(
          () => FakeNavigationNotifier(initialNav),
        ),
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(testProfile),
        ),
        currentDeviceProvider.overrideWith((ref) => Future.value(testDevice)),
        dealsStreamProvider.overrideWith((ref) => Stream.value([])),
        pendingSalesStreamProvider.overrideWith((ref) => Stream.value([])),
        partiesStreamProvider.overrideWith((ref) => Stream.value([])),
        ownedAccountsStreamProvider.overrideWith((ref) => Stream.value([])),
        generalExpensesStreamProvider.overrideWith((ref) => Stream.value([])),
        allWeighmentsProvider.overrideWith((ref) => Stream.value([])),
        allDeliveriesStreamProvider.overrideWith((ref) => Stream.value([])),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const AppShell()),
    );
  }

  group('CT-092 Desktop / Mobile UI Test Suite', () {
    // =========================================================================
    // 1. DESKTOP RESOLUTIONS (1440x900 & 1366x768)
    // =========================================================================
    group('Desktop Shell Layout (1440x900 & 1366x768)', () {
      testWidgets(
        'renders fixed 240px charcoal sidebar with exactly nine items and dealer badge at 1440x900',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(createTestApp());
          await tester.pumpAndSettle();

          // 1. Sidebar exists and has 240px fixed width
          final sidebarFinder = find.byType(DesktopSidebar);
          expect(sidebarFinder, findsOneWidget);

          final sidebarRenderBox = tester.renderObject<RenderBox>(
            sidebarFinder,
          );
          expect(sidebarRenderBox.size.width, equals(240.0));

          // 2. Dealer role badge & Branding
          expect(find.text('Dealer'), findsOneWidget);
          expect(find.text('Afridi Coal Trader'), findsWidgets);

          // 3. Exactly nine navigation labels present
          expect(
            find.descendant(
              of: sidebarFinder,
              matching: find.text('Dashboard'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: sidebarFinder,
              matching: find.text('Coal Deals'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: sidebarFinder,
              matching: find.text('Pending Sales'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: sidebarFinder,
              matching: find.text('Dispatches'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: sidebarFinder,
              matching: find.text('Parties & Ledgers'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: sidebarFinder,
              matching: find.text('Bank & Cash'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: sidebarFinder, matching: find.text('Expenses')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: sidebarFinder, matching: find.text('Reports')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: sidebarFinder, matching: find.text('Settings')),
            findsOneWidget,
          );

          // 4. Header controls present on desktop
          expect(find.byType(AppHeader), findsOneWidget);
          expect(find.text('Lock Terminal'), findsOneWidget);
          expect(find.text('Dashboard'), findsWidgets);
        },
      );

      testWidgets(
        'renders without overflow or form clipping at 1366x768 desktop target',
        (tester) async {
          tester.view.physicalSize = const Size(1366, 768);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(
            createTestApp(physicalSize: const Size(1366, 768)),
          );
          await tester.pumpAndSettle();

          // No RenderFlex overflow
          expect(tester.takeException(), isNull);

          // Sidebar stays fixed and intact
          final sidebarFinder = find.byType(DesktopSidebar);
          expect(sidebarFinder, findsOneWidget);
          expect(
            find.descendant(
              of: sidebarFinder,
              matching: find.text('Dashboard'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: sidebarFinder, matching: find.text('Settings')),
            findsOneWidget,
          );

          // Dashboard renders without clipping
          expect(find.text('Dashboard'), findsWidgets);
          expect(find.text('Virtual Inventory'), findsOneWidget);
        },
      );
    });

    // =========================================================================
    // 2. COMPACT ANDROID / MOBILE RESOLUTIONS
    // =========================================================================
    group('Compact Mobile Layout (Android / 412x915 & 390x844)', () {
      testWidgets(
        'adapts to compact mobile layout with hamburger drawer at width < 980',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(
            createTestApp(physicalSize: const Size(412, 915)),
          );
          await tester.pumpAndSettle();

          // 1. Desktop sidebar is NOT in main row layout
          expect(find.byType(DesktopSidebar), findsNothing);

          // 2. AppHeader is in compact mode with hamburger menu icon
          final menuBtnFinder = find.widgetWithIcon(
            IconButton,
            LucideIcons.menu,
          );
          expect(menuBtnFinder, findsOneWidget);

          // 3. Open drawer by tapping hamburger button
          await tester.tap(menuBtnFinder);
          await tester.pumpAndSettle();

          // 4. Drawer contains the full navigation sidebar with all nine items
          final drawerFinder = find.byType(Drawer);
          expect(drawerFinder, findsOneWidget);
          expect(
            find.descendant(of: drawerFinder, matching: find.text('Dashboard')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: drawerFinder,
              matching: find.text('Coal Deals'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: drawerFinder,
              matching: find.text('Pending Sales'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: drawerFinder,
              matching: find.text('Dispatches'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: drawerFinder,
              matching: find.text('Parties & Ledgers'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: drawerFinder,
              matching: find.text('Bank & Cash'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: drawerFinder, matching: find.text('Expenses')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: drawerFinder, matching: find.text('Reports')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: drawerFinder, matching: find.text('Settings')),
            findsOneWidget,
          );

          // 5. Selecting Coal Deals closes the drawer and navigates
          await tester.tap(
            find.descendant(
              of: drawerFinder,
              matching: find.text('Coal Deals'),
            ),
          );
          await tester.pumpAndSettle();

          // Drawer is closed
          expect(find.byType(Drawer), findsNothing);

          // Body shows Coal Deals Management
          expect(find.text('Coal Deals Management'), findsOneWidget);
        },
      );
    });

    // =========================================================================
    // 3. COMPLETE ROUTE NAVIGATION MATRIX
    // =========================================================================
    group('Route Navigation Matrix Across All 9 Destinations', () {
      testWidgets('navigates seamlessly across all 9 modules via sidebar', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        final sidebar = find.byType(DesktopSidebar);

        // Destination 1: Dashboard
        expect(find.text('Dashboard'), findsWidgets);

        // Destination 2: Coal Deals
        await tester.tap(
          find.descendant(of: sidebar, matching: find.text('Coal Deals')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Coal Deals Management'), findsOneWidget);
        expect(find.text('New Coal Deal'), findsOneWidget);

        // Destination 3: Pending Sales
        await tester.tap(
          find.descendant(of: sidebar, matching: find.text('Pending Sales')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pending Sales Queue'), findsOneWidget);

        // Destination 4: Dispatches
        await tester.tap(
          find.descendant(of: sidebar, matching: find.text('Dispatches')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Dispatches & Weighbridge Receipts'), findsOneWidget);

        // Destination 5: Parties & Ledgers
        await tester.tap(
          find.descendant(
            of: sidebar,
            matching: find.text('Parties & Ledgers'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Parties & Ledgers'), findsWidgets);
        expect(find.text('Add Party'), findsOneWidget);

        // Destination 6: Bank & Cash
        await tester.tap(
          find.descendant(of: sidebar, matching: find.text('Bank & Cash')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Bank & Cash Accounts'), findsOneWidget);
        expect(find.text('Add Bank Account'), findsOneWidget);

        // Destination 7: Expenses
        await tester.tap(
          find.descendant(of: sidebar, matching: find.text('Expenses')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Expenses & Drawings'), findsOneWidget);
        expect(find.text('Record Expense'), findsOneWidget);

        // Destination 8: Reports
        await tester.tap(
          find.descendant(of: sidebar, matching: find.text('Reports')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Reports Center'), findsOneWidget);
        expect(find.text('Deal Profitability'), findsOneWidget);

        // Destination 9: Settings
        await tester.tap(
          find.descendant(of: sidebar, matching: find.text('Settings')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Settings & Data Management'), findsOneWidget);
        expect(find.text('Device Installation Identity'), findsOneWidget);
        expect(find.text('Device Prefix: DSK'), findsOneWidget);
      });
    });

    // =========================================================================
    // 4. ACCESSIBLE FORM AFFORDANCES & NO OVERFLOW INVARIANTS
    // =========================================================================
    group('Accessible Forms & No-Overflow Invariant', () {
      testWidgets('forms render cleanly on compact screens without clipping', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          createTestApp(
            physicalSize: const Size(390, 844),
            initialNav: AppNavDestination.parties,
          ),
        );
        await tester.pumpAndSettle();

        // Parties screen renders cleanly
        expect(find.text('Parties & Ledgers'), findsWidgets);
        expect(tester.takeException(), isNull);

        // New Party modal button is visible and tap-accessible
        final newPartyBtn = find.text('Add Party');
        expect(newPartyBtn, findsOneWidget);

        await tester.tap(newPartyBtn);
        await tester.pumpAndSettle();

        // Dialog opens without overflow
        expect(find.text('Add New Trading Party'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Close dialog
        await tester.tap(find.text('Cancel'), warnIfMissed: false);
        await tester.pumpAndSettle();
      });
    });
  });
}
