import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../accounting/journal_draft.dart';
import '../../identity/identifiers.dart';
import '../../security/security_log_sanitizer.dart';
import '../../types/business_date.dart';
import '../providers/supabase_providers.dart';

/// Status of the server-side RPC financial operation execution.
enum RpcStatus {
  applied,
  duplicate,
  rejected,
  error;

  static RpcStatus parse(String value) {
    return RpcStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => RpcStatus.error,
    );
  }
}

/// Authoritative response returned from `commit_financial_operation` RPC.
@immutable
class RpcOperationResult {
  const RpcOperationResult({
    required this.status,
    required this.operationId,
    this.journalEntryId,
    this.message,
    this.processedAt,
    this.rawResponse,
  });

  final RpcStatus status;
  final String operationId;
  final String? journalEntryId;
  final String? message;
  final DateTime? processedAt;
  final Map<String, dynamic>? rawResponse;

  bool get isApplied => status == RpcStatus.applied;
  bool get isDuplicate => status == RpcStatus.duplicate;

  factory RpcOperationResult.fromJson(Map<String, dynamic> json) {
    return RpcOperationResult(
      status: RpcStatus.parse(json['status']?.toString() ?? 'error'),
      operationId: json['operation_id']?.toString() ?? '',
      journalEntryId: json['journal_entry_id']?.toString(),
      message: json['message']?.toString(),
      processedAt: json['processed_at'] != null
          ? DateTime.tryParse(json['processed_at'].toString())
          : null,
      rawResponse: json,
    );
  }
}

/// Generic exception thrown on remote RPC failure.
class FinancialRpcException implements Exception {
  final String message;
  final String? code;

  FinancialRpcException(this.message, [this.code]);

  @override
  String toString() =>
      'FinancialRpcException: $message ${code != null ? "(Code: $code)" : ""}';
}

/// Service interfacing with the server-side guarded financial operation RPC.
class FinancialOperationRpcService {
  const FinancialOperationRpcService(this._client);

  final SupabaseClient _client;

  /// Submits a validated financial operation to the server RPC.
  ///
  /// Guarantees:
  /// - Unbalanced journals are blocked client-side before any network call.
  /// - Duplicate calls are safely acknowledged without re-posting.
  /// - Server execution is all-or-nothing in a PostgreSQL transaction.
  Future<RpcOperationResult> commitOperation({
    required OperationId operationId,
    required String aggregateType,
    required String aggregateId,
    required String eventType,
    required BusinessDate accountingDate,
    required Map<String, dynamic> payload,
    String? journalMemo,
    JournalEntryId? reversalOfEntryId,
    JournalEntryDraft? journalEntry,
  }) async {
    // 1. Client-side double-entry invariant pre-check
    if (journalEntry != null) {
      journalEntry.validateBalanced();
    }

    // 2. Format journal lines for Postgres JSONB parameter
    final formattedLines =
        journalEntry?.lines.map((line) {
          return {
            'account_id': line.accountId?.value,
            'party_id': line.partyId?.value,
            'account_type': line.accountType.name,
            'debit_paisa': line.debit.paisa,
            'credit_paisa': line.credit.paisa,
            'memo': line.memo,
          };
        }).toList() ??
        [];

    final rpcParams = {
      'p_operation_id': operationId.value.toLowerCase(),
      'p_aggregate_type': aggregateType,
      'p_aggregate_id': aggregateId,
      'p_event_type': eventType,
      'p_accounting_date': accountingDate.formatIso(),
      'p_payload': payload,
      'p_journal_memo': journalMemo,
      'p_reversal_of_entry_id': reversalOfEntryId?.value,
      'p_journal_lines': formattedLines,
    };

    try {
      final response = await _client.rpc(
        'commit_financial_operation',
        params: rpcParams,
      );

      if (response is Map<String, dynamic>) {
        return RpcOperationResult.fromJson(response);
      } else if (response is Map) {
        return RpcOperationResult.fromJson(Map<String, dynamic>.from(response));
      }

      throw FinancialRpcException(
        'Unexpected response type from commit_financial_operation: ${response.runtimeType}',
      );
    } on PostgrestException catch (e) {
      if (e.message.contains('UnbalancedJournalException')) {
        throw UnbalancedJournalException(e.message);
      }
      throw FinancialRpcException(e.message, e.code);
    } catch (e) {
      if (e is UnbalancedJournalException) rethrow;
      throw FinancialRpcException(e.toString());
    }
  }

  Future<RpcOperationResult> commitCorrectionHistory({
    required OperationId operationId,
    required String correctionId,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final response = await _client.rpc(
        'commit_correction_history',
        params: {
          'p_operation_id': operationId.value.toLowerCase(),
          'p_correction_id': correctionId,
          'p_payload': payload,
        },
      );
      if (response is Map<String, dynamic>) {
        return RpcOperationResult.fromJson(response);
      } else if (response is Map) {
        return RpcOperationResult.fromJson(Map<String, dynamic>.from(response));
      }
      throw FinancialRpcException(
        'Unexpected response type from commit_correction_history: ${response.runtimeType}',
      );
    } on PostgrestException catch (e) {
      throw FinancialRpcException(e.message, e.code);
    } catch (e) {
      if (e is FinancialRpcException) rethrow;
      throw FinancialRpcException(e.toString());
    }
  }

  /// Resolves the cloud `journal_entries.id` for a given local entry ID or operation ID.
  /// Because local SQLite journal entry UUIDs may differ from cloud-assigned UUIDs,
  /// this method bridges the distributed identifier gap using the globally immutable operationId.
  Future<String?> resolveJournalEntryId({
    String? localEntryId,
    String? operationId,
  }) async {
    if (localEntryId != null && localEntryId.isNotEmpty) {
      try {
        final resById = await _client
            .from('journal_entries')
            .select('id')
            .eq('id', localEntryId)
            .maybeSingle();
        if (resById != null && resById['id'] != null) {
          return resById['id'].toString();
        }
      } catch (e, st) {
        developer.log(
          SecurityLogSanitizer.sanitize(
            'Journal entry lookup by id failed; falling back to operationId: $e',
          ),
          name: 'FinancialOperationRpcService',
          error: SecurityLogSanitizer.sanitize('$e'),
          stackTrace: st,
        );
      }
    }
    if (operationId != null && operationId.isNotEmpty) {
      try {
        final resByOp = await _client
            .from('journal_entries')
            .select('id')
            .eq('operation_id', operationId.toLowerCase())
            .maybeSingle();
        if (resByOp != null && resByOp['id'] != null) {
          return resByOp['id'].toString();
        }
      } catch (e, st) {
        developer.log(
          SecurityLogSanitizer.sanitize(
            'Journal entry lookup by operationId failed: $e',
          ),
          name: 'FinancialOperationRpcService',
          error: SecurityLogSanitizer.sanitize('$e'),
          stackTrace: st,
        );
        return null;
      }
    }
    return null;
  }
}

/// Provider for FinancialOperationRpcService.
final financialOperationRpcServiceProvider =
    Provider<FinancialOperationRpcService>((ref) {
      final client = ref.watch(supabaseClientProvider);
      return FinancialOperationRpcService(client);
    });
