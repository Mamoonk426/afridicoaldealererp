import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../providers/sync_providers.dart';
import 'network_connectivity_service.dart';
import 'outbox_dispatcher.dart';
import 'outbox_retry_policy.dart';

/// Status of an individual cloud push operation (CT-079 / Architecture §7).
enum CloudPushStatus { applied, duplicate, failed }

/// Result of pushing a domain event to the remote cloud store.
@immutable
class CloudPushResult {
  const CloudPushResult.applied({
    required this.operationId,
    this.remoteCommitId,
    this.message,
    this.processedAt,
  }) : status = CloudPushStatus.applied,
       errorMessage = null,
       isTransient = false;

  const CloudPushResult.duplicate({
    required this.operationId,
    this.remoteCommitId,
    this.message,
    this.processedAt,
  }) : status = CloudPushStatus.duplicate,
       errorMessage = null,
       isTransient = false;

  const CloudPushResult.failed({
    required this.operationId,
    required this.errorMessage,
    this.isTransient = true,
  }) : status = CloudPushStatus.failed,
       remoteCommitId = null,
       message = null,
       processedAt = null;

  final CloudPushStatus status;
  final String operationId;
  final String? remoteCommitId;
  final String? message;
  final String? errorMessage;
  final bool isTransient;
  final DateTime? processedAt;

  bool get isSuccess =>
      status == CloudPushStatus.applied || status == CloudPushStatus.duplicate;
  bool get isDuplicate => status == CloudPushStatus.duplicate;
  bool get isApplied => status == CloudPushStatus.applied;
}

/// Service handling idempotent cloud synchronization push operations (CT-079 / CT-018 / Architecture §7).
///
/// Invariants:
/// - Re-pushing the exact same operation UUID multiple times results in exactly ONE cloud posting.
/// - Duplicate pushes are acknowledged idempotently without posting additional journals or records.
/// - Authoritative server commit IDs and ack timestamps are recorded on the outbox event and sync watermark.
class CloudPushService {
  CloudPushService({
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

  /// Pushes a single outbox record to the cloud and commits per-operation ack/cursor.
  Future<CloudPushResult> pushOperation(SyncOutboxData record) async {
    // 1. Connectivity check
    if (!_connectivity.isOnline) {
      return CloudPushResult.failed(
        operationId: record.operationId,
        errorMessage: 'Cannot push operation while device is offline.',
        isTransient: true,
      );
    }

    // 2. Mark in-flight
    await (db.update(db.syncOutbox)..where((tbl) => tbl.id.equals(record.id)))
        .write(const SyncOutboxCompanion(status: Value('in_flight')));

    // 3. Dispatch to remote
    final result = await dispatcher.dispatch(record);

    if (result.isSuccess) {
      final ackJson = result.rawResponse != null
          ? jsonEncode(result.rawResponse)
          : null;
      final now = DateTime.now();

      // Step A: Record per-operation ack on outbox table
      await (db.update(
        db.syncOutbox,
      )..where((tbl) => tbl.id.equals(record.id))).write(
        SyncOutboxCompanion(
          status: const Value('synced'),
          syncedAt: Value(now),
          lastError: const Value(null),
          nextRetryAt: const Value(null),
          remoteCommitId: Value(result.remoteCommitId),
          remoteAckJson: Value(ackJson),
        ),
      );

      // Step B: Record per-operation cursor / watermark
      await db
          .into(db.syncWatermarks)
          .insertOnConflictUpdate(
            SyncWatermarksCompanion.insert(
              streamName: 'cloud_push',
              lastAckOperationId: Value(record.operationId),
              lastCursor: Value(result.remoteCommitId),
              updatedAt: now,
            ),
          );

      if (result.isDuplicate) {
        return CloudPushResult.duplicate(
          operationId: record.operationId,
          remoteCommitId: result.remoteCommitId,
          message: result.message,
          processedAt: result.processedAt,
        );
      } else {
        return CloudPushResult.applied(
          operationId: record.operationId,
          remoteCommitId: result.remoteCommitId,
          message: result.message,
          processedAt: result.processedAt,
        );
      }
    } else {
      // Failure handling with bounded backoff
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

      return CloudPushResult.failed(
        operationId: record.operationId,
        errorMessage: result.errorMessage ?? 'Remote push failed',
        isTransient: result.isTransient,
      );
    }
  }

  /// Retrieves the latest push cursor watermark recorded for the device.
  Future<SyncWatermark?> getPushWatermark() async {
    return (db.select(
      db.syncWatermarks,
    )..where((tbl) => tbl.streamName.equals('cloud_push'))).getSingleOrNull();
  }
}

/// Provider for CloudPushService.
final cloudPushServiceProvider = Provider<CloudPushService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final dispatcher = ref.watch(outboxDispatcherProvider);
  final connectivity = ref.watch(connectivityServiceProvider);
  final policy = ref.watch(outboxRetryPolicyProvider);

  return CloudPushService(
    db: db,
    dispatcher: dispatcher,
    connectivityService: connectivity,
    retryPolicy: policy,
  );
});
