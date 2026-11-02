import 'dart:convert';

import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../identity/uuid_service.dart';
import '../models/payload_hash.dart';

/// Queues a revisioned, non-financial record change in the same SQLite
/// transaction as the local edit. Callers must never use this for posted data.
class MutableRecordSync {
  MutableRecordSync(this.db, {UuidService? uuidService})
    : _uuid = uuidService ?? const UuidService();

  static const eventType = 'MUTABLE_RECORD_CHANGED';
  final AppDatabase db;
  final UuidService _uuid;

  static String streamName(String type, String id) =>
      'mutable:${type.toUpperCase()}:${id.toLowerCase()}';

  Future<T> write<T>({
    required String dealerId,
    required String type,
    required String id,
    required Future<T> Function() action,
    required Future<Map<String, dynamic>> Function() snapshot,
    bool deleted = false,
  }) => db.transaction(() async {
    final value = await action();
    await queue(
      dealerId: dealerId,
      type: type,
      id: id,
      record: deleted ? const {} : await snapshot(),
      deleted: deleted,
    );
    return value;
  });

  /// May be called inside an existing transaction.
  Future<void> queue({
    required String dealerId,
    required String type,
    required String id,
    required Map<String, dynamic> record,
    bool deleted = false,
  }) async {
    final key = streamName(type, id);
    final watermark = await (db.select(
      db.syncWatermarks,
    )..where((w) => w.streamName.equals(key))).getSingleOrNull();
    final baseRevision = watermark?.lastSequence ?? 0;
    final operationId = _uuid.generate().toLowerCase();
    final now = DateTime.now();
    final payload = <String, dynamic>{
      'entity_type': type.toUpperCase(),
      'entity_id': id,
      'base_revision': baseRevision,
      'revision': baseRevision + 1,
      'deleted': deleted,
      'record': record,
    };
    await db
        .into(db.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            id: _uuid.generate(),
            operationId: operationId,
            aggregateType: type.toUpperCase(),
            aggregateId: id,
            eventType: eventType,
            payloadJson: jsonEncode(payload),
            payloadHash: Value(computePayloadHash(payload)),
            dealerId: Value(dealerId),
            createdAt: now,
          ),
        );
    await db
        .into(db.inboxDedup)
        .insert(
          InboxDedupCompanion.insert(
            operationId: operationId,
            processedAt: now,
          ),
        );
    await db
        .into(db.syncWatermarks)
        .insertOnConflictUpdate(
          SyncWatermarksCompanion.insert(
            streamName: key,
            lastSequence: Value(baseRevision + 1),
            lastCursor: Value(deleted ? 'deleted' : null),
            updatedAt: now,
          ),
        );
  }
}
