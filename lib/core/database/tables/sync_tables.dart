import 'package:drift/drift.dart';

/// Transactional offline sync outbox queue.
class SyncOutbox extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().unique()();
  TextColumn get aggregateType => text()();
  TextColumn get aggregateId => text()();
  TextColumn get eventType => text()();
  TextColumn get payloadJson => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))(); // pending, in_flight, synced, failed
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get syncedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Incoming operation deduplication tracking table.
class InboxDedup extends Table {
  TextColumn get operationId => text()();
  DateTimeColumn get processedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {operationId};
}

/// Sync conflicts requiring review or recording resolution.
class SyncConflicts extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text()();
  TextColumn get conflictType => text()();
  TextColumn get detailsJson => text()();
  TextColumn get status => text().withDefault(const Constant('open'))(); // open, resolved, ignored
  DateTimeColumn get resolvedAt => dateTime().nullable()();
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
