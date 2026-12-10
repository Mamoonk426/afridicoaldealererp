import 'dart:convert';

import 'package:drift/drift.dart' as drift;

import '../../../core/database/app_database.dart';
import '../../../core/identity/uuid_service.dart';
import '../models/backup_package.dart';
import '../models/restore_reconciliation_models.dart';

/// Service responsible for coordinating server version/watermarks and reconciling
/// unpushed local changes during and after database restore (CT-088 / Architecture §7, §11).
///
/// Invariants:
/// - Acceptance: "Older restore cannot silently overwrite or duplicate newer remote/device events."
/// - Pre-restore pending outbox operations are never silently discarded; they are re-queued if compatible or recorded in sync_conflicts.
/// - Seeds inbox_dedup with all restored operation UUIDs to prevent duplicate posting during subsequent cloud pulls.
/// - Coordinates pull watermarks so subsequent sync pulls all newer remote events without skipping history.
/// - Enforces device sequence high-water marks so deal numbers never regress or collide across installations.
class RestoreReconciliationService {
  const RestoreReconciliationService({
    required this.database,
    this.uuidService = const UuidService(),
  });

  final AppDatabase database;
  final UuidService uuidService;

  /// Captures the pre-restore sync state (unpushed outbox events, active watermarks, device sequences).
  Future<PreRestoreSyncState> capturePreRestoreState() async {
    // 1. Capture pending / failed / in-flight outbox events
    final unpushed =
        await (database.select(database.syncOutbox)
              ..where((t) => t.status.isIn(['pending', 'failed', 'in_flight']))
              ..orderBy([(t) => drift.OrderingTerm.asc(t.createdAt)]))
            .get();

    // 2. Capture active pull watermark
    final pullWatermark = await (database.select(
      database.syncWatermarks,
    )..where((t) => t.streamName.equals('cloud_pull'))).getSingleOrNull();

    // 3. Capture max deal sequences per device prefix
    final devices = await database.select(database.devices).get();
    final maxSequences = <String, int>{};

    for (final dev in devices) {
      maxSequences[dev.devicePrefix] = dev.nextDealSeq;
    }

    // Also inspect deals table for existing deal sequence numbers
    final deals = await database.select(database.deals).get();
    for (final deal in deals) {
      final prefix = deal.devicePrefix;
      final seq = deal.localSequence;
      final currentMax = maxSequences[prefix] ?? 1;
      if (seq >= currentMax) {
        maxSequences[prefix] = seq + 1;
      }
    }

    // 4. Capture financial records & vouchers linked to unpushed operations (CT-088)
    final opIds = unpushed.map((e) => e.operationId.toLowerCase()).toSet();
    final unpushedJournals = <JournalEntry>[];
    final unpushedLines = <JournalLine>[];
    final unpushedPayments = <PaymentVoucher>[];
    final unpushedExpenses = <ExpenseVoucher>[];
    final unpushedExpLines = <ExpenseLine>[];
    final unpushedDrawings = <OwnerDrawing>[];

    if (opIds.isNotEmpty) {
      final allJournals = await (database.select(
        database.journalEntries,
      )..where((t) => t.operationId.isIn(opIds))).get();
      unpushedJournals.addAll(allJournals);

      final entryIds = allJournals.map((j) => j.id).toSet();
      if (entryIds.isNotEmpty) {
        final lines = await (database.select(
          database.journalLines,
        )..where((t) => t.entryId.isIn(entryIds))).get();
        unpushedLines.addAll(lines);
      }

      final payments = await (database.select(
        database.paymentVouchers,
      )..where((t) => t.operationId.isIn(opIds))).get();
      unpushedPayments.addAll(payments);

      final expenses = await (database.select(
        database.expenseVouchers,
      )..where((t) => t.operationId.isIn(opIds))).get();
      unpushedExpenses.addAll(expenses);

      final expIds = expenses.map((e) => e.id).toSet();
      if (expIds.isNotEmpty) {
        final expLines = await (database.select(
          database.expenseLines,
        )..where((t) => t.expenseVoucherId.isIn(expIds))).get();
        unpushedExpLines.addAll(expLines);
      }

      final drawings = await (database.select(
        database.ownerDrawings,
      )..where((t) => t.operationId.isIn(opIds))).get();
      unpushedDrawings.addAll(drawings);
    }

    return PreRestoreSyncState(
      unpushedOutboxEvents: unpushed,
      currentPullWatermark: pullWatermark,
      maxDeviceSequences: maxSequences,
      capturedAt: DateTime.now().toUtc(),
      unpushedJournalEntries: unpushedJournals,
      unpushedJournalLines: unpushedLines,
      unpushedPaymentVouchers: unpushedPayments,
      unpushedExpenseVouchers: unpushedExpenses,
      unpushedExpenseLines: unpushedExpLines,
      unpushedOwnerDrawings: unpushedDrawings,
    );
  }

  /// Coordinates post-restore invariants inside or immediately following the restore transaction:
  /// - Seeds inbox_dedup with all restored operation IDs to prevent duplicate posting.
  /// - Coordinates sync_watermarks for cloud_pull and cloud_push.
  /// - Advances device nextDealSeq to prevent deal number reuse or regression.
  Future<int> coordinatePostRestoreInvariants({
    required PreRestoreSyncState preState,
    required BackupPackage package,
  }) async {
    final payload = package.payload;
    final manifest = package.manifest;

    // 1. Collect all operation IDs in restored package
    final opIds = <String>{};

    for (final je in payload.journalEntries) {
      final op =
          je['operationId']?.toString() ?? je['operation_id']?.toString();
      if (op != null && op.isNotEmpty) opIds.add(op.toLowerCase());
    }
    for (final pv in payload.paymentVouchers) {
      final op =
          pv['operationId']?.toString() ?? pv['operation_id']?.toString();
      if (op != null && op.isNotEmpty) opIds.add(op.toLowerCase());
    }
    for (final ev in payload.expenseVouchers) {
      final op =
          ev['operationId']?.toString() ?? ev['operation_id']?.toString();
      if (op != null && op.isNotEmpty) opIds.add(op.toLowerCase());
    }
    for (final od in payload.ownerDrawings) {
      final op =
          od['operationId']?.toString() ?? od['operation_id']?.toString();
      if (op != null && op.isNotEmpty) opIds.add(op.toLowerCase());
    }

    // 2. Seed inbox_dedup table
    final processedAt = manifest.exportedAt;
    for (final opId in opIds) {
      await database.customStatement(
        'INSERT OR REPLACE INTO inbox_dedup (operation_id, processed_at) VALUES (?, ?);',
        [opId, processedAt.millisecondsSinceEpoch ~/ 1000],
      );
    }

    // 3. Coordinate cloud_pull watermark:
    // Reset the pull watermark cursor to null (or initial cursor) so subsequent pull starts
    // from the beginning / backup point and fetches all events created after the backup.
    // Because inbox_dedup is seeded, any event already present in the restored backup is skipped.
    await database.customStatement(
      'INSERT OR REPLACE INTO sync_watermarks (stream_name, last_ack_operation_id, last_cursor, last_sequence, updated_at) '
      'VALUES (?, ?, ?, ?, ?);',
      [
        'cloud_pull',
        null,
        null,
        0,
        DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000,
      ],
    );

    await database.customStatement(
      'INSERT OR REPLACE INTO sync_watermarks (stream_name, last_ack_operation_id, last_cursor, last_sequence, updated_at) '
      'VALUES (?, ?, ?, ?, ?);',
      [
        'cloud_push',
        null,
        null,
        0,
        DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000,
      ],
    );

    // 4. Enforce Device Sequence High-Water Mark:
    // nextDealSeq must never be lower than the pre-restore sequence for any device.
    final currentDevices = await database.select(database.devices).get();
    for (final dev in currentDevices) {
      final preMax = preState.maxDeviceSequences[dev.devicePrefix];
      if (preMax != null && preMax > dev.nextDealSeq) {
        await (database.update(database.devices)
              ..where((tbl) => tbl.id.equals(dev.id)))
            .write(DevicesCompanion(nextDealSeq: drift.Value(preMax)));
      }
    }

    return opIds.length;
  }

  /// Reconciles unpushed local outbox operations preserved before the restore (CT-088).
  ///
  /// For each unpushed operation:
  /// - If already in restored payload: marked [ReconciledOperationStatus.alreadyRestored].
  /// - If already acknowledged on remote server: marked [ReconciledOperationStatus.alreadySynced].
  /// - If valid and dependencies exist in restored database: re-enqueued to sync_outbox as 'pending'.
  /// - If references are broken or missing: recorded in sync_conflicts for user audit (no silent loss).
  Future<RestoreReconciliationReport> reconcileUnpushedOperations({
    required PreRestoreSyncState preState,
    required BackupPackage package,
    Set<String> remotelyAcknowledgedOpIds = const {},
  }) async {
    final unpushed = preState.unpushedOutboxEvents;
    final payload = package.payload;

    // Collect all restored operation IDs for fast membership testing
    final restoredOpIds = <String>{};
    for (final je in payload.journalEntries) {
      final op =
          je['operationId']?.toString() ?? je['operation_id']?.toString();
      if (op != null) restoredOpIds.add(op.toLowerCase());
    }
    for (final pv in payload.paymentVouchers) {
      final op =
          pv['operationId']?.toString() ?? pv['operation_id']?.toString();
      if (op != null) restoredOpIds.add(op.toLowerCase());
    }

    // Collect existing parties, bank accounts, and deals in restored SQLite
    final activeParties = (await database.select(database.parties).get())
        .map((p) => p.id.toLowerCase())
        .toSet();
    final activeAccounts = (await database.select(database.bankAccounts).get())
        .map((a) => a.id.toLowerCase())
        .toSet();
    final activeDeals = (await database.select(database.deals).get())
        .map((d) => d.id.toLowerCase())
        .toSet();

    final details = <ReconciledOperationDetail>[];
    int requeued = 0;
    int alreadySynced = 0;
    int alreadyRestored = 0;
    int conflicted = 0;

    for (final op in unpushed) {
      final opId = op.operationId.toLowerCase();

      // 1. Check if already present in restored backup
      if (restoredOpIds.contains(opId)) {
        alreadyRestored++;
        details.add(
          ReconciledOperationDetail(
            operationId: op.operationId,
            eventType: op.eventType,
            aggregateType: op.aggregateType,
            aggregateId: op.aggregateId,
            status: ReconciledOperationStatus.alreadyRestored,
            reason: 'Operation is already present in restored backup package.',
          ),
        );
        continue;
      }

      // 2. Check if acknowledged remotely on server
      if (remotelyAcknowledgedOpIds.contains(opId)) {
        alreadySynced++;
        details.add(
          ReconciledOperationDetail(
            operationId: op.operationId,
            eventType: op.eventType,
            aggregateType: op.aggregateType,
            aggregateId: op.aggregateId,
            status: ReconciledOperationStatus.alreadySynced,
            reason: 'Operation was already acknowledged on remote server.',
          ),
        );
        continue;
      }

      // 3. Inspect operation dependencies in restored SQLite database
      bool isCompatible = true;
      String? conflictReason;

      try {
        final payloadMap = jsonDecode(op.payloadJson) as Map<String, dynamic>;

        final partyId =
            payloadMap['party_id']?.toString() ??
            payloadMap['partyId']?.toString();
        if (partyId != null &&
            partyId.isNotEmpty &&
            !activeParties.contains(partyId.toLowerCase())) {
          isCompatible = false;
          conflictReason =
              'Referenced party "$partyId" does not exist in restored database.';
        }

        final accountId =
            payloadMap['account_id']?.toString() ??
            payloadMap['accountId']?.toString();
        if (isCompatible &&
            accountId != null &&
            accountId.isNotEmpty &&
            !activeAccounts.contains(accountId.toLowerCase())) {
          isCompatible = false;
          conflictReason =
              'Referenced account "$accountId" does not exist in restored database.';
        }

        final dealId =
            payloadMap['deal_id']?.toString() ??
            payloadMap['dealId']?.toString();
        if (isCompatible &&
            dealId != null &&
            dealId.isNotEmpty &&
            !activeDeals.contains(dealId.toLowerCase())) {
          isCompatible = false;
          conflictReason =
              'Referenced deal "$dealId" does not exist in restored database.';
        }
      } catch (e) {
        // If JSON cannot be parsed, treat as conflict to prevent broken sync
        isCompatible = false;
        conflictReason = 'Failed to parse payload JSON: $e';
      }

      if (isCompatible) {
        // Safe to re-enqueue in sync_outbox with original operation ID
        await database
            .into(database.syncOutbox)
            .insertOnConflictUpdate(
              SyncOutboxCompanion.insert(
                id: op.id,
                operationId: op.operationId,
                aggregateType: op.aggregateType,
                aggregateId: op.aggregateId,
                eventType: op.eventType,
                payloadJson: op.payloadJson,
                payloadHash: drift.Value(op.payloadHash),
                status: const drift.Value('pending'),
                retryCount: const drift.Value(0),
                createdAt: op.createdAt,
                dealerId: drift.Value(op.dealerId),
                deviceId: drift.Value(op.deviceId),
                schemaVersion: drift.Value(op.schemaVersion),
              ),
            );

        // Rebuild missing local financial effects (CT-088)
        // 1. Rebuild Journal Entry and Lines
        final matchingJournals = preState.unpushedJournalEntries.where(
          (j) => j.operationId.toLowerCase() == opId,
        );
        for (final mj in matchingJournals) {
          await database
              .into(database.journalEntries)
              .insertOnConflictUpdate(
                JournalEntriesCompanion.insert(
                  id: mj.id,
                  operationId: mj.operationId,
                  accountingDate: mj.accountingDate,
                  memo: drift.Value(mj.memo),
                  reversalOfEntryId: drift.Value(mj.reversalOfEntryId),
                  isReversed: drift.Value(mj.isReversed),
                  createdAt: mj.createdAt,
                ),
              );
          final matchingLines = preState.unpushedJournalLines.where(
            (l) => l.entryId == mj.id,
          );
          for (final ml in matchingLines) {
            await database
                .into(database.journalLines)
                .insertOnConflictUpdate(
                  JournalLinesCompanion.insert(
                    id: ml.id,
                    entryId: ml.entryId,
                    accountId: drift.Value(ml.accountId),
                    partyId: drift.Value(ml.partyId),
                    accountType: ml.accountType,
                    debitPaisa: drift.Value(ml.debitPaisa),
                    creditPaisa: drift.Value(ml.creditPaisa),
                    memo: drift.Value(ml.memo),
                  ),
                );
          }
        }

        // 2. Rebuild Payment Vouchers
        final matchingPayments = preState.unpushedPaymentVouchers.where(
          (p) => p.operationId.toLowerCase() == opId,
        );
        for (final mp in matchingPayments) {
          await database
              .into(database.paymentVouchers)
              .insertOnConflictUpdate(
                PaymentVouchersCompanion.insert(
                  id: mp.id,
                  operationId: mp.operationId,
                  dealerId: mp.dealerId,
                  voucherType: mp.voucherType,
                  accountId: mp.accountId,
                  destinationAccountId: drift.Value(mp.destinationAccountId),
                  partyId: drift.Value(mp.partyId),
                  dealId: drift.Value(mp.dealId),
                  amountPaisa: mp.amountPaisa,
                  paymentDate: mp.paymentDate,
                  notes: drift.Value(mp.notes),
                  isReversed: drift.Value(mp.isReversed),
                  reversalOfId: drift.Value(mp.reversalOfId),
                  createdAt: mp.createdAt,
                ),
              );
        }

        // 3. Rebuild Expense Vouchers & Lines
        final matchingExpenses = preState.unpushedExpenseVouchers.where(
          (e) => e.operationId.toLowerCase() == opId,
        );
        for (final me in matchingExpenses) {
          await database
              .into(database.expenseVouchers)
              .insertOnConflictUpdate(
                ExpenseVouchersCompanion.insert(
                  id: me.id,
                  operationId: me.operationId,
                  dealerId: me.dealerId,
                  accountId: drift.Value(me.accountId),
                  settlementMode: drift.Value(me.settlementMode),
                  payeePartyId: drift.Value(me.payeePartyId),
                  totalAmountPaisa: me.totalAmountPaisa,
                  expenseDate: me.expenseDate,
                  description: drift.Value(me.description),
                  isReversed: drift.Value(me.isReversed),
                  createdAt: me.createdAt,
                ),
              );
          final matchingExpLines = preState.unpushedExpenseLines.where(
            (el) => el.expenseVoucherId == me.id,
          );
          for (final mel in matchingExpLines) {
            await database
                .into(database.expenseLines)
                .insertOnConflictUpdate(
                  ExpenseLinesCompanion.insert(
                    id: mel.id,
                    expenseVoucherId: mel.expenseVoucherId,
                    category: mel.category,
                    dealId: drift.Value(mel.dealId),
                    amountPaisa: mel.amountPaisa,
                    notes: drift.Value(mel.notes),
                  ),
                );
          }
        }

        // 4. Rebuild Owner Drawings
        final matchingDrawings = preState.unpushedOwnerDrawings.where(
          (od) => od.operationId.toLowerCase() == opId,
        );
        for (final mod in matchingDrawings) {
          await database
              .into(database.ownerDrawings)
              .insertOnConflictUpdate(
                OwnerDrawingsCompanion.insert(
                  id: mod.id,
                  operationId: mod.operationId,
                  dealerId: mod.dealerId,
                  accountId: mod.accountId,
                  amountPaisa: mod.amountPaisa,
                  drawingDate: mod.drawingDate,
                  notes: drift.Value(mod.notes),
                  isReversed: drift.Value(mod.isReversed),
                  createdAt: mod.createdAt,
                ),
              );
        }

        requeued++;
        details.add(
          ReconciledOperationDetail(
            operationId: op.operationId,
            eventType: op.eventType,
            aggregateType: op.aggregateType,
            aggregateId: op.aggregateId,
            status: ReconciledOperationStatus.requeued,
            reason: 'Dependencies validated in restored state; re-enqueued for cloud sync.',
          ),
        );
      } else {
        // Conflict: Preserve full operation in sync_conflicts table (zero silent loss)
        final conflictId = uuidService.generate();
        await database
            .into(database.syncConflicts)
            .insert(
              SyncConflictsCompanion.insert(
                id: conflictId,
                operationId: op.operationId,
                conflictType: 'RESTORE_UNSYNCED_MUTATION',
                detailsJson: jsonEncode({
                  'reason': conflictReason,
                  'originalPayload': op.payloadJson,
                  'aggregateType': op.aggregateType,
                  'aggregateId': op.aggregateId,
                  'eventType': op.eventType,
                  'unpushedCreatedAt': op.createdAt.toIso8601String(),
                }),
                status: const drift.Value('open'),
                createdAt: DateTime.now().toUtc(),
              ),
            );
        conflicted++;
        details.add(
          ReconciledOperationDetail(
            operationId: op.operationId,
            eventType: op.eventType,
            aggregateType: op.aggregateType,
            aggregateId: op.aggregateId,
            status: ReconciledOperationStatus.conflicted,
            reason: conflictReason,
          ),
        );
      }
    }

    // Get final coordinated device sequences
    final updatedDevices = await database.select(database.devices).get();
    final coordinatedSequences = <String, int>{};
    for (final d in updatedDevices) {
      coordinatedSequences[d.devicePrefix] = d.nextDealSeq;
    }

    return RestoreReconciliationReport(
      unpushedOperationsTotal: unpushed.length,
      operationsRequeued: requeued,
      operationsAlreadySynced: alreadySynced,
      operationsAlreadyRestored: alreadyRestored,
      operationsConflicted: conflicted,
      inboxDedupSeeded: restoredOpIds.length,
      coordinatedPullCursor: null,
      coordinatedDeviceSequences: coordinatedSequences,
      details: details,
    );
  }
}
