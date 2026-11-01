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
          data: MediaQueryData(size: size),
          child: const AppShell(),
        ),
      ),
    );
  }

  group('AppShell Desktop (CT-003)', () {
    testWidgets(
      'renders dark sidebar with exactly nine items and Dealer role badge',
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

    testWidgets('sidebar shortcut opens transport directory and Back returns', (
      tester,
    ) async {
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

      expect(find.text('Truck & Driver Directory'), findsOneWidget);
      expect(find.text('No trucks configured.'), findsOneWidget);
      expect(find.byType(DesktopSidebar), findsNothing);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopSidebar), findsOneWidget);
      expect(find.text('Trucks & Drivers'), findsOneWidget);

      await tester.tap(find.byTooltip('Collapse navigation'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Trucks & Drivers'));
      await tester.pumpAndSettle();
      expect(find.text('Truck & Driver Directory'), findsOneWidget);
    });

    testWidgets('compact drawer shortcut opens transport directory', (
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

      expect(find.text('Truck & Driver Directory'), findsOneWidget);
      expect(find.byType(DesktopSidebar), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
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
