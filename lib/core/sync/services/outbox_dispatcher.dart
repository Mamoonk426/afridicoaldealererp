import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../accounting/journal_draft.dart';
import '../../database/app_database.dart';
import '../../identity/identifiers.dart';
import '../../supabase_client/database/financial_operation_rpc_service.dart';
import '../../types/business_date.dart';
import '../../types/pkr_amount.dart';
import 'remote_financial_references.dart';

/// Result returned from dispatching a single outbox record to the remote store (CT-078 / CT-079).
@immutable
class OutboxDispatchResult {
  const OutboxDispatchResult.success({
    this.remoteCommitId,
    this.message,
    this.isDuplicate = false,
    this.processedAt,
    this.rawResponse,
  }) : isSuccess = true,
       errorMessage = null,
       isTransient = false;

  const OutboxDispatchResult.failure(
    this.errorMessage, {
    this.isTransient = true,
    this.isDuplicate = false,
  }) : isSuccess = false,
       remoteCommitId = null,
       message = null,
       processedAt = null,
       rawResponse = null;

  final bool isSuccess;
  final bool isDuplicate;
  final bool isTransient;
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
  const SupabaseOutboxDispatcher({this.rpcService, this.db, this.references});

  final FinancialOperationRpcService? rpcService;
  final AppDatabase? db;
  final RemoteFinancialReferences? references;

  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData record) async {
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
            reversalOfEntryId = JournalEntryId(je.reversalOfEntryId!);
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

  static Map<String, dynamic> _safeJsonMap(String jsonStr) {
    try {
      return jsonDecode(jsonStr) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }
}
