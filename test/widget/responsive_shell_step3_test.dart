import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/shell/erp_workspace_route.dart';
import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';
import 'package:afridicoaldealererp/app/shell/widgets/app_header.dart';
import 'package:afridicoaldealererp/app/shell/widgets/desktop_sidebar.dart';
import 'package:afridicoaldealererp/app/shell/widgets/mobile_bottom_navigation.dart';
import 'package:afridicoaldealererp/app/shell/widgets/mobile_tab_sub_bar.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/bank_cash_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/dispatch_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/purchase_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/sales_report_providers.dart';
import 'package:afridicoaldealererp/features/sync/models/sync_summary_stats.dart';
import 'package:afridicoaldealererp/features/sync/providers/sync_dashboard_providers.dart';
import 'package:afridicoaldealererp/features/sync/ui/widgets/sync_indicator.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _NavigationOverride extends NavigationNotifier {
  _NavigationOverride(this.initial);

  final AppNavDestination initial;

  @override
  AppNavDestination build() => initial;
}

void main() {
  Widget shellHost({
    required Size size,
    AppNavDestination initial = AppNavDestination.dashboard,
    SyncSummaryStats sync = const SyncSummaryStats.empty(),
  }) => ProviderScope(
    overrides: [
      navigationProvider.overrideWith(() => _NavigationOverride(initial)),
      syncAutoStartProvider.overrideWithValue(null),
      syncSummaryStatsProvider.overrideWithValue(sync),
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
      dealsStreamProvider.overrideWith((ref) => Stream.value(const [])),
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

  for (final size in const [Size(1440, 900), Size(1366, 768)]) {
    testWidgets(
      'desktop shell renders without overflow at ${size.width}x${size.height}',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(shellHost(size: size));
        await tester.pumpAndSettle();

        expect(find.byType(DesktopSidebar), findsOneWidget);
        expect(find.byType(MobileBottomNavigation), findsNothing);
        expect(find.text('Dealer Workspace'), findsOneWidget);
        expect(find.byTooltip('Collapse navigation'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('900px is the inclusive desktop boundary', (tester) async {
    const size = Size(900, 700);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(shellHost(size: size));
    await tester.pumpAndSettle();

    expect(find.byType(DesktopSidebar), findsOneWidget);
    expect(find.byType(MobileBottomNavigation), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile shell selects grouped destinations with 48dp targets', (
    tester,
  ) async {
    const size = Size(360, 800);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(shellHost(size: size));
    await tester.pumpAndSettle();

    expect(find.byType(MobileBottomNavigation), findsOneWidget);
    expect(find.byType(DesktopSidebar), findsNothing);
    for (final name in ['home', 'deals', 'dispatch', 'finance', 'more']) {
      expect(
        tester.getSize(find.byKey(ValueKey('mobile-nav-$name'))).height,
        greaterThanOrEqualTo(48),
      );
    }
    expect(
      tester.getSize(find.byType(SyncIndicator)).height,
      greaterThanOrEqualTo(48),
    );

    await tester.tap(find.text('Deals'));
    await tester.pumpAndSettle();
    expect(find.byType(MobileTabSubBar), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(MobileTabSubBar),
        matching: find.text('Pending Sales'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pending Sales Queue'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('system back closes More and returns to Home', (tester) async {
    const size = Size(360, 800);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(shellHost(size: size));
    await tester.pumpAndSettle();

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('REPORTS & ANALYTICS'), findsOneWidget);
    final dynamic widgetsAppState = tester.state(find.byType(WidgetsApp));
    await widgetsAppState.didPopRoute();
    await tester.pumpAndSettle();
    expect(find.text('QUICK ACTIONS'), findsOneWidget);
  });

  final syncCases = <String, SyncSummaryStats>{
    'Synced': const SyncSummaryStats.empty(),
    'Pending 3': const SyncSummaryStats(
      pendingCount: 3,
      inFlightCount: 0,
      syncedCount: 2,
      failedCount: 0,
      openConflictsCount: 0,
      dependencyQueueCount: 0,
      isOnline: true,
    ),
    'Offline': const SyncSummaryStats.empty(isOnline: false),
    'Error': const SyncSummaryStats(
      pendingCount: 0,
      inFlightCount: 0,
      syncedCount: 2,
      failedCount: 1,
      openConflictsCount: 0,
      dependencyQueueCount: 0,
      isOnline: true,
    ),
  };

  for (final entry in syncCases.entries) {
    testWidgets('top bar shows real ${entry.key} sync state', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            navigationProvider.overrideWith(
              () => _NavigationOverride(AppNavDestination.dashboard),
            ),
            syncSummaryStatsProvider.overrideWithValue(entry.value),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(appBar: AppHeader(isCompact: false)),
          ),
        ),
      );
      await tester.pump();
      expect(find.text(entry.key), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('workspace Back returns without changing route result behavior', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          syncSummaryStatsProvider.overrideWithValue(
            const SyncSummaryStats.empty(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ErpWorkspaceRoute(
                      child: Center(child: Text('Detail content')),
                    ),
                  ),
                ),
                child: const Text('Open detail'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open detail'));
    await tester.pumpAndSettle();
    expect(find.text('Detail content'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Open detail'), findsOneWidget);
  });
}
