import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/shell/models/mobile_tab.dart';
import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';
import 'package:afridicoaldealererp/app/shell/widgets/desktop_sidebar.dart';
import 'package:afridicoaldealererp/app/shell/widgets/mobile_bottom_navigation.dart';
import 'package:afridicoaldealererp/app/shell/widgets/mobile_more_screen.dart';
import 'package:afridicoaldealererp/app/shell/widgets/mobile_tab_sub_bar.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_unlock_screen.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/dashboard/ui/mobile_dashboard_view.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/expenses/providers/expense_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/bank_cash_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/dispatch_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/purchase_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/sales_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/reports_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/settings/ui/settings_screen.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final testProfile = DealerProfile(
    id: 'prof-1',
    businessName: 'Afridicoal Traders Quetta',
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
    Size size = const Size(390, 844),
    AppNavDestination initialNav = AppNavDestination.dashboard,
    BusinessProfitAndLossProjection? pnl,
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
          (ref, filter) =>
              pnl == null ? const Stream.empty() : Stream.value(pnl),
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
      child: MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(size: size),
          child: const AppShell(),
        ),
      ),
    );
  }

  group('Mobile Navigation & Dashboard Redesign', () {
    for (final size in [const Size(390, 844), const Size(1440, 900)]) {
      testWidgets(
        'shows identical full-cost trading and net profit at ${size.width}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          final pnl = BusinessProfitAndLossProjection(
            totalRevenue: PkrAmount.fromRupees(1000000),
            coalPurchaseCogs: PkrAmount.fromRupees(620000),
            directExpensesCogs: PkrAmount.fromRupees(50000),
            totalCogs: PkrAmount.fromRupees(670000),
            grossProfit: PkrAmount.fromRupees(330000),
            grossMarginPercent: 33,
            generalOperatingExpenses: PkrAmount.fromRupees(20000),
            recognizedShortageLoss: PkrAmount.fromRupees(100000),
            shortageCogsAdjustment: PkrAmount.fromRupees(80000),
            netOperatingProfit: PkrAmount.fromRupees(210000),
            netMarginPercent: 21,
            ownerDrawings: const PkrAmount.zero(),
            unsoldInventoryCostBasis: const PkrAmount.zero(),
            finalizedDealsCount: 2,
            pendingDealsCount: 0,
          );
          await tester.pumpWidget(createTestApp(size: size, pnl: pnl));
          await tester.pumpAndSettle();
          expect(find.text(pnl.tradingProfit.formatPkr()), findsWidgets);
          expect(find.text(pnl.netOperatingProfit.formatPkr()), findsWidgets);
          expect(find.text(pnl.grossProfit.formatPkr()), findsNothing);
        },
      );
    }

    testWidgets('renders 5-tab MobileBottomNavigation on mobile (<600px)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      // Confirm MobileBottomNavigation is present
      expect(find.byType(MobileBottomNavigation), findsOneWidget);

      // Only the active tab shows its text; every tab is still accessible.
      expect(find.text('Home'), findsOneWidget);
      for (final tab in MobileTab.values) {
        expect(find.byKey(ValueKey('mobile-nav-${tab.name}')), findsOneWidget);
        expect(find.byTooltip(tab.label), findsOneWidget);
      }

      // Confirm desktop sidebar is not rendered in mobile body
      expect(find.byType(DesktopSidebar), findsNothing);
      expect(find.byType(Drawer), findsNothing);
      expect(find.byTooltip('Open navigation'), findsNothing);

      // Confirm MobileDashboardView is rendered on mobile
      expect(find.byType(MobileDashboardView), findsOneWidget);
      expect(find.text('TRADING PROFIT'), findsOneWidget);
      expect(find.text('OPERATIONS OVERVIEW'), findsOneWidget);
      expect(find.text('QUICK ACTIONS'), findsOneWidget);
    });

    testWidgets(
      'switching tabs switches screens and displays sub-navigation pill bars',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // 1. Tap Deals tab -> switches to Coal Deals with sub-navigation
        await tester.tap(find.byKey(const ValueKey('mobile-nav-deals')));
        await tester.pumpAndSettle();

        expect(find.byType(MobileTabSubBar), findsOneWidget);
        expect(find.text('Coal Deals'), findsWidgets);
        expect(
          find.descendant(
            of: find.byType(MobileTabSubBar),
            matching: find.text('Pending Sales'),
          ),
          findsOneWidget,
        );

        // Tap sub-tab 'Pending Sales'
        await tester.tap(
          find.descendant(
            of: find.byType(MobileTabSubBar),
            matching: find.text('Pending Sales'),
          ),
        );
        await tester.pumpAndSettle();

        // 2. Tap Dispatch tab -> switches to Dispatches with sub-navigation
        await tester.tap(find.byKey(const ValueKey('mobile-nav-dispatch')));
        await tester.pumpAndSettle();

        expect(find.byType(MobileTabSubBar), findsOneWidget);
        expect(find.text('Dispatches'), findsWidgets);
        expect(
          find.descendant(
            of: find.byType(MobileTabSubBar),
            matching: find.text('Trucks & Drivers'),
          ),
          findsOneWidget,
        );

        // 3. Tap Finance tab -> switches to Parties & Ledgers with sub-navigation
        await tester.tap(find.byKey(const ValueKey('mobile-nav-finance')));
        await tester.pumpAndSettle();

        expect(find.byType(MobileTabSubBar), findsOneWidget);
        expect(find.text('Parties & Ledgers'), findsWidgets);
        expect(
          find.descendant(
            of: find.byType(MobileTabSubBar),
            matching: find.text('Bank & Cash'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(MobileTabSubBar),
            matching: find.text('Expenses'),
          ),
          findsOneWidget,
        );

        // 4. Tap More tab -> opens MobileMoreScreen
        await tester.tap(find.byKey(const ValueKey('mobile-nav-more')));
        await tester.pumpAndSettle();

        expect(find.byType(MobileMoreScreen), findsOneWidget);
        expect(find.text('REPORTS & ANALYTICS'), findsOneWidget);
        expect(find.text('MANAGEMENT & SYSTEM'), findsOneWidget);
        expect(find.text('TERMINAL SECURITY'), findsOneWidget);
        expect(find.text('Lock Terminal'), findsOneWidget);
      },
    );

    testWidgets('tapping Lock Terminal in More opens PinUnlockScreen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      // Open More hub
      await tester.tap(find.byKey(const ValueKey('mobile-nav-more')));
      await tester.pumpAndSettle();

      // Scroll to Lock Terminal and tap
      final lockFinder = find.text('Lock Terminal');
      await tester.scrollUntilVisible(lockFinder, 150);
      await tester.tap(lockFinder);
      await tester.pumpAndSettle();

      // PinUnlockScreen is pushed
      expect(find.byType(PinUnlockScreen), findsOneWidget);
    });

    testWidgets('tapping Reports Center in More opens ReportsScreen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      // Open More hub
      await tester.tap(find.byKey(const ValueKey('mobile-nav-more')));
      await tester.pumpAndSettle();

      // Tap Reports Center
      final reports = find.text('Reports Center');
      await tester.ensureVisible(reports);
      await tester.pumpAndSettle();
      await tester.tap(reports);
      await tester.pumpAndSettle();

      // ReportsScreen is opened
      expect(find.byType(ReportsScreen), findsOneWidget);

      // Back navigation returns to More hub
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(MobileMoreScreen), findsOneWidget);
    });

    testWidgets('tapping Dealership Settings in More opens SettingsScreen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      // Open More hub
      await tester.tap(find.byKey(const ValueKey('mobile-nav-more')));
      await tester.pumpAndSettle();

      // Tap Dealership Settings
      final settings = find.text('Dealership Settings');
      await tester.ensureVisible(settings);
      await tester.pumpAndSettle();
      await tester.tap(settings);
      await tester.pumpAndSettle();

      // SettingsScreen is opened
      expect(find.byType(SettingsScreen), findsOneWidget);

      // Back navigation returns to More hub
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(MobileMoreScreen), findsOneWidget);
    });

    testWidgets(
      'preserves DesktopSidebar and hides MobileBottomNavigation at >=980px',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createTestApp(size: const Size(1440, 900)));
        await tester.pumpAndSettle();

        // Desktop layout
        expect(find.byType(DesktopSidebar), findsOneWidget);
        expect(find.byType(MobileBottomNavigation), findsNothing);
        expect(find.byType(MobileDashboardView), findsNothing);
      },
    );

    testWidgets('mobile date filter preset picker works cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      // The profit card also displays the selected period.
      final filter = find.byKey(const ValueKey('dashboard-period-filter'));
      expect(filter, findsOneWidget);
      expect(
        find.descendant(of: filter, matching: find.text('All time')),
        findsOneWidget,
      );
      await tester.tap(filter);
      await tester.pumpAndSettle();

      // Bottom sheet presents preset options
      expect(find.text('Select Reporting Period'), findsOneWidget);
      expect(find.text('This Month'), findsOneWidget);
      expect(find.text('Last 30 Days'), findsOneWidget);
      expect(find.text('Last 90 Days'), findsOneWidget);

      // Select 'This Month'
      await tester.tap(find.text('This Month'));
      await tester.pumpAndSettle();

      // The sheet closes and the filter reflects the selected period.
      expect(find.text('Select Reporting Period'), findsNothing);
      expect(
        find.descendant(of: filter, matching: find.text('This Month')),
        findsOneWidget,
      );
    });

    testWidgets(
      'system back returns to Home from another tab or closes More hub',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // 1. Open More
        await tester.tap(find.byKey(const ValueKey('mobile-nav-more')));
        await tester.pumpAndSettle();
        expect(find.byType(MobileMoreScreen), findsOneWidget);

        // Trigger back navigation
        final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
        await widgetsAppState.didPopRoute();
        await tester.pumpAndSettle();

        // More screen closes, returning to Home (Dashboard)
        expect(find.byType(MobileMoreScreen), findsNothing);
        expect(find.byType(MobileDashboardView), findsOneWidget);

        // 2. Switch to Deals
        await tester.tap(find.byKey(const ValueKey('mobile-nav-deals')));
        await tester.pumpAndSettle();
        expect(find.byType(MobileTabSubBar), findsOneWidget);

        // Trigger back navigation
        await widgetsAppState.didPopRoute();
        await tester.pumpAndSettle();

        // Returns to Home (Dashboard)
        expect(find.byType(MobileDashboardView), findsOneWidget);
      },
    );
  });
}
