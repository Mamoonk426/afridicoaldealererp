import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../database/app_database.dart';
import '../../identity/uuid_service.dart';
import '../models/cloud_sync_event.dart';
import '../models/sync_conflict.dart';

/// Result of evaluating an incoming financial mutation against existing posted state (CT-081).
enum FinancialConflictStatus { noConflict, idempotentMatch, divergentConflict }

/// Evaluation result for financial mutations.
@immutable
class FinancialConflictEvaluation {
  const FinancialConflictEvaluation.noConflict()
    : status = FinancialConflictStatus.noConflict,
      conflictId = null,
      divergenceReason = null;

  const FinancialConflictEvaluation.idempotentMatch()
    : status = FinancialConflictStatus.idempotentMatch,
      conflictId = null,
      divergenceReason = null;

  const FinancialConflictEvaluation.divergentConflict({
    required this.conflictId,
    required this.divergenceReason,
  }) : status = FinancialConflictStatus.divergentConflict;

  final FinancialConflictStatus status;
  final String? conflictId;
  final String? divergenceReason;

  bool get hasConflict => status == FinancialConflictStatus.divergentConflict;
}

/// Result of evaluating metadata field-level revisions.
enum MetadataRevisionResult { apply, ignoreStale }

/// Enforces the strict conflict policy: No Financial LWW and safe monotonic metadata revisions (CT-081 / SEC-FIN-04).
class SyncConflictPolicy {
  SyncConflictPolicy({required this.db, UuidService? uuidService})
    : _uuid = uuidService ?? const UuidService();

  final AppDatabase db;
  final UuidService _uuid;

  /// Evaluates an incoming sync event against local posted financial records.
  ///
  /// Invariants:
  /// - Posted financial records are strictly IMMUTABLE.
  /// - Incoming divergent values are flagged as conflicts in `sync_conflicts` table.
  /// - Never applies Last-Write-Wins or overwrites posted balances (SEC-FIN-04).
  Future<FinancialConflictEvaluation> evaluateFinancialMutation(
    CloudSyncEvent event,
  ) async {
    final payload = event.payload;
    final type = event.aggregateType.toUpperCase();

    if (event.eventType == 'FINANCIAL_REVERSAL_POSTED' ||
        event.eventType == 'FINANCIAL_REVERSAL_REISSUED') {
      return const FinancialConflictEvaluation.noConflict();
    }

    // 1. Payment Voucher conflict evaluation
    if (type == 'PAYMENT_VOUCHER' ||
        event.eventType == 'PAYMENT_RECEIVED' ||
        event.eventType == 'PAYMENT_MADE') {
      final voucherId = payload['voucher_id']?.toString() ?? event.aggregateId;
      final existingVoucher = await (db.select(
        db.paymentVouchers,
      )..where((tbl) => tbl.id.equals(voucherId))).getSingleOrNull();

      if (existingVoucher != null) {
        final incomingAmount = (payload['amount_paisa'] as num?)?.toInt();
        final incomingAccount = payload['account_id']?.toString();
        final incomingParty = payload['party_id']?.toString();

        // Check for divergent financial fields
        final isDivergent =
            (incomingAmount != null &&
                incomingAmount != existingVoucher.amountPaisa) ||
            (incomingAccount != null &&
                incomingAccount.toLowerCase() !=
                    existingVoucher.accountId.toLowerCase()) ||
            (incomingParty != null &&
                incomingParty.toLowerCase() !=
                    existingVoucher.partyId?.toLowerCase());

        if (isDivergent) {
          final conflictId = _uuid.generate();
          final details = {
            'aggregate_type': 'PAYMENT_VOUCHER',
            'aggregate_id': voucherId,
            'existing': {
              'amount_paisa': existingVoucher.amountPaisa,
              'account_id': existingVoucher.accountId,
              'party_id': existingVoucher.partyId,
            },
            'incoming': {
              'amount_paisa': incomingAmount,
              'account_id': incomingAccount,
              'party_id': incomingParty,
            },
            'reason': 'Divergent financial mutation on posted payment voucher. No Last-Write-Wins permitted.',
          };

          await db
              .into(db.syncConflicts)
              .insert(
                SyncConflictsCompanion.insert(
                  id: conflictId,
                  operationId: event.operationId.toLowerCase(),
                  conflictType: ConflictType.postedFinancialDivergence.dbValue,
                  detailsJson: jsonEncode(details),
                  createdAt: DateTime.now(),
                ),
              );

          return FinancialConflictEvaluation.divergentConflict(
            conflictId: conflictId,
            divergenceReason:
                'Divergent financial values on existing payment voucher $voucherId',
          );
        }

        return const FinancialConflictEvaluation.idempotentMatch();
      }
    }

    // 2. Finalized Sale conflict evaluation
    if (type == 'DEAL_SALE' ||
        event.eventType == 'DEAL_SALE_FINALIZED' ||
        event.eventType == 'SALE_FINALIZED') {
      final saleId = payload['sale_id']?.toString() ?? event.aggregateId;
      final existingSale = await (db.select(
        db.sales,
      )..where((tbl) => tbl.id.equals(saleId))).getSingleOrNull();

      if (existingSale != null && existingSale.status == 'finalized') {
        final incomingAmount =
            (payload['total_amount_paisa'] as num?)?.toInt() ??
            (payload['amount_paisa'] as num?)?.toInt();
        final incomingWeight = (payload['sold_weight_kg'] as num?)?.toInt();
        final incomingCustomer =
            payload['customer_party_id']?.toString() ??
            payload['customer_id']?.toString();

        final isDivergent =
            (incomingAmount != null &&
                incomingAmount != existingSale.totalAmountPaisa) ||
            (incomingWeight != null &&
                incomingWeight != existingSale.soldWeightKg) ||
            (incomingCustomer != null &&
                incomingCustomer.toLowerCase() !=
                    existingSale.customerPartyId.toLowerCase());

        if (isDivergent) {
          final conflictId = _uuid.generate();
          final details = {
            'aggregate_type': 'DEAL_SALE',
            'aggregate_id': saleId,
            'existing': {
              'total_amount_paisa': existingSale.totalAmountPaisa,
              'sold_weight_kg': existingSale.soldWeightKg,
              'customer_party_id': existingSale.customerPartyId,
            },
            'incoming': {
              'total_amount_paisa': incomingAmount,
              'sold_weight_kg': incomingWeight,
              'customer_party_id': incomingCustomer,
            },
            'reason': 'Divergent financial mutation on finalized deal sale. No Last-Write-Wins permitted.',
          };

          await db
              .into(db.syncConflicts)
              .insert(
                SyncConflictsCompanion.insert(
                  id: conflictId,
                  operationId: event.operationId.toLowerCase(),
                  conflictType: ConflictType.postedFinancialDivergence.dbValue,
                  detailsJson: jsonEncode(details),
                  createdAt: DateTime.now(),
                ),
              );

          return FinancialConflictEvaluation.divergentConflict(
            conflictId: conflictId,
            divergenceReason:
                'Divergent financial values on finalized deal sale $saleId',
          );
        }

        return const FinancialConflictEvaluation.idempotentMatch();
      }
    }

    // 3. Confirmed Purchase conflict evaluation
    if (type == 'DEAL_PURCHASE' ||
        event.eventType == 'PURCHASE_CONFIRMED' ||
        event.eventType == 'DEAL_PURCHASE_CONFIRMED') {
      final dealId = payload['deal_id']?.toString() ?? event.aggregateId;
      final existingPurchase = await (db.select(
        db.purchases,
      )..where((tbl) => tbl.dealId.equals(dealId))).getSingleOrNull();

      if (existingPurchase != null && existingPurchase.status == 'posted') {
        final incomingAmount =
            (payload['total_amount_paisa'] as num?)?.toInt() ??
            (payload['amount_paisa'] as num?)?.toInt();
        final incomingWeight = (payload['purchased_weight_kg'] as num?)
            ?.toInt();
        final incomingSupplier =
            payload['supplier_party_id']?.toString() ??
            payload['supplier_id']?.toString();

        final isDivergent =
            (incomingAmount != null &&
                incomingAmount != existingPurchase.totalAmountPaisa) ||
            (incomingWeight != null &&
                incomingWeight != existingPurchase.purchasedWeightKg) ||
            (incomingSupplier != null &&
                incomingSupplier.toLowerCase() !=
                    existingPurchase.supplierPartyId.toLowerCase());

        if (isDivergent) {
          final conflictId = _uuid.generate();
          final details = {
            'aggregate_type': 'DEAL_PURCHASE',
            'aggregate_id': dealId,
            'existing': {
              'total_amount_paisa': existingPurchase.totalAmountPaisa,
              'purchased_weight_kg': existingPurchase.purchasedWeightKg,
              'supplier_party_id': existingPurchase.supplierPartyId,
            },
            'incoming': {
              'total_amount_paisa': incomingAmount,
              'purchased_weight_kg': incomingWeight,
              'supplier_party_id': incomingSupplier,
            },
            'reason': 'Divergent financial mutation on posted deal purchase. No Last-Write-Wins permitted.',
          };

          await db
              .into(db.syncConflicts)
              .insert(
                SyncConflictsCompanion.insert(
                  id: conflictId,
                  operationId: event.operationId.toLowerCase(),
                  conflictType: ConflictType.postedFinancialDivergence.dbValue,
                  detailsJson: jsonEncode(details),
                  createdAt: DateTime.now(),
                ),
              );

          return FinancialConflictEvaluation.divergentConflict(
            conflictId: conflictId,
            divergenceReason:
                'Divergent financial values on posted deal purchase $dealId',
          );
        }

        return const FinancialConflictEvaluation.idempotentMatch();
      }
    }

    return const FinancialConflictEvaluation.noConflict();
  }

  /// Field-level monotonic revision rule for safe mutable non-financial metadata only.
  ///
  /// Invariants:
  /// - Applied ONLY if incoming revision is strictly greater than local revision.
  /// - Stale or equal revisions are discarded without error.
  MetadataRevisionResult evaluateMetadataRevision({
    required int localRevision,
    required int incomingRevision,
  }) {
    if (incomingRevision > localRevision) {
      return MetadataRevisionResult.apply;
    }
    return MetadataRevisionResult.ignoreStale;
  }
}
