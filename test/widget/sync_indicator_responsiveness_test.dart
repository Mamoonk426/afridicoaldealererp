import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/features/sync/models/sync_summary_stats.dart';
import 'package:afridicoaldealererp/features/sync/providers/sync_dashboard_providers.dart';
import 'package:afridicoaldealererp/features/sync/ui/widgets/sync_indicator.dart';

void main() {
  for (final online in [true, false]) {
    testWidgets('long sync status fits the sidebar (online=$online)', (
      tester,
    ) async {
      final stats = SyncSummaryStats(
        pendingCount: 123456,
        inFlightCount: 0,
        syncedCount: 0,
        failedCount: 123456,
        openConflictsCount: 0,
        dependencyQueueCount: 0,
        isOnline: online,
      );
      var tapped = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [syncSummaryStatsProvider.overrideWithValue(stats)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(
                  textScaler: TextScaler.linear(1.4),
                ),
                child: Center(
                  child: SizedBox(
                    width: ErpDimensions.sidebarExpanded - 24,
                    child: SyncIndicator(onTap: () => tapped = true),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final label = find.byKey(const ValueKey('sync_indicator_label'));
      expect(label, findsOneWidget);
      expect(tester.widget<Text>(label).data, stats.indicatorLabel);
      expect(tester.takeException(), isNull);
      await tester.tap(label);
      expect(tapped, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
