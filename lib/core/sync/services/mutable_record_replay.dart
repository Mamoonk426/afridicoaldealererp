import 'dart:convert';

import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../identity/uuid_service.dart';
import '../models/cloud_sync_event.dart';
import '../models/sync_conflict.dart';
import 'mutable_record_sync.dart';

/// Applies full snapshots only for the small set of explicitly mutable records.
/// Financial journals, posted purchases and finalized sales never pass here.
class MutableRecordReplay {
  MutableRecordReplay(this.db);

  final AppDatabase db;

  Future<bool> apply(CloudSyncEvent event) async {
    final payload = event.payload;
    final type = payload['entity_type']?.toString().toUpperCase();
    final id = payload['entity_id']?.toString();
    final revision = (payload['revision'] as num?)?.toInt();
    if (type == null ||
        id == null ||
        revision == null ||
        revision < 1 ||
        type != event.aggregateType.toUpperCase() ||
        id != event.aggregateId) {
      throw StateError('Invalid mutable record event.');
    }
    final key = MutableRecordSync.streamName(type, id);
    final watermark = await (db.select(
      db.syncWatermarks,
    )..where((w) => w.streamName.equals(key))).getSingleOrNull();
    final pending =
        await (db.select(db.syncOutbox)..where(
              (o) =>
                  o.aggregateType.equals(type) &
                  o.aggregateId.equals(id) &
                  o.eventType.equals(MutableRecordSync.eventType) &
                  (o.status.equals('pending') |
                      o.status.equals('in_flight') |
                      o.status.equals('failed')),
            ))
            .get();
    if (pending.isNotEmpty) {
      await _recordConflict(
        event,
        type,
        id,
        'Remote edit arrived while a local edit is unacknowledged.',
      );
      return false;
    }
    if (revision <= (watermark?.lastSequence ?? 0)) return true;

    final deleted = payload['deleted'] == true;
    final record = Map<String, dynamic>.from(payload['record'] as Map? ?? {});
    try {
      if (deleted) {
        await _delete(type, id);
      } else {
        await _upsert(type, id, event.dealerId, record);
      }
    } catch (e) {
      await _recordConflict(event, type, id, e.toString());
      return false;
    }
    await db
        .into(db.syncWatermarks)
        .insertOnConflictUpdate(
          SyncWatermarksCompanion.insert(
            streamName: key,
            lastSequence: Value(revision),
            lastCursor: Value(deleted ? 'deleted' : null),
            updatedAt: DateTime.now(),
          ),
        );
    return true;
  }

  Future<void> _recordConflict(
    CloudSyncEvent event,
    String type,
    String id,
    String reason,
  ) async {
    final existing = await (db.select(
      db.syncConflicts,
    )..where((c) => c.operationId.equals(event.operationId))).getSingleOrNull();
    if (existing != null) return;
    await db
        .into(db.syncConflicts)
        .insert(
          SyncConflictsCompanion.insert(
            id: const UuidService().generate(),
            operationId: event.operationId,
            conflictType: ConflictType.mutableRecordConflict.dbValue,
            detailsJson: jsonEncode({
              'aggregate_type': type,
              'aggregate_id': id,
              'reason': reason,
            }),
            createdAt: DateTime.now(),
          ),
        );
  }

  Future<void> _delete(String type, String id) async {
    switch (type) {
      case 'PARTY':
        await (db.delete(db.parties)..where((t) => t.id.equals(id))).go();
      case 'TRUCK':
        await (db.delete(db.trucks)..where((t) => t.id.equals(id))).go();
      case 'DRIVER':
        await (db.delete(db.drivers)..where((t) => t.id.equals(id))).go();
      case 'BANK_ACCOUNT':
        await (db.delete(db.bankAccounts)..where((t) => t.id.equals(id))).go();
      case 'DRAFT_DEAL':
        final deal = await (db.select(
          db.deals,
        )..where((d) => d.id.equals(id))).getSingleOrNull();
        if (deal != null && deal.status != 'draft') {
          throw StateError('Cannot delete a posted deal.');
        }
        await (db.delete(db.sales)..where((s) => s.dealId.equals(id))).go();
        await (db.delete(db.purchases)..where((p) => p.dealId.equals(id))).go();
        await (db.delete(db.deals)..where((d) => d.id.equals(id))).go();
      default:
        throw StateError('Unsupported mutable deletion: $type');
    }
  }

  Future<void> _upsert(
    String type,
    String id,
    String dealerId,
    Map<String, dynamic> record,
  ) async {
    switch (type) {
      case 'PARTY':
        final row = Party.fromJson(record);
        if (row.id != id || row.dealerId != dealerId) {
          throw StateError('Party owner mismatch.');
        }
        await db
            .into(db.parties)
            .insertOnConflictUpdate(row.toCompanion(false));
      case 'TRUCK':
        final row = Truck.fromJson(record);
        if (row.id != id) throw StateError('Truck ID mismatch.');
        await db.into(db.trucks).insertOnConflictUpdate(row.toCompanion(false));
      case 'DRIVER':
        final row = Driver.fromJson(record);
        if (row.id != id) throw StateError('Driver ID mismatch.');
        await db
            .into(db.drivers)
            .insertOnConflictUpdate(row.toCompanion(false));
      case 'BANK_ACCOUNT':
        final row = BankAccount.fromJson(record);
        if (row.id != id || row.dealerId != dealerId) {
          throw StateError('Account owner mismatch.');
        }
        await db
            .into(db.bankAccounts)
            .insertOnConflictUpdate(row.toCompanion(false));
      case 'DEALER_PROFILE':
        final row = DealerProfile.fromJson(record);
        if (row.id != id || row.id != dealerId) {
          throw StateError('Profile owner mismatch.');
        }
        await db
            .into(db.dealerProfiles)
            .insertOnConflictUpdate(row.toCompanion(false));
      case 'DRAFT_DEAL':
        final deal = Deal.fromJson(
          Map<String, dynamic>.from(record['deal'] as Map),
        );
        if (deal.id != id ||
            deal.dealerId != dealerId ||
            deal.status != 'draft') {
          throw StateError('Draft deal identity or status mismatch.');
        }
        final local = await (db.select(
          db.deals,
        )..where((d) => d.id.equals(id))).getSingleOrNull();
        if (local != null && local.status != 'draft') {
          throw StateError('Cannot overwrite a posted deal with a draft.');
        }
        await db.into(db.deals).insertOnConflictUpdate(deal.toCompanion(false));
        final purchaseJson = record['purchase'];
        if (purchaseJson == null) {
          await (db.delete(
            db.purchases,
          )..where((p) => p.dealId.equals(id))).go();
        } else {
          final purchase = Purchase.fromJson(
            Map<String, dynamic>.from(purchaseJson as Map),
          );
          if (purchase.dealId != id || purchase.status != 'draft') {
            throw StateError('Invalid draft purchase.');
          }
          await db
              .into(db.purchases)
              .insertOnConflictUpdate(purchase.toCompanion(false));
        }
        final saleJson = record['sale'];
        if (saleJson == null) {
          await (db.delete(db.sales)..where((s) => s.dealId.equals(id))).go();
        } else {
          final sale = Sale.fromJson(
            Map<String, dynamic>.from(saleJson as Map),
          );
          if (sale.dealId != id || sale.status != 'draft') {
            throw StateError('Invalid draft sale.');
          }
          await db
              .into(db.sales)
              .insertOnConflictUpdate(sale.toCompanion(false));
        }
      default:
        throw StateError('Unsupported mutable record: $type');
    }
  }
}
