import 'dart:convert';
import 'dart:developer' as developer;

import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../identity/uuid_service.dart';
import '../../security/security_log_sanitizer.dart';
import '../models/cloud_sync_event.dart';
import 'correction_history_outbox.dart';

/// Result of checking parent dependencies for a sync event (CT-081).
class DependencyCheckResult {
  const DependencyCheckResult.satisfied()
    : isSatisfied = true,
      missingAggregateType = null,
      missingAggregateId = null;

  const DependencyCheckResult.missingParent({
    required this.missingAggregateType,
    required this.missingAggregateId,
  }) : isSatisfied = false;

  final bool isSatisfied;
  final String? missingAggregateType;
  final String? missingAggregateId;
}

/// Service managing causal dependency ordering and parent-child requeuing (CT-081 / Architecture §7).
///
/// Invariants:
/// - Child events referencing missing parents are requeued until the parent aggregate arrives.
/// - Prevents orphan records and foreign key constraint violations across asynchronous device sync.
class DependencyOrderingService {
  DependencyOrderingService({required this.db, UuidService? uuidService})
    : _uuid = uuidService ?? const UuidService();

  final AppDatabase db;
  final UuidService _uuid;

  /// Verifies that all parent aggregates referenced in the event exist locally in SQLite.
  Future<DependencyCheckResult> checkDependencies(CloudSyncEvent event) async {
    final payload = event.payload;
    final priorReversals = payload['prior_sale_reversal_operation_ids'];
    if (priorReversals is List) {
      for (final operationId in priorReversals) {
        final id = operationId.toString().toLowerCase();
        final reversal =
            await (db.select(db.journalEntries)..where(
                  (row) =>
                      row.operationId.equals(id) &
                      row.reversalOfEntryId.isNotNull(),
                ))
                .getSingleOrNull();
        if (reversal == null) {
          return DependencyCheckResult.missingParent(
            missingAggregateType: 'OPERATION',
            missingAggregateId: id,
          );
        }
      }
    }
    if (event.eventType == CorrectionHistoryOutbox.eventType) {
      final correctionId = payload['correction_id']?.toString();
      if (correctionId == null || correctionId.isEmpty) {
        throw StateError(
          'Correction history event is missing its correction ID.',
        );
      }
      final previousCorrection = payload['previous_correction_id']?.toString();
      if (previousCorrection != null && previousCorrection.isNotEmpty) {
        final parent = await (db.select(
          db.transactionCorrections,
        )..where((row) => row.id.equals(previousCorrection))).getSingleOrNull();
        if (parent == null) {
          return DependencyCheckResult.missingParent(
            missingAggregateType: 'CORRECTION',
            missingAggregateId: previousCorrection,
          );
        }
      }
      for (final key in const [
        'original_operation_id',
        'reversal_operation_id',
        'replacement_operation_id',
      ]) {
        final raw = payload[key]?.toString();
        if (raw == null || raw.isEmpty) {
          if (key == 'replacement_operation_id') continue;
          throw StateError('Correction history event is missing $key.');
        }
        final operationId = raw.toLowerCase();
        final journal =
            await (db.select(db.journalEntries)
                  ..where((row) => row.operationId.equals(operationId)))
                .getSingleOrNull();
        if (journal == null) {
          return DependencyCheckResult.missingParent(
            missingAggregateType: 'OPERATION',
            missingAggregateId: operationId,
          );
        }
      }
    }

    final previous = payload['previous_reversal_operation_id']?.toString();
    if (previous != null && previous.isNotEmpty) {
      final parent =
          await (db.select(
                db.journalEntries,
              )..where((row) => row.operationId.equals(previous.toLowerCase())))
              .getSingleOrNull();
      if (parent == null) {
        return DependencyCheckResult.missingParent(
          missingAggregateType: 'OPERATION',
          missingAggregateId: previous.toLowerCase(),
        );
      }
    }

    if (event.eventType == 'EXPENSE_LINES_SNAPSHOT') {
      final voucherId = payload['voucher_id']?.toString();
      if (voucherId == null || voucherId.isEmpty) {
        throw StateError('Expense detail event is missing voucher UUID.');
      }
      final voucher = await (db.select(
        db.expenseVouchers,
      )..where((v) => v.id.equals(voucherId))).getSingleOrNull();
      if (voucher == null) {
        return DependencyCheckResult.missingParent(
          missingAggregateType: 'EXPENSE_VOUCHER',
          missingAggregateId: voucherId,
        );
      }
    }

    // 1. Deal dependency check (for child events targeting a parent deal)
    final aggregateType = event.aggregateType.toUpperCase();
    if (event.eventType == 'deal.shortage_approved') {
      final deliveryId = payload['deliveryId']?.toString();
      if (deliveryId == null || deliveryId.isEmpty) {
        throw StateError('Shortage approval is missing its delivery UUID.');
      }
      final delivery = await (db.select(
        db.deliveries,
      )..where((d) => d.id.equals(deliveryId))).getSingleOrNull();
      if (delivery == null) {
        return DependencyCheckResult.missingParent(
          missingAggregateType: 'DELIVERY',
          missingAggregateId: deliveryId,
        );
      }
    }
    if (aggregateType == 'DEAL' &&
        event.eventType != 'PURCHASE_CONFIRMED' &&
        event.eventType != 'DEAL_PURCHASE_CONFIRMED' &&
        event.eventType != 'OPENING_BALANCE_INVENTORY') {
      final dealId =
          payload['deal_id']?.toString() ??
          payload['dealId']?.toString() ??
          event.aggregateId;
      final dealExists = await (db.select(
        db.deals,
      )..where((tbl) => tbl.id.equals(dealId))).getSingleOrNull();
      if (dealExists == null) {
        return DependencyCheckResult.missingParent(
          missingAggregateType: 'DEAL',
          missingAggregateId: dealId,
        );
      }
    }
    if (aggregateType != 'DEAL') {
      final dealId = payload['deal_id']?.toString();
      if (dealId != null && dealId.isNotEmpty && dealId != event.aggregateId) {
        final dealExists = await (db.select(
          db.deals,
        )..where((tbl) => tbl.id.equals(dealId))).getSingleOrNull();
        if (dealExists == null) {
          return DependencyCheckResult.missingParent(
            missingAggregateType: 'DEAL',
            missingAggregateId: dealId,
          );
        }
      }
    }

    // 2. Party dependency check
    if (aggregateType != 'PARTY') {
      final partyId =
          payload['party_id']?.toString() ??
          payload['supplier_id']?.toString() ??
          payload['customer_id']?.toString();
      if (partyId != null &&
          partyId.isNotEmpty &&
          partyId != event.aggregateId) {
        final partyExists = await (db.select(
          db.parties,
        )..where((tbl) => tbl.id.equals(partyId))).getSingleOrNull();
        if (partyExists == null) {
          return DependencyCheckResult.missingParent(
            missingAggregateType: 'PARTY',
            missingAggregateId: partyId,
          );
        }
      }
    }

    // 3. Bank Account dependency check
    if (aggregateType != 'BANK_ACCOUNT' && aggregateType != 'ACCOUNT') {
      final accountId = payload['account_id']?.toString();
      if (accountId != null &&
          accountId.isNotEmpty &&
          accountId != event.aggregateId) {
        final accountExists = await (db.select(
          db.bankAccounts,
        )..where((tbl) => tbl.id.equals(accountId))).getSingleOrNull();
        if (accountExists == null) {
          return DependencyCheckResult.missingParent(
            missingAggregateType: 'ACCOUNT',
            missingAggregateId: accountId,
          );
        }
      }
    }

    // 4. Reversal target journal check
    final reversalTarget = event.journalEntry?.reversalOfEntryId;
    if (reversalTarget != null && reversalTarget.isNotEmpty) {
      final journalExists = await (db.select(
        db.journalEntries,
      )..where((tbl) => tbl.id.equals(reversalTarget))).getSingleOrNull();
      if (journalExists == null) {
        return DependencyCheckResult.missingParent(
          missingAggregateType: 'JOURNAL_ENTRY',
          missingAggregateId: reversalTarget,
        );
      }
    }

    return const DependencyCheckResult.satisfied();
  }

  /// Requeues an event that cannot be applied yet due to a missing parent.
  Future<void> requeueEvent(
    CloudSyncEvent event, {
    required String missingType,
    required String missingId,
  }) async {
    final eventJson = jsonEncode({
      'id': event.id,
      'operation_id': event.operationId,
      'dealer_id': event.dealerId,
      'aggregate_type': event.aggregateType,
      'aggregate_id': event.aggregateId,
      'event_type': event.eventType,
      'payload': event.payload,
      'created_at': event.createdAt.toIso8601String(),
      'cursor': event.cursor,
      'journal_entry': event.journalEntry?.toJson(),
    });

    final operationId = event.operationId.toLowerCase();
    final existing = await (db.select(
      db.syncDependencyQueue,
    )..where((tbl) => tbl.operationId.equals(operationId))).getSingleOrNull();
    if (existing != null) {
      await (db.update(
        db.syncDependencyQueue,
      )..where((tbl) => tbl.operationId.equals(operationId))).write(
        SyncDependencyQueueCompanion(
          missingAggregateType: Value(missingType),
          missingAggregateId: Value(missingId),
          eventJson: Value(eventJson),
          createdAt: Value(DateTime.now()),
        ),
      );
      return;
    }
    await db
        .into(db.syncDependencyQueue)
        .insert(
          SyncDependencyQueueCompanion.insert(
            id: _uuid.generate(),
            operationId: operationId,
            missingAggregateType: missingType,
            missingAggregateId: missingId,
            eventJson: eventJson,
            createdAt: DateTime.now(),
          ),
        );
  }

  /// Fetches all queued events that were waiting on a parent aggregate that has now arrived.
  Future<List<CloudSyncEvent>> getPendingEventsForParent(
    String aggregateType,
    String aggregateId,
  ) async {
    final rows =
        await (db.select(db.syncDependencyQueue)..where(
              (tbl) =>
                  tbl.missingAggregateType.equals(aggregateType) &
                  tbl.missingAggregateId.equals(aggregateId),
            ))
            .get();

    final result = <CloudSyncEvent>[];
    for (final r in rows) {
      try {
        final map = jsonDecode(r.eventJson) as Map<String, dynamic>;
        result.add(CloudSyncEvent.fromJson(map));
      } catch (e, st) {
        developer.log(
          SecurityLogSanitizer.sanitize(
            'Skipping malformed dependency queue entry ${r.operationId}: $e',
          ),
          name: 'DependencyOrderingService',
          error: SecurityLogSanitizer.sanitize('$e'),
          stackTrace: st,
        );
      }
    }
    return result;
  }

  /// Removes an event from the dependency queue once it has been resolved.
  Future<void> removeResolvedEvent(String operationId) async {
    await (db.delete(
      db.syncDependencyQueue,
    )..where((tbl) => tbl.operationId.equals(operationId.toLowerCase()))).go();
  }
}
