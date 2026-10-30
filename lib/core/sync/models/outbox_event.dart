import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../database/app_database.dart';
import 'payload_hash.dart';

/// Operational states of an outbox sync event (CT-078 / Architecture §7).
enum OutboxStatus {
  pending,
  inFlight,
  synced,
  failed;

  static OutboxStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'in_flight':
      case 'inflight':
        return OutboxStatus.inFlight;
      case 'synced':
        return OutboxStatus.synced;
      case 'failed':
        return OutboxStatus.failed;
      case 'pending':
      default:
        return OutboxStatus.pending;
    }
  }

  String get dbValue {
    switch (this) {
      case OutboxStatus.inFlight:
        return 'in_flight';
      case OutboxStatus.synced:
        return 'synced';
      case OutboxStatus.failed:
        return 'failed';
      case OutboxStatus.pending:
        return 'pending';
    }
  }
}

/// Immutable domain model representing a queued sync outbox entry.
@immutable
class OutboxEvent {
  const OutboxEvent({
    required this.id,
    required this.operationId,
    required this.aggregateType,
    required this.aggregateId,
    required this.eventType,
    required this.payloadJson,
    required this.payloadHash,
    required this.status,
    required this.retryCount,
    this.lastError,
    this.nextRetryAt,
    this.dealerId,
    this.deviceId,
    this.schemaVersion = 1,
    required this.createdAt,
    this.syncedAt,
    this.remoteCommitId,
    this.remoteAckJson,
  });

  final String id;
  final String operationId;
  final String aggregateType;
  final String aggregateId;
  final String eventType;
  final String payloadJson;
  final String payloadHash;
  final OutboxStatus status;
  final int retryCount;
  final String? lastError;
  final DateTime? nextRetryAt;
  final String? dealerId;
  final String? deviceId;
  final int schemaVersion;
  final DateTime createdAt;
  final DateTime? syncedAt;
  final String? remoteCommitId;
  final String? remoteAckJson;

  Map<String, dynamic> get payloadMap {
    try {
      return jsonDecode(payloadJson) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  /// Creates an [OutboxEvent] from a Drift [SyncOutboxData] row.
  factory OutboxEvent.fromData(SyncOutboxData data) {
    return OutboxEvent(
      id: data.id,
      operationId: data.operationId,
      aggregateType: data.aggregateType,
      aggregateId: data.aggregateId,
      eventType: data.eventType,
      payloadJson: data.payloadJson,
      payloadHash: data.payloadHash.isNotEmpty
          ? data.payloadHash
          : computePayloadHash(data.payloadJson),
      status: OutboxStatus.fromString(data.status),
      retryCount: data.retryCount,
      lastError: data.lastError,
      nextRetryAt: data.nextRetryAt,
      dealerId: data.dealerId,
      deviceId: data.deviceId,
      schemaVersion: data.schemaVersion,
      createdAt: data.createdAt,
      syncedAt: data.syncedAt,
      remoteCommitId: data.remoteCommitId,
      remoteAckJson: data.remoteAckJson,
    );
  }

  OutboxEvent copyWith({
    String? id,
    String? operationId,
    String? aggregateType,
    String? aggregateId,
    String? eventType,
    String? payloadJson,
    String? payloadHash,
    OutboxStatus? status,
    int? retryCount,
    String? lastError,
    DateTime? nextRetryAt,
    String? dealerId,
    String? deviceId,
    int? schemaVersion,
    DateTime? createdAt,
    DateTime? syncedAt,
    String? remoteCommitId,
    String? remoteAckJson,
  }) {
    return OutboxEvent(
      id: id ?? this.id,
      operationId: operationId ?? this.operationId,
      aggregateType: aggregateType ?? this.aggregateType,
      aggregateId: aggregateId ?? this.aggregateId,
      eventType: eventType ?? this.eventType,
      payloadJson: payloadJson ?? this.payloadJson,
      payloadHash: payloadHash ?? this.payloadHash,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError ?? this.lastError,
      nextRetryAt: nextRetryAt ?? this.nextRetryAt,
      dealerId: dealerId ?? this.dealerId,
      deviceId: deviceId ?? this.deviceId,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      createdAt: createdAt ?? this.createdAt,
      syncedAt: syncedAt ?? this.syncedAt,
      remoteCommitId: remoteCommitId ?? this.remoteCommitId,
      remoteAckJson: remoteAckJson ?? this.remoteAckJson,
    );
  }
}
