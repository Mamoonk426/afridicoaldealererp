import 'dart:convert';
import 'package:flutter/foundation.dart';

import '../../database/app_database.dart';
import '../../identity/identifiers.dart';
import '../../supabase_client/database/financial_operation_rpc_service.dart';
import '../../types/business_date.dart';

/// Result returned from dispatching a single outbox record to the remote store (CT-078 / CT-079).
@immutable
class OutboxDispatchResult {
  const OutboxDispatchResult.success({
    this.remoteCommitId,
    this.message,
    this.isDuplicate = false,
    this.processedAt,
    this.rawResponse,
  })  : isSuccess = true,
        errorMessage = null,
        isTransient = false;

  const OutboxDispatchResult.failure(
    this.errorMessage, {
    this.isTransient = true,
    this.isDuplicate = false,
  })  : isSuccess = false,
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
  const SupabaseOutboxDispatcher({
    this.rpcService,
  });

  final FinancialOperationRpcService? rpcService;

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

      final result = await service.commitOperation(
        operationId: opId,
        aggregateType: record.aggregateType,
        aggregateId: record.aggregateId,
        eventType: record.eventType,
        accountingDate: BusinessDate.fromDateTime(record.createdAt),
        payload: payload,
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
          message: result.message ?? 'Acknowledged existing operation on server',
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
      return OutboxDispatchResult.failure(
        e.message,
        isTransient: true,
      );
    } catch (e) {
      return OutboxDispatchResult.failure(
        e.toString(),
        isTransient: true,
      );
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
