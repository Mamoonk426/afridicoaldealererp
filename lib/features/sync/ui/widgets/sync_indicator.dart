import '../../../../app/shell/erp_workspace_route.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_theme.dart';
import '../../models/sync_summary_stats.dart';
import '../../providers/sync_dashboard_providers.dart';
import '../data_synchronization_screen.dart';

/// Reusable indicator displaying the active synchronization state (CT-082 / Frontend Spec §5).
///
/// Reflected states:
/// - `offline`: Local DB operational; transactions safely queued.
/// - `syncing`: Operations currently in flight to cloud.
/// - `conflict`: Invariant divergences recorded requiring review.
/// - `error`: Retries scheduled due to transient/permanent failures.
/// - `queued`: Local mutations waiting for server dispatch.
/// - `synced`: All local operations successfully acknowledged.
class SyncIndicator extends ConsumerWidget {
  const SyncIndicator({super.key, this.onTap, this.compact = false});

  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(syncSummaryStatsProvider);
    final isManualSyncing = ref.watch(manualSyncControllerProvider).isLoading;

    final state = isManualSyncing
        ? SyncIndicatorState.syncing
        : stats.indicatorState;
    final label = isManualSyncing ? 'Syncing...' : stats.indicatorLabel;

    Color backgroundColor;
    Color borderColor;
    Color contentColor;
    IconData icon;

    switch (state) {
      case SyncIndicatorState.offline:
        backgroundColor = ErpColors.surfaceLow;
        borderColor = ErpColors.border;
        contentColor = ErpColors.slate;
        icon = LucideIcons.cloudOff;
        break;
      case SyncIndicatorState.syncing:
        backgroundColor = const Color(0xFFE0F2FE);
        borderColor = const Color(0xFFBAE6FD);
        contentColor = const Color(0xFF0284C7);
        icon = LucideIcons.refreshCw;
        break;
      case SyncIndicatorState.conflict:
        backgroundColor = const Color(0xFFFEF3C7);
        borderColor = const Color(0xFFFDE68A);
        contentColor = const Color(0xFFD97706);
        icon = LucideIcons.triangleAlert;
        break;
      case SyncIndicatorState.error:
        backgroundColor = const Color(0xFFFEE2E2);
        borderColor = const Color(0xFFFECACA);
        contentColor = ErpColors.error;
        icon = LucideIcons.circleAlert;
        break;
      case SyncIndicatorState.queued:
        backgroundColor = const Color(0xFFFEF3C7);
        borderColor = const Color(0xFFFDE68A);
        contentColor = const Color(0xFFB45309);
        icon = LucideIcons.cloudUpload;
        break;
      case SyncIndicatorState.synced:
        backgroundColor = ErpColors.successSurface;
        borderColor = ErpColors.success.withValues(alpha: 0.25);
        contentColor = ErpColors.success;
        icon = LucideIcons.cloudCheck;
        break;
    }

    return Tooltip(
      message: '$label · View sync queue and conflicts',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ErpRadii.pill),
          onTap: () {
            if (onTap != null) {
              onTap!();
            } else {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ErpWorkspaceRoute(
                    child: const DataSynchronizationScreen(),
                  ),
                ),
              );
            }
          },
          child: Container(
            padding: compact
                ? const EdgeInsets.all(14)
                : const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(ErpRadii.pill),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (state == SyncIndicatorState.syncing)
                  Padding(
                    padding: EdgeInsets.only(right: compact ? 0 : 6),
                    child: SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(contentColor),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: EdgeInsets.only(right: compact ? 0 : 6),
                    child: Icon(icon, size: 14, color: contentColor),
                  ),
                if (!compact)
                  Flexible(
                    child: Text(
                      label,
                      key: const ValueKey('sync_indicator_label'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: contentColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
