import 'package:drift/drift.dart';

/// Transactional offline sync outbox queue (CT-008 / CT-078 / Architecture §7).
class SyncOutbox extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().unique()();
  TextColumn get aggregateType => text()();
  TextColumn get aggregateId => text()();
  TextColumn get eventType => text()();
  TextColumn get payloadJson => text()();
  TextColumn get payloadHash => text().withDefault(const Constant(''))();
  TextColumn get status => text().withDefault(
    const Constant('pending'),
  )(); // pending, in_flight, synced, failed
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get nextRetryAt => dateTime().nullable()();
  TextColumn get dealerId => text().nullable()();
  TextColumn get deviceId => text().nullable()();
  IntColumn get schemaVersion => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get syncedAt => dateTime().nullable()();
  TextColumn get remoteCommitId => text().nullable()();
  TextColumn get remoteAckJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Client-side sync watermark and cursor tracking table for push and pull streams (CT-079 / CT-080).
class SyncWatermarks extends Table {
  TextColumn get streamName => text()(); // e.g. 'cloud_push', 'cloud_pull'
  TextColumn get lastAckOperationId => text().nullable()();
  TextColumn get lastCursor => text().nullable()();
  IntColumn get lastSequence => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {streamName};
}

/// Incoming operation deduplication tracking table.
class InboxDedup extends Table {
  TextColumn get operationId => text()();
  DateTimeColumn get processedAt => dateTime()();
  TextColumn get payloadHash => text().nullable()();

  @override
  Set<Column> get primaryKey => {operationId};
}

/// Sync conflicts requiring review or recording resolution.
class SyncConflicts extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text()();
  TextColumn get conflictType => text()();
  TextColumn get detailsJson => text()();
  TextColumn get status =>
      text().withDefault(const Constant('open'))(); // open, resolved, ignored
  DateTimeColumn get resolvedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Queued sync events waiting for missing parent dependencies (CT-081).
class SyncDependencyQueue extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().unique()();
  TextColumn get missingAggregateType => text()();
  TextColumn get missingAggregateId => text()();
  TextColumn get eventJson => text()();
  IntColumn get retryAttempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Immutable system and user action audit log.
class AuditLogs extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().nullable()();
  TextColumn get actorUid => text().nullable()();
  TextColumn get deviceId => text().nullable()();
  TextColumn get action => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get reason => text().nullable()();
  TextColumn get metadataJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
