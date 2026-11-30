import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../accounting/journal_draft.dart';
import '../accounting/period_management_service.dart';
import '../identity/identifiers.dart';
import '../identity/operation_dedup_service.dart';
import '../identity/uuid_service.dart';
import '../sync/models/payload_hash.dart';
import '../types/business_date.dart';
import 'app_database.dart';

/// Context passed to the business command during UnitOfWork execution.
class CommandExecutionContext {
  CommandExecutionContext({
    required this.db,
    required this.operationId,
    required this.uuidService,
  });

  final AppDatabase db;
  final OperationId operationId;
  final UuidService uuidService;
}

/// Unit of work executor ensuring atomic local command transactions across
/// business records, balanced double-entry journals, and sync outbox insertion.
class UnitOfWork {
  UnitOfWork({
    required AppDatabase db,
    UuidService? uuidService,
    OperationDedupService? dedupService,
    PeriodManagementService? periodService,
  }) : _db = db,
       _uuidService = uuidService ?? const UuidService(),
       _dedupService = dedupService ?? OperationDedupService(db),
       _periodService = periodService ?? PeriodManagementService(db);

  final AppDatabase _db;
  final UuidService _uuidService;
  final OperationDedupService _dedupService;
  final PeriodManagementService _periodService;

  OperationDedupService get dedupService => _dedupService;

  /// Executes an atomic command unit-of-work.
  ///
  /// Atomically commits:
  /// 1. The business action callback
  /// 2. The balanced double-entry journal entry and lines (if provided)
  /// 3. The sync outbox event with payload envelope
  /// 4. The inbox deduplication entry
  ///
  /// If any error occurs or is thrown, the entire SQLite transaction is rolled back.
  Future<T> executeCommand<T>({
    required OperationId operationId,
    required String aggregateType,
    required String aggregateId,
    required String eventType,
    required Map<String, dynamic> payload,
    BusinessDate? accountingDate,
    JournalEntryDraft? journalEntry,
    String? dealerId,
    String? deviceId,
    int schemaVersion = 1,
    required Future<T> Function(CommandExecutionContext context) action,
  }) async {
    // 1. Validate double-entry balancing before opening a write transaction
    if (journalEntry != null) {
      journalEntry.validateBalanced();
    }

    final date = accountingDate ?? BusinessDate.today();
    final effectiveDate = date.formatIso();
    final isOpening = eventType.toUpperCase().contains('OPENING');

    // 2. Execute dedup guard, period validation, and writes atomically inside SQLite transaction
    return await _db.transaction(() async {
      await _dedupService.ensureNotProcessed(operationId);
      await _periodService.validatePostingDate(
        date,
        isOpeningVoucher: isOpening,
      );

      try {
        // Step A: Execute the business domain action
        final context = CommandExecutionContext(
          db: _db,
          operationId: operationId,
          uuidService: _uuidService,
        );
        final result = await action(context);

        // Step B: Commit double-entry journal if provided
        if (journalEntry != null) {
          final journalEntryId = _uuidService.generate();
          await _db
              .into(_db.journalEntries)
              .insert(
                JournalEntriesCompanion.insert(
                  id: journalEntryId,
                  operationId: operationId.value.toLowerCase(),
                  accountingDate: effectiveDate,
                  memo: Value(journalEntry.memo),
                  reversalOfEntryId: Value(
                    journalEntry.reversalOfEntryId?.value,
                  ),
                  createdAt: DateTime.now(),
                ),
              );

          for (final line in journalEntry.lines) {
            final lineId = _uuidService.generate();
            await _db
                .into(_db.journalLines)
                .insert(
                  JournalLinesCompanion.insert(
                    id: lineId,
                    entryId: journalEntryId,
                    accountId: Value(line.accountId?.value),
                    partyId: Value(line.partyId?.value),
                    accountType: line.accountType.name,
                    debitPaisa: Value(line.debit.paisa),
                    creditPaisa: Value(line.credit.paisa),
                    memo: Value(line.memo),
                  ),
                );
          }
        }

        // Step C: Commit outbox event with deterministic payload hash (CT-078 / Architecture §7)
        String? effectiveDealerId = dealerId;
        if (effectiveDealerId == null || effectiveDealerId.trim().isEmpty) {
          effectiveDealerId =
              payload['dealer_id']?.toString() ??
              payload['dealerId']?.toString();
        }
        if (effectiveDealerId == null || effectiveDealerId.trim().isEmpty) {
          final profile = await (_db.select(
            _db.dealerProfiles,
          )..limit(1)).getSingleOrNull();
          effectiveDealerId = profile?.id;
        }

        final outboxId = _uuidService.generate();
        final payloadJsonString = jsonEncode(payload);
        final payloadHash = computePayloadHash(payload);
        await _db
            .into(_db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: outboxId,
                operationId: operationId.value.toLowerCase(),
                aggregateType: aggregateType,
                aggregateId: aggregateId,
                eventType: eventType,
                payloadJson: payloadJsonString,
                payloadHash: Value(payloadHash),
                dealerId: Value(effectiveDealerId),
                deviceId: Value(deviceId),
                schemaVersion: Value(schemaVersion),
                status: const Value('pending'),
                createdAt: DateTime.now(),
              ),
            );

        // Step D: Record in deduplication table
        await _db
            .into(_db.inboxDedup)
            .insert(
              InboxDedupCompanion.insert(
                operationId: operationId.value.toLowerCase(),
                processedAt: DateTime.now(),
              ),
            );

        return result;
      } catch (error) {
        if (_isUniqueOperationIdViolation(error)) {
          throw DuplicateOperationException(
            operationId,
            'Unique operation_id constraint blocked duplicate command execution.',
          );
        }
        rethrow;
      }
    });
  }

  static bool _isUniqueOperationIdViolation(Object error) {
    final sqlError = error is SqliteException
        ? error
        : (error is DriftWrappedException && error.cause is SqliteException
              ? error.cause as SqliteException
              : null);
    if (sqlError != null) {
      // 2067 = SQLITE_CONSTRAINT_UNIQUE, 1555 = SQLITE_CONSTRAINT_PRIMARYKEY
      final isUniqueCode =
          sqlError.extendedResultCode == 2067 ||
          sqlError.extendedResultCode == 1555 ||
          sqlError.resultCode == 19;
      if (isUniqueCode &&
          sqlError.message.toLowerCase().contains('operation_id')) {
        return true;
      }
    }
    final msg = error.toString().toLowerCase();
    return msg.contains('unique constraint failed') &&
        msg.contains('operation_id');
  }
}

/// Provider for UnitOfWork.
final unitOfWorkProvider = Provider<UnitOfWork>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final periodService = ref.watch(periodManagementServiceProvider);
  return UnitOfWork(db: db, periodService: periodService);
});
