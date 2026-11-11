import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/shell/erp_workspace_route.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../models/sync_summary_stats.dart';
import '../../providers/sync_dashboard_providers.dart';
import '../data_synchronization_screen.dart';

class SyncIndicator extends ConsumerWidget {
  const SyncIndicator({
    super.key,
    this.onTap,
    this.compact = false,
    this.concise = false,
  });

  final VoidCallback? onTap;
  final bool compact;
  final bool concise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(syncSummaryStatsProvider);
    final manualSyncing = ref.watch(manualSyncControllerProvider).isLoading;
    final state = manualSyncing
        ? SyncIndicatorState.syncing
        : stats.indicatorState;
    final detailedLabel = manualSyncing ? 'Syncing...' : stats.indicatorLabel;
    final label = concise ? _conciseLabel(state, stats) : detailedLabel;
    final (tone, icon) = switch (state) {
      SyncIndicatorState.offline => (StatusTone.neutral, LucideIcons.cloudOff),
      SyncIndicatorState.syncing => (StatusTone.info, LucideIcons.refreshCw),
      SyncIndicatorState.conflict => (
        StatusTone.warning,
        LucideIcons.triangleAlert,
      ),
      SyncIndicatorState.error => (StatusTone.error, LucideIcons.circleAlert),
      SyncIndicatorState.queued => (
        StatusTone.warning,
        LucideIcons.cloudUpload,
      ),
      SyncIndicatorState.synced => (StatusTone.success, LucideIcons.cloudCheck),
    };

    return Tooltip(
      message: '$label · View sync queue and conflicts',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: context.erp.sizes.mobileTapTarget,
          minWidth: compact ? context.erp.sizes.mobileTapTarget : 0,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(context.erp.radii.pill),
          onTap: () {
            if (onTap != null) {
              onTap!();
              return;
            }
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    ErpWorkspaceRoute(child: const DataSynchronizationScreen()),
              ),
            );
          },
          child: Center(
            child: StatusChip(
              label: label,
              tone: tone,
              icon: icon,
              compact: compact,
            ),
          ),
        ),
      ),
    );
  }

  String _conciseLabel(SyncIndicatorState state, SyncSummaryStats stats) =>
      switch (state) {
        SyncIndicatorState.synced => 'Synced',
        SyncIndicatorState.offline => 'Offline',
        SyncIndicatorState.error || SyncIndicatorState.conflict => 'Error',
        SyncIndicatorState.queued || SyncIndicatorState.syncing =>
          stats.totalUnsynced > 0
              ? 'Pending ${stats.totalUnsynced}'
              : 'Pending',
      };
}
