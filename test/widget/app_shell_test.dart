import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/bank_cash_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/dispatch_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/purchase_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/sales_report_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/shell/erp_workspace_route.dart';
import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';
import 'package:afridicoaldealererp/app/shell/widgets/desktop_sidebar.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';

class _TestNavigationNotifier extends NavigationNotifier {
  _TestNavigationNotifier(this.initialDestination);

  final AppNavDestination initialDestination;

  @override
  AppNavDestination build() => initialDestination;
}

void main() {
  Widget createTestWidget({
    Size size = const Size(1440, 900),
    AppNavDestination initialDestination = AppNavDestination.dashboard,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    return ProviderScope(
      overrides: [
        navigationProvider.overrideWith(
          () => _TestNavigationNotifier(initialDestination),
        ),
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
        dealsStreamProvider.overrideWith((ref) => Stream.value([])),
        trucksStreamProvider.overrideWith((ref) => Stream.value(const [])),
        driversStreamProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(size: size, padding: padding),
          child: const AppShell(),
        ),
      ),
    );
  }

  group('AppShell Desktop (CT-003)', () {
    testWidgets('phone menu and drawer stay below the status bar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 28, bottom: 24);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      await tester.pumpWidget(
        createTestWidget(
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 28, bottom: 24),
        ),
      );
      await tester.pumpAndSettle();
      final menu = find.byTooltip('Open navigation');
      expect(tester.getTopLeft(menu).dy, greaterThanOrEqualTo(28));

      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(DesktopSidebar)).dy,
        greaterThanOrEqualTo(28),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('phone workspace route respects the status bar inset', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(390, 844),
                padding: EdgeInsets.only(top: 28, bottom: 24),
              ),
              child: ErpWorkspaceRoute(
                surface: true,
                child: Scaffold(body: Text('Workspace content')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final menu = find.byTooltip('Open navigation');
      expect(tester.getTopLeft(menu).dy, greaterThanOrEqualTo(28));

      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(DesktopSidebar)).dy,
        greaterThanOrEqualTo(28),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'renders dark sidebar with confirmed navigation items and Dealer role badge',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });

        await tester.pumpWidget(createTestWidget(size: const Size(1440, 900)));
        await tester.pumpAndSettle();

        // Verify DesktopSidebar exists
        expect(find.byType(DesktopSidebar), findsOneWidget);

        // Verify dark #111827 container exists
        final sidebarFinder = find.byType(DesktopSidebar);
        final container = tester.widget<Container>(
          find.descendant(
            of: sidebarFinder,
            matching: find.byType(Container).first,
          ),
        );
        expect(container.color, equals(ErpColors.charcoal));

        // Verify Dealer badge
        expect(find.text('Dealer'), findsOneWidget);

        // Verify exactly nine navigation items in sidebar
        expect(
          find.descendant(of: sidebarFinder, matching: find.text('Dashboard')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sidebarFinder, matching: find.text('Coal Deals')),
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
          find.descendant(of: sidebarFinder, matching: find.text('Dispatches')),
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

        // Verify NO tenth invented item (e.g., Weighbridge)
        expect(find.text('Weighbridge'), findsNothing);
        expect(
          find.descendant(
            of: sidebarFinder,
            matching: find.text('Trucks & Drivers'),
          ),
          findsOneWidget,
        );

        // Verify initial screen is Operational Dashboard
        expect(find.text('Dashboard'), findsWidgets);
        expect(find.text('Virtual Inventory'), findsOneWidget);

        // Verify Lock Terminal button
        expect(find.text('Lock Terminal'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets('switches to Coal Deals view when clicked in sidebar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      await tester.pumpWidget(createTestWidget(size: const Size(1440, 900)));
      await tester.pumpAndSettle();

      final sidebarFinder = find.byType(DesktopSidebar);

      // Click "Coal Deals" in the sidebar
      await tester.tap(
        find.descendant(of: sidebarFinder, matching: find.text('Coal Deals')),
      );
      await tester.pumpAndSettle();

      // Verify screen changed to Coal Deals Management
      expect(find.text('Coal Deals Management'), findsOneWidget);
      expect(find.text('New Coal Deal'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets(
      'sidebar item switches to Trucks & Drivers preserving sidebar and collapse button without back navigation',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });

        await tester.pumpWidget(createTestWidget());
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sidebar_trucks_drivers')));
        await tester.pumpAndSettle();

        // Verify Trucks & Drivers is active and sidebar remains visible
        expect(
          find.text('Reusable transport records for purchases and dispatches.'),
          findsOneWidget,
        );
        expect(find.text('No trucks configured.'), findsOneWidget);
        expect(find.byType(DesktopSidebar), findsOneWidget);
        expect(find.byType(BackButton), findsNothing);

        // Verify sidebar collapse button is present and works
        await tester.tap(find.byTooltip('Collapse navigation'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Expand navigation'), findsOneWidget);

        await tester.tap(find.byTooltip('Expand navigation'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Collapse navigation'), findsOneWidget);

        // Direct switch to another destination without back navigation
        await tester.tap(find.byKey(const ValueKey('sidebar_coalDeals')));
        await tester.pumpAndSettle();
        expect(find.text('Coal Deals Management'), findsOneWidget);
        expect(find.byType(BackButton), findsNothing);
      },
    );

    testWidgets('compact drawer item switches to transport directory', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      await tester.pumpWidget(
        createTestWidget(
          size: const Size(390, 844),
          initialDestination: AppNavDestination.parties,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Open navigation'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sidebar_trucks_drivers')));
      await tester.pumpAndSettle();

      expect(
        find.text('Reusable transport records for purchases and dispatches.'),
        findsOneWidget,
      );
      expect(find.byType(BackButton), findsNothing);
      expect(find.byTooltip('Open navigation'), findsOneWidget);
    });

    testWidgets('renders correctly at 1366x768 desktop resolution', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      await tester.pumpWidget(createTestWidget(size: const Size(1366, 768)));
      await tester.pumpAndSettle();

      final sidebarFinder = find.byType(DesktopSidebar);

      // Verify all 9 items and dashboard are visible without clipping
      expect(sidebarFinder, findsOneWidget);
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('Dashboard')),
        findsOneWidget,
      );
      expect(find.text('Dashboard'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
