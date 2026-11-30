import 'package:flutter/foundation.dart';

/// Representation of the overall sync state for UI indicators (CT-082 / Frontend Spec §5).
enum SyncIndicatorState { offline, syncing, conflict, error, queued, synced }

/// Aggregate metrics from the local outbox, conflict queue, and connectivity status (CT-082).
@immutable
class SyncSummaryStats {
  const SyncSummaryStats({
    required this.pendingCount,
    required this.inFlightCount,
    required this.syncedCount,
    required this.failedCount,
    required this.openConflictsCount,
    required this.dependencyQueueCount,
    this.lastSyncedAt,
    required this.isOnline,
    this.syncErrorMessage,
  });

  const SyncSummaryStats.empty({this.isOnline = true})
    : pendingCount = 0,
      inFlightCount = 0,
      syncedCount = 0,
      failedCount = 0,
      openConflictsCount = 0,
      dependencyQueueCount = 0,
      lastSyncedAt = null,
      syncErrorMessage = null;

  final int pendingCount;
  final int inFlightCount;
  final int syncedCount;
  final int failedCount;
  final int openConflictsCount;
  final int dependencyQueueCount;
  final DateTime? lastSyncedAt;
  final bool isOnline;
  final String? syncErrorMessage;

  int get totalUnsynced => pendingCount + inFlightCount + failedCount;
  bool get hasConflicts => openConflictsCount > 0;
  bool get hasErrors =>
      failedCount > 0 ||
      (syncErrorMessage != null && syncErrorMessage!.isNotEmpty);
  bool get isClean => totalUnsynced == 0 && !hasConflicts && !hasErrors;

  SyncIndicatorState get indicatorState {
    if (!isOnline) return SyncIndicatorState.offline;
    if (inFlightCount > 0) return SyncIndicatorState.syncing;
    if (openConflictsCount > 0) return SyncIndicatorState.conflict;
    if (hasErrors) return SyncIndicatorState.error;
    if (pendingCount > 0) return SyncIndicatorState.queued;
    return SyncIndicatorState.synced;
  }

  String get indicatorLabel {
    switch (indicatorState) {
      case SyncIndicatorState.offline:
        return totalUnsynced > 0
            ? 'Offline ($totalUnsynced Queued)'
            : 'Offline';
      case SyncIndicatorState.syncing:
        return 'Syncing...';
      case SyncIndicatorState.conflict:
        return '$openConflictsCount Conflict${openConflictsCount > 1 ? 's' : ''}';
      case SyncIndicatorState.error:
        if (failedCount > 0) {
          return '$failedCount Failed ($totalUnsynced Queued)';
        }
        return 'Sync Stalled';
      case SyncIndicatorState.queued:
        return '$pendingCount Queued';
      case SyncIndicatorState.synced:
        return 'Cloud Synced';
    }
  }
}
