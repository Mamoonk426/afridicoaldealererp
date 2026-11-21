import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../identity/uuid_service.dart';
import '../models/sync_conflict.dart';
import 'network_connectivity_service.dart';
import 'outbox_dispatcher.dart';
import 'outbox_retry_policy.dart';

/// Worker responsible for managing the transactional outbox queue, bounded retry scheduling,
/// and crash/restart recovery (CT-078 / Architecture §7).
///
/// Invariants:
/// - Crash/restart retains queued event with identical operation UUID and payload hash.
/// - In-flight operations interrupted by a crash are recovered back to 'pending'.
/// - Offline status halts retries and avoids burning retry counts.
/// - Retries follow bounded exponential backoff up to max delay cap.
/// - Causal order is preserved by processing records chronologically (`createdAt ASC`).
class OutboxRetryWorker {
  OutboxRetryWorker({
    required this.db,
    required this.dispatcher,
    NetworkConnectivityService? connectivityService,
    OutboxRetryPolicy? retryPolicy,
  }) : _connectivity =
           connectivityService ?? ControllableNetworkConnectivityService(),
       _retryPolicy = retryPolicy ?? const OutboxRetryPolicy();

  final AppDatabase db;
  final OutboxDispatcher dispatcher;
  final NetworkConnectivityService _connectivity;
  final OutboxRetryPolicy _retryPolicy;

  Timer? _periodicTimer;
  StreamSubscription<bool>? _connectivitySubscription;
  bool _isProcessing = false;

  NetworkConnectivityService get connectivity => _connectivity;
  OutboxRetryPolicy get retryPolicy => _retryPolicy;

  /// Recovers any stalled in-flight entries back to pending on startup (CT-078 crash recovery).
  ///
  /// Guarantees that if the process terminates or crashes mid-dispatch,
  /// the event retains its original operationId, payloadHash, and payloadJson.
  Future<int> recoverInFlight() async {
    final stalled = await (db.select(
      db.syncOutbox,
    )..where((tbl) => tbl.status.equals('in_flight'))).get();

    if (stalled.isEmpty) return 0;

    for (final item in stalled) {
      await (db.update(
        db.syncOutbox,
      )..where((tbl) => tbl.id.equals(item.id))).write(
        SyncOutboxCompanion(
          status: const Value('pending'),
          lastError: const Value(
            'Recovered from interrupted in-flight run (crash/restart recovery)',
          ),
        ),
      );
    }

    return stalled.length;
  }

  /// Processes all eligible pending and failed outbox entries in causal order (`createdAt ASC`).
  ///
  /// If [forceRetry] is true, ignores [nextRetryAt] backoff thresholds and attempts all pending and failed entries.
  /// Returns the number of events successfully synchronized in this run.
  Future<int> processPendingQueue({bool forceRetry = false}) async {
    // Avoid re-entrant concurrency within the same worker instance
    if (_isProcessing) return 0;
    _isProcessing = true;

    try {
      // 1. Guard against executing when offline
      if (!_connectivity.isOnline) {
        return 0;
      }

      final now = DateTime.now();

      // 2. Fetch eligible outbox records ordered by createdAt ASC
      final eligible =
          await (db.select(db.syncOutbox)
                ..where(
                  (tbl) => forceRetry
                      ? (tbl.status.equals('pending') |
                            tbl.status.equals('failed'))
                      : ((tbl.status.equals('pending') |
                                tbl.status.equals('failed')) &
                            (tbl.nextRetryAt.isNull() |
                                tbl.nextRetryAt.isSmallerOrEqualValue(now))),
                )
                ..orderBy([(tbl) => OrderingTerm.asc(tbl.createdAt)]))
              .get();

      if (eligible.isEmpty) return 0;

      // SQLite stores DateTime at second precision. Local insertion order
      // preserves dependencies saved within that same second.
      final orderedIds = await db
          .customSelect('SELECT id FROM sync_outbox ORDER BY rowid ASC')
          .get();
      final positions = <String, int>{};
      for (var i = 0; i < orderedIds.length; i++) {
        positions[orderedIds[i].read<String>('id')] = i;
      }
      eligible.sort((a, b) {
        final byTime = a.createdAt.compareTo(b.createdAt);
        return byTime != 0
            ? byTime
            : (positions[a.id] ?? 0).compareTo(positions[b.id] ?? 0);
      });

      int syncedCount = 0;

      for (final record in eligible) {
        // A full reversal is a chain of ordinary reversal events. Do not
        // publish a later member while its predecessor is awaiting retry.
        if (record.eventType == 'FINANCIAL_REVERSAL_POSTED') {
          final payload = jsonDecode(record.payloadJson);
          final previous = payload is Map
              ? payload['previous_reversal_operation_id']?.toString()
              : null;
          if (previous != null && previous.isNotEmpty) {
            final predecessor =
                await (db.select(db.syncOutbox)..where(
                      (row) => row.operationId.equals(previous.toLowerCase()),
                    ))
                    .getSingleOrNull();
            if (predecessor == null || predecessor.status != 'synced') {
              continue;
            }
          }
        }
        if (record.status == 'failed' &&
            record.eventType == 'MUTABLE_RECORD_CHANGED') {
          final openConflict =
              await (db.select(db.syncConflicts)..where(
                    (c) =>
                        c.operationId.equals(record.operationId) &
                        c.status.equals('open'),
                  ))
                  .getSingleOrNull();
          if (openConflict != null) continue;
        }
        if (record.eventType == 'SALE_FINALIZED') {
          final payload = jsonDecode(record.payloadJson);
          final prior = payload is Map
              ? payload['prior_sale_reversal_operation_ids']
              : null;
          if (prior is List) {
            var ready = true;
            for (final operationId in prior) {
              final previous =
                  await (db.select(db.syncOutbox)..where(
                        (row) => row.operationId.equals(
                          operationId.toString().toLowerCase(),
                        ),
                      ))
                      .getSingleOrNull();
              // Missing local outbox means the journal originated on another
              // device and was already received from the cloud.
              if (previous != null && previous.status != 'synced') {
                ready = false;
                break;
              }
            }
            if (!ready) continue;
          }
        }
        // Re-check connectivity before each dispatch
        if (!_connectivity.isOnline) {
          break;
        }

        // Mark in-flight
        await (db.update(db.syncOutbox)
              ..where((tbl) => tbl.id.equals(record.id)))
            .write(const SyncOutboxCompanion(status: Value('in_flight')));

        final result = await dispatcher.dispatch(record);

        if (result.isSuccess) {
          final ackJson = result.rawResponse != null
              ? jsonEncode(result.rawResponse)
              : null;

          // Mark synced and record remote ack on outbox record (CT-079 / Architecture §7)
          await (db.update(
            db.syncOutbox,
          )..where((tbl) => tbl.id.equals(record.id))).write(
            SyncOutboxCompanion(
              status: const Value('synced'),
              syncedAt: Value(DateTime.now()),
              lastError: const Value(null),
              nextRetryAt: const Value(null),
              remoteCommitId: Value(result.remoteCommitId),
              remoteAckJson: Value(ackJson),
            ),
          );

          // Record per-operation cursor / watermark in sync_watermarks (CT-079)
          await db
              .into(db.syncWatermarks)
              .insertOnConflictUpdate(
                SyncWatermarksCompanion.insert(
                  streamName: 'cloud_push',
                  lastAckOperationId: Value(record.operationId),
                  lastCursor: Value(result.remoteCommitId),
                  updatedAt: DateTime.now(),
                ),
              );

          syncedCount++;
        } else {
          if (result.isConflict) {
            final previous =
                await (db.select(db.syncConflicts)
                      ..where((c) => c.operationId.equals(record.operationId)))
                    .getSingleOrNull();
            if (previous == null) {
              await db
                  .into(db.syncConflicts)
                  .insert(
                    SyncConflictsCompanion.insert(
                      id: const UuidService().generate(),
                      operationId: record.operationId,
                      conflictType: ConflictType.mutableRecordConflict.dbValue,
                      detailsJson: jsonEncode({
                        'aggregate_type': record.aggregateType,
                        'aggregate_id': record.aggregateId,
                        'reason': result.errorMessage,
                      }),
                      createdAt: DateTime.now(),
                    ),
                  );
            }
          }
          // Bounded exponential backoff calculation
          final nextRetryCount = record.retryCount + 1;
          final nextRetryTime = _retryPolicy.calculateNextRetryAt(
            nextRetryCount,
            from: DateTime.now(),
          );

          await (db.update(
            db.syncOutbox,
          )..where((tbl) => tbl.id.equals(record.id))).write(
            SyncOutboxCompanion(
              status: const Value('failed'),
              retryCount: Value(nextRetryCount),
              lastError: Value(result.errorMessage ?? 'Dispatch failed'),
              nextRetryAt: Value(nextRetryTime),
            ),
          );

          // If failure is transient, pause processing this batch to avoid out-of-order failures
          if (result.isTransient) {
            break;
          }
        }
      }

      return syncedCount;
    } finally {
      _isProcessing = false;
    }
  }

  /// Starts background periodic checking and attaches to connectivity transitions.
  void startPeriodicSync({Duration interval = const Duration(seconds: 30)}) {
    stopPeriodicSync();

    // 1. Initial recovery
    unawaited(recoverInFlight().then((_) => processPendingQueue()));

    // 2. Listen for offline -> online transition
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      isOnline,
    ) {
      if (isOnline) {
        unawaited(processPendingQueue());
      }
    });

    // 3. Periodic timer
    _periodicTimer = Timer.periodic(interval, (_) {
      unawaited(processPendingQueue());
    });
  }

  /// Stops periodic timers and unsubscribes from connectivity events.
  void stopPeriodicSync() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
  }

  /// Queries the count of pending and failed outbox entries awaiting sync.
  Future<int> getPendingCount() async {
    final count =
        await (db.selectOnly(db.syncOutbox)
              ..where(
                db.syncOutbox.status.equals('pending') |
                    db.syncOutbox.status.equals('in_flight') |
                    db.syncOutbox.status.equals('failed'),
              )
              ..addColumns([db.syncOutbox.id.count()]))
            .getSingle();
    return count.read(db.syncOutbox.id.count()) ?? 0;
  }

  /// Streams the current list of outbox events for monitoring and UI.
  Stream<List<SyncOutboxData>> watchOutboxEvents() {
    return (db.select(
      db.syncOutbox,
    )..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])).watch();
  }
}
