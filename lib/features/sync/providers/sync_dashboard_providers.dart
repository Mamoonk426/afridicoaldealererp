import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/sync/models/sync_conflict.dart';
import '../../../../core/sync/providers/sync_providers.dart';
import '../../../../core/sync/services/cloud_pull_service.dart';
import '../../authentication/providers/auth_state_provider.dart';
import '../models/sync_summary_stats.dart';

/// Stream of all recorded sync conflicts ordered by most recent (CT-081 / CT-082).
final syncConflictsStreamProvider = StreamProvider<List<SyncConflictRecord>>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.syncConflicts)
        ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
      .watch()
      .map((rows) => rows.map(SyncConflictRecord.fromData).toList());
});

/// Stream of events waiting in the causal dependency queue (CT-081).
final syncDependencyQueueStreamProvider =
    StreamProvider<List<SyncDependencyQueueData>>((ref) {
      final db = ref.watch(appDatabaseProvider);
      return (db.select(
        db.syncDependencyQueue,
      )..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])).watch();
    });

/// Stream of watermark records for tracking push/pull stream states (CT-079 / CT-080).
final syncWatermarksStreamProvider = StreamProvider<List<SyncWatermark>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.select(db.syncWatermarks).watch();
});

/// Real-time computed summary statistics of the entire synchronization engine (CT-082).
final syncSummaryStatsProvider = Provider<SyncSummaryStats>((ref) {
  final outboxList = ref.watch(outboxEventsStreamProvider).valueOrNull ?? [];
  final conflictsList =
      ref.watch(syncConflictsStreamProvider).valueOrNull ?? [];
  final dependencyList =
      ref.watch(syncDependencyQueueStreamProvider).valueOrNull ?? [];
  final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? true;
  final runtimeStatus = ref.watch(syncRuntimeStatusProvider);

  int pending = 0;
  int inFlight = 0;
  int synced = 0;
  int failed = 0;
  DateTime? lastSynced;

  for (final item in outboxList) {
    switch (item.status) {
      case 'pending':
        pending++;
        break;
      case 'in_flight':
        inFlight++;
        break;
      case 'synced':
        synced++;
        if (item.syncedAt != null &&
            (lastSynced == null || item.syncedAt!.isAfter(lastSynced))) {
          lastSynced = item.syncedAt;
        }
        break;
      case 'failed':
        failed++;
        break;
    }
  }

  final openConflicts = conflictsList.where((c) => c.isOpen).length;

  return SyncSummaryStats(
    pendingCount: pending,
    inFlightCount: inFlight,
    syncedCount: synced,
    failedCount: failed,
    openConflictsCount: openConflicts,
    dependencyQueueCount: dependencyList.length,
    lastSyncedAt: lastSynced,
    isOnline: isOnline,
    syncErrorMessage: runtimeStatus.errorMessage,
  );
});

/// Outcome description of a complete sync execution cycle (Push + Pull).
@immutable
class SyncExecutionResult {
  const SyncExecutionResult({
    required this.pushedCount,
    required this.pulledCount,
    required this.conflictsFlagged,
    required this.requeuedCount,
    required this.isOnline,
    this.errorMessage,
    required this.isSuccess,
  });

  const SyncExecutionResult.offline()
    : pushedCount = 0,
      pulledCount = 0,
      conflictsFlagged = 0,
      requeuedCount = 0,
      isOnline = false,
      errorMessage = 'Device is currently offline. All changes remain saved safely in the local database.',
      isSuccess = false;

  final int pushedCount;
  final int pulledCount;
  final int conflictsFlagged;
  final int requeuedCount;
  final bool isOnline;
  final String? errorMessage;
  final bool isSuccess;
}

/// Controller managing user-initiated sync actions and conflict acknowledgements (CT-082).
class ManualSyncController extends Notifier<AsyncValue<SyncExecutionResult?>> {
  @override
  AsyncValue<SyncExecutionResult?> build() => const AsyncData(null);

  /// Executes an immediate synchronization cycle: pushes pending outbox events then pulls remote updates.
  Future<SyncExecutionResult> triggerSync({bool forceRetry = true}) async {
    state = const AsyncLoading();
    final connectivity = ref.read(connectivityServiceProvider);
    if (!connectivity.isOnline) {
      const offlineResult = SyncExecutionResult.offline();
      state = const AsyncData(offlineResult);
      return offlineResult;
    }

    try {
      final retryWorker = ref.read(outboxRetryWorkerProvider);
      final pullService = ref.read(cloudPullServiceProvider);

      // 1. Recover any stalled in-flight entries
      await retryWorker.recoverInFlight();

      // 2. Process outbox push
      final pushed = await retryWorker.processPendingQueue(
        forceRetry: forceRetry,
      );

      // 3. Process cloud pull and replay
      final dealerId = ref.read(appAuthStateProvider).user?.id;
      if (dealerId == null) {
        throw StateError('Sign in before synchronizing data.');
      }
      final pullResult = await pullService.pullAndReplay(dealerId: dealerId);
      final db = ref.read(appDatabaseProvider);
      final unsent = (await db.select(db.syncOutbox).get())
          .where((event) => event.status != 'synced')
          .length;
      final openConflicts = (await db.select(db.syncConflicts).get())
          .where((conflict) => conflict.status == 'open')
          .length;
      final clean = unsent == 0 && openConflicts == 0;

      final executionResult = SyncExecutionResult(
        pushedCount: pushed,
        pulledCount: pullResult.eventsApplied,
        conflictsFlagged: pullResult.eventsConflictFlagged,
        requeuedCount: pullResult.eventsRequeued,
        isOnline: true,
        errorMessage: !pullResult.isComplete
            ? 'Cloud history is still downloading. Run Sync Now again.'
            : (!pullResult.isSuccess
                  ? pullResult.errorMessage
                  : (!clean
                        ? '$unsent change(s) still need cloud acknowledgement; $openConflicts conflict(s) need review.'
                        : null)),
        isSuccess: pullResult.isSuccess && pullResult.isComplete && clean,
      );

      if (executionResult.isSuccess) {
        ref.read(syncRuntimeStatusProvider.notifier).reportHealthy();
      } else if (executionResult.errorMessage != null) {
        ref
            .read(syncRuntimeStatusProvider.notifier)
            .reportStalled(executionResult.errorMessage!);
      }

      state = AsyncData(executionResult);
      return executionResult;
    } catch (e, st) {
      ref.read(syncRuntimeStatusProvider.notifier).reportError(e.toString());
      final errorResult = SyncExecutionResult(
        pushedCount: 0,
        pulledCount: 0,
        conflictsFlagged: 0,
        requeuedCount: 0,
        isOnline: true,
        errorMessage: e.toString(),
        isSuccess: false,
      );
      state = AsyncError(e, st);
      return errorResult;
    }
  }

  /// Marks an open conflict as resolved in the audit ledger without altering immutable posted financial entries.
  Future<void> resolveConflict(String conflictId) async {
    final db = ref.read(appDatabaseProvider);
    final conflict = await (db.select(
      db.syncConflicts,
    )..where((tbl) => tbl.id.equals(conflictId))).getSingleOrNull();
    if (conflict?.conflictType == ConflictType.mutableRecordConflict.dbValue) {
      throw StateError(
        'Reconcile the competing record versions before resolving this conflict.',
      );
    }
    await (db.update(
      db.syncConflicts,
    )..where((tbl) => tbl.id.equals(conflictId))).write(
      SyncConflictsCompanion(
        status: const Value('resolved'),
        resolvedAt: Value(DateTime.now()),
      ),
    );
  }
}

/// Provider for user-triggered sync operations and state.
final manualSyncControllerProvider =
    NotifierProvider<ManualSyncController, AsyncValue<SyncExecutionResult?>>(
      ManualSyncController.new,
    );
