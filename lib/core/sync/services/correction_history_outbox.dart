import 'dart:convert';

import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../identity/uuid_service.dart';
import '../models/payload_hash.dart';

class CorrectionHistoryOutbox {
  CorrectionHistoryOutbox({required this.db, UuidService? uuidService})
    : _uuid = uuidService ?? const UuidService();

  final AppDatabase db;
  final UuidService _uuid;

  static const String eventType = 'TRANSACTION_CORRECTION_RECORDED';
  static const String aggregateType = 'transaction_correction';
  static const String aggregateTypeUpper = 'TRANSACTION_CORRECTION';

  String operationIdFor(TransactionCorrection row, {String? dealerId}) {
    final scope = (dealerId ?? row.dealerId ?? '').toLowerCase();
    return _uuid
        .generateDeterministicOperationId(
          'transaction-correction:$scope:${row.id}',
        )
        .value
        .toLowerCase();
  }

  Map<String, dynamic> payloadFor(
    TransactionCorrection row, {
    String? dealerId,
  }) {
    final effectiveDealerId = dealerId ?? row.dealerId;
    return {
      'correction_id': row.id,
      if (effectiveDealerId != null && effectiveDealerId.isNotEmpty)
        'dealer_id': effectiveDealerId,
      'transaction_type': row.transactionType,
      'original_transaction_id': row.originalTransactionId,
      'original_operation_id': row.originalOperationId,
      'original_journal_entry_id': row.originalJournalEntryId,
      'reversal_journal_entry_id': row.reversalJournalEntryId,
      'reversal_operation_id': row.reversalOperationId,
      'replacement_transaction_id': row.replacementTransactionId,
      'replacement_operation_id': row.replacementOperationId,
      'replacement_journal_entry_id': row.replacementJournalEntryId,
      'related_deal_id': row.relatedDealId,
      'replacement_deal_id': row.replacementDealId,
      'reason': row.reason,
      'posting_date': row.postingDate,
      'status': row.status,
      'previous_correction_id': row.previousCorrectionId,
      'replacement_summary_json': row.replacementSummaryJson,
      'created_at': row.createdAt.toUtc().toIso8601String(),
    };
  }

  Future<void> enqueue(TransactionCorrection row, {String? dealerId}) async {
    final operationId = operationIdFor(row, dealerId: dealerId);
    final existing =
        await (db.select(db.syncOutbox)..where(
              (outbox) =>
                  outbox.operationId.equals(operationId) |
                  (outbox.aggregateId.equals(row.id) &
                      outbox.eventType.equals(eventType)),
            ))
            .getSingleOrNull();
    if (existing != null) return;

    final payload = payloadFor(row, dealerId: dealerId);
    final now = DateTime.now();
    await db
        .into(db.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            id: _uuid.generate(),
            operationId: operationId,
            aggregateType: aggregateType,
            aggregateId: row.id,
            eventType: eventType,
            payloadJson: jsonEncode(payload),
            payloadHash: Value(computePayloadHash(payload)),
            dealerId: Value(dealerId ?? row.dealerId),
            status: const Value('pending'),
            createdAt: row.createdAt,
          ),
        );
    await db
        .into(db.inboxDedup)
        .insert(
          InboxDedupCompanion.insert(
            operationId: operationId,
            processedAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> trackReplayed(
    TransactionCorrection row, {
    required String operationId,
    required Map<String, dynamic> payload,
    required String dealerId,
    required DateTime syncedAt,
  }) async {
    final normalizedOperationId = operationId.toLowerCase();
    final existing =
        await (db.select(db.syncOutbox)..where(
              (outbox) =>
                  outbox.operationId.equals(normalizedOperationId) |
                  (outbox.aggregateId.equals(row.id) &
                      outbox.eventType.equals(eventType)),
            ))
            .getSingleOrNull();
    if (existing != null) return;
    await db
        .into(db.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            id: _uuid.generate(),
            operationId: normalizedOperationId,
            aggregateType: aggregateType,
            aggregateId: row.id,
            eventType: eventType,
            payloadJson: jsonEncode(payload),
            payloadHash: Value(computePayloadHash(payload)),
            dealerId: Value(dealerId),
            status: const Value('synced'),
            remoteCommitId: Value(normalizedOperationId),
            syncedAt: Value(syncedAt),
            createdAt: row.createdAt,
          ),
        );
  }

  Future<int> enqueueMissingForDealer(String dealerId) async {
    final rows =
        await (db.select(db.transactionCorrections)
              ..where(
                (row) => row.dealerId.equals(dealerId) | row.dealerId.isNull(),
              )
              ..orderBy([
                (row) => OrderingTerm.asc(row.createdAt),
                (row) => OrderingTerm.asc(row.id),
              ]))
            .get();
    var queued = 0;
    for (final row in rows) {
      final effectiveDealerId = row.dealerId ?? dealerId;
      if (row.dealerId == null) {
        await (db.update(
          db.transactionCorrections,
        )..where((item) => item.id.equals(row.id))).write(
          TransactionCorrectionsCompanion(dealerId: Value(effectiveDealerId)),
        );
      }
      final effectiveRow = row.dealerId == null
          ? row.copyWith(dealerId: Value(effectiveDealerId))
          : row;
      final operationId = operationIdFor(effectiveRow);
      final existing =
          await (db.select(db.syncOutbox)..where(
                (outbox) =>
                    outbox.operationId.equals(operationId) |
                    (outbox.aggregateId.equals(effectiveRow.id) &
                        outbox.eventType.equals(eventType)),
              ))
              .getSingleOrNull();
      if (existing != null) continue;
      await enqueue(effectiveRow, dealerId: effectiveDealerId);
      queued++;
    }
    return queued;
  }
}
