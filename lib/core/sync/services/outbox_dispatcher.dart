import 'dart:convert';
import 'dart:developer' as developer;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../accounting/journal_draft.dart';
import '../../database/app_database.dart';
import '../../identity/identifiers.dart';
import '../../security/security_log_sanitizer.dart';
import '../../supabase_client/database/financial_operation_rpc_service.dart';
import '../../types/business_date.dart';
import '../../types/pkr_amount.dart';
import 'correction_history_outbox.dart';
import 'remote_financial_references.dart';
import 'mutable_record_sync.dart';

/// Result returned from dispatching a single outbox record to the remote store (CT-078 / CT-079).
@immutable
class OutboxDispatchResult {
  const OutboxDispatchResult.success({
    this.remoteCommitId,
    this.message,
    this.isDuplicate = false,
    this.processedAt,
    this.rawResponse,
    this.isConflict = false,
  }) : isSuccess = true,
       errorMessage = null,
       isTransient = false;

  const OutboxDispatchResult.failure(
    this.errorMessage, {
    this.isTransient = true,
    this.isDuplicate = false,
    this.isConflict = false,
  }) : isSuccess = false,
       remoteCommitId = null,
       message = null,
       processedAt = null,
       rawResponse = null;

  final bool isSuccess;
  final bool isDuplicate;
  final bool isTransient;
  final bool isConflict;
  final String? remoteCommitId;
  final String? message;
  final String? errorMessage;
  final DateTime? processedAt;
  final Map<String, dynamic>? rawResponse;
}

/// Interface for dispatching queued outbox records to remote synchronization endpoints.
abstract class OutboxDispatcher {
  Future<OutboxDispatchResult> dispatch(SyncOutboxData record);
}

/// Default implementation dispatching events to Supabase PostgreSQL RPC (CT-078 / CT-079).
class SupabaseOutboxDispatcher implements OutboxDispatcher {
  const SupabaseOutboxDispatcher({
    this.rpcService,
    this.db,
    this.references,
    this.client,
  });

  final FinancialOperationRpcService? rpcService;
  final AppDatabase? db;
  final RemoteFinancialReferences? references;
  final SupabaseClient? client;

  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData record) async {
    if (record.eventType == MutableRecordSync.eventType) {
      final supabase = client;
      if (supabase == null) {
        return const OutboxDispatchResult.failure(
          'Supabase client not configured',
        );
      }
      try {
        final payload = jsonDecode(record.payloadJson) as Map<String, dynamic>;
        final currentUid = supabase.auth.currentUser?.id;

        // Auto-heal fallback placeholder dealerId in payload if the user is authenticated
        final recordMap = payload['record'] is Map
            ? Map<String, dynamic>.from(payload['record'] as Map)
            : null;
        if (currentUid != null && recordMap != null) {
          bool payloadUpdated = false;
          if (recordMap['dealerId'] == '00000000-0000-0000-0000-000000000001') {
            recordMap['dealerId'] = currentUid;
            payload['record'] = recordMap;
            payloadUpdated = true;
          }
          if (payload['entity_type'] == 'DEALER_PROFILE' &&
              payload['entity_id'] == '00000000-0000-0000-0000-000000000001') {
            payload['entity_id'] = currentUid;
            recordMap['id'] = currentUid;
            payload['record'] = recordMap;
            payloadUpdated = true;
          }
          if (payloadUpdated && db != null) {
            try {
              await (db!.update(
                db!.syncOutbox,
              )..where((tbl) => tbl.id.equals(record.id))).write(
                SyncOutboxCompanion(
                  dealerId: Value(currentUid),
                  payloadJson: Value(jsonEncode(payload)),
                ),
              );
            } catch (e, st) {
              developer.log(
                SecurityLogSanitizer.sanitize(
                  'Failed to persist healed dealerId on outbox ${record.id}: $e',
                ),
                name: 'OutboxDispatcher',
                error: SecurityLogSanitizer.sanitize('$e'),
                stackTrace: st,
              );
            }
          }
        }

        final response = await supabase.rpc(
          'commit_mutable_record',
          params: {
            'p_operation_id': record.operationId,
            'p_entity_type': payload['entity_type'],
            'p_entity_id': payload['entity_id'],
            'p_base_revision': payload['base_revision'],
            'p_deleted': payload['deleted'],
            'p_record': payload['record'],
          },
        );
        final result = Map<String, dynamic>.from(response as Map);
        final status = result['status']?.toString();
        if (status == 'applied' || status == 'duplicate') {
          return OutboxDispatchResult.success(
            remoteCommitId: record.operationId,
            isDuplicate: status == 'duplicate',
            rawResponse: result,
          );
        }
        return OutboxDispatchResult.failure(
          result['message']?.toString() ?? 'Mutable record was rejected',
          isTransient: false,
          isConflict: status == 'conflict',
        );
      } catch (e) {
        final err = e.toString();
        final isPermanent =
            err.contains('42501') ||
            err.contains('403') ||
            err.contains('mismatch') ||
            err.contains('belongs to another dealer') ||
            err.contains('Unauthorized');
        return OutboxDispatchResult.failure(err, isTransient: !isPermanent);
      }
    }
    final service = rpcService;
    if (service == null) {
      return const OutboxDispatchResult.failure(
        'Supabase RPC service not configured',
        isTransient: true,
      );
    }

    try {
      final opId = OperationId(record.operationId);
      final payload = record.payloadJson.isNotEmpty
          ? Map<String, dynamic>.from(
              // Safe parse or fallback
              record.payloadJson.startsWith('{')
                  ? (DateTime.tryParse(record.payloadJson) == null
                        ? _safeJsonMap(record.payloadJson)
                        : {})
                  : {},
            )
          : <String, dynamic>{};

      if (record.eventType == CorrectionHistoryOutbox.eventType) {
        final correctionId = payload['correction_id']?.toString();
        if (correctionId == null || correctionId.isEmpty) {
          return const OutboxDispatchResult.failure(
            'Correction history payload is missing its correction ID',
            isTransient: false,
          );
        }
        if (db != null) {
          final dependencyError = await _correctionDependencyError(
            payload,
            correctionId,
          );
          if (dependencyError != null) {
            return OutboxDispatchResult.failure(
              dependencyError,
              isTransient: true,
            );
          }
        }
        final result = await service.commitCorrectionHistory(
          operationId: opId,
          correctionId: correctionId,
          payload: payload,
        );
        if (result.isApplied || result.isDuplicate) {
          return OutboxDispatchResult.success(
            remoteCommitId: result.operationId,
            message: result.message,
            isDuplicate: result.isDuplicate,
            processedAt: result.processedAt,
            rawResponse: result.rawResponse,
          );
        }
        return OutboxDispatchResult.failure(
          result.message ?? 'Server rejected correction history',
          isTransient: false,
        );
      }

      // Retrieve local double-entry journal records if created for this operation (CT-078 / CT-079 journal transmission)
      JournalEntryDraft? journalEntry;
      String? journalMemo;
      JournalEntryId? reversalOfEntryId;

      if (db != null) {
        final je =
            await (db!.select(db!.journalEntries)..where(
                  (tbl) =>
                      tbl.operationId.equals(record.operationId.toLowerCase()),
                ))
                .getSingleOrNull();

        if (je != null) {
          journalMemo = je.memo;
          if (je.reversalOfEntryId != null) {
            String resolvedReversalId = je.reversalOfEntryId!;
            // Look up reversed journal entry in local SQLite to discover its operationId
            final targetEntry =
                await (db!.select(db!.journalEntries)
                      ..where((tbl) => tbl.id.equals(je.reversalOfEntryId!)))
                    .getSingleOrNull();

            final targetOpId =
                targetEntry?.operationId ??
                payload['original_operation_id']?.toString();

            if (targetEntry?.operationId != null &&
                !payload.containsKey('original_operation_id')) {
              payload['original_operation_id'] = targetEntry!.operationId;
            }

            final remoteId = await service.resolveJournalEntryId(
              localEntryId: je.reversalOfEntryId,
              operationId: targetOpId,
            );

            if (remoteId != null) {
              resolvedReversalId = remoteId;
            } else if (targetOpId != null && targetOpId.isNotEmpty) {
              return const OutboxDispatchResult.failure(
                'Original journal entry is not yet synced to cloud',
                isTransient: true,
              );
            }
            reversalOfEntryId = JournalEntryId(resolvedReversalId);
          }
          final lines = await (db!.select(
            db!.journalLines,
          )..where((tbl) => tbl.entryId.equals(je.id))).get();

          if (lines.isNotEmpty) {
            journalEntry = JournalEntryDraft(
              memo: je.memo ?? '',
              reversalOfEntryId: reversalOfEntryId,
              lines: lines
                  .map(
                    (l) => JournalLineDraft(
                      accountId: l.accountId != null
                          ? AccountId(l.accountId!)
                          : null,
                      partyId: l.partyId != null ? PartyId(l.partyId!) : null,
                      accountType: AccountType.values.firstWhere(
                        (t) => t.name == l.accountType,
                        orElse: () => AccountType.asset,
                      ),
                      debit: PkrAmount.fromPaisa(l.debitPaisa),
                      credit: PkrAmount.fromPaisa(l.creditPaisa),
                      memo: l.memo,
                    ),
                  )
                  .toList(),
            );
          }
        }
      }

      await references?.ensureForJournal(journalEntry, payload: payload);

      final result = await service.commitOperation(
        operationId: opId,
        aggregateType: record.aggregateType,
        aggregateId: record.aggregateId,
        eventType: record.eventType,
        accountingDate: BusinessDate.fromDateTime(record.createdAt),
        payload: payload,
        journalMemo: journalMemo,
        reversalOfEntryId: reversalOfEntryId,
        journalEntry: journalEntry,
      );

      if (result.isApplied) {
        return OutboxDispatchResult.success(
          remoteCommitId: result.journalEntryId ?? result.operationId,
          message: result.message,
          processedAt: result.processedAt,
          rawResponse: result.rawResponse,
        );
      } else if (result.isDuplicate) {
        // Idempotent duplicate: server already recorded this operation
        return OutboxDispatchResult.success(
          remoteCommitId: result.journalEntryId ?? result.operationId,
          message:
              result.message ?? 'Acknowledged existing operation on server',
          isDuplicate: true,
          processedAt: result.processedAt,
          rawResponse: result.rawResponse,
        );
      } else {
        return OutboxDispatchResult.failure(
          result.message ?? 'Server rejected operation',
          isTransient: false,
        );
      }
    } on FinancialRpcException catch (e) {
      return OutboxDispatchResult.failure(e.message, isTransient: true);
    } catch (e) {
      return OutboxDispatchResult.failure(e.toString(), isTransient: true);
    }
  }

  Future<String?> _correctionDependencyError(
    Map<String, dynamic> payload,
    String correctionId,
  ) async {
    final database = db!;
    for (final key in const [
      'original_operation_id',
      'reversal_operation_id',
      'replacement_operation_id',
    ]) {
      final opId = payload[key]?.toString().toLowerCase();
      if (opId == null || opId.isEmpty) {
        if (key == 'replacement_operation_id') continue;
        return 'Correction history is missing $key';
      }
      final journal = await (database.select(
        database.journalEntries,
      )..where((row) => row.operationId.equals(opId))).getSingleOrNull();
      if (journal == null) {
        return 'Correction history local journal reference is missing';
      }
      final outbox =
          await (database.select(database.syncOutbox)..where(
                (row) =>
                    row.operationId.equals(opId) &
                    row.eventType.isNotValue(CorrectionHistoryOutbox.eventType),
              ))
              .getSingleOrNull();
      if (outbox != null && outbox.status != 'synced') {
        return 'Correction history predecessor operation is not yet synced';
      }
    }
    final previousCorrectionId = payload['previous_correction_id']?.toString();
    if (previousCorrectionId != null && previousCorrectionId.isNotEmpty) {
      final previous = await (database.select(
        database.transactionCorrections,
      )..where((row) => row.id.equals(previousCorrectionId))).getSingleOrNull();
      if (previous == null) {
        return 'Correction history predecessor record is missing';
      }
      final previousOperationId = CorrectionHistoryOutbox(db: database)
          .operationIdFor(previous);
      final previousOutbox =
          await (database.select(database.syncOutbox)
                ..where((row) => row.operationId.equals(previousOperationId)))
              .getSingleOrNull();
      if (previousOutbox != null && previousOutbox.status != 'synced') {
        return 'Correction history predecessor record is not yet synced';
      }
    }
    if (correctionId.isEmpty) {
      return 'Correction history is missing its correction ID';
    }
    return null;
  }

  static Map<String, dynamic> _safeJsonMap(String jsonStr) {
    try {
      return jsonDecode(jsonStr) as Map<String, dynamic>;
    } catch (e, st) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'Malformed outbox payload JSON encountered during dispatch: $e',
        ),
        name: 'OutboxDispatcher',
        error: SecurityLogSanitizer.sanitize('$e'),
        stackTrace: st,
      );
      return {};
    }
  }
}
