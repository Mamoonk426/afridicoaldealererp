import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../database/app_database.dart';

/// Recognized sync conflict types (CT-081 / Architecture §7).
enum ConflictType {
  postedFinancialDivergence,
  missingParentDependency,
  concurrentDraftEdit,
  mutableRecordConflict;

  static ConflictType fromString(String value) {
    switch (value.toUpperCase()) {
      case 'POSTED_FINANCIAL_DIVERGENCE':
        return ConflictType.postedFinancialDivergence;
      case 'MISSING_PARENT_DEPENDENCY':
        return ConflictType.missingParentDependency;
      case 'MUTABLE_RECORD_CONFLICT':
        return ConflictType.mutableRecordConflict;
      case 'CONCURRENT_DRAFT_EDIT':
      default:
        return ConflictType.concurrentDraftEdit;
    }
  }

  String get dbValue {
    switch (this) {
      case ConflictType.postedFinancialDivergence:
        return 'POSTED_FINANCIAL_DIVERGENCE';
      case ConflictType.missingParentDependency:
        return 'MISSING_PARENT_DEPENDENCY';
      case ConflictType.concurrentDraftEdit:
        return 'CONCURRENT_DRAFT_EDIT';
      case ConflictType.mutableRecordConflict:
        return 'MUTABLE_RECORD_CONFLICT';
    }
  }
}

/// Domain model representing a synchronization conflict flagged for review (CT-081 / SEC-FIN-04).
@immutable
class SyncConflictRecord {
  const SyncConflictRecord({
    required this.id,
    required this.operationId,
    required this.conflictType,
    required this.details,
    required this.status,
    this.resolvedAt,
    required this.createdAt,
  });

  final String id;
  final String operationId;
  final ConflictType conflictType;
  final Map<String, dynamic> details;
  final String status; // 'open', 'resolved', 'ignored'
  final DateTime? resolvedAt;
  final DateTime createdAt;

  bool get isOpen => status == 'open';

  factory SyncConflictRecord.fromData(SyncConflict data) {
    Map<String, dynamic> parsedDetails = {};
    try {
      parsedDetails = jsonDecode(data.detailsJson) as Map<String, dynamic>;
    } catch (_) {
      parsedDetails = {'raw': data.detailsJson};
    }

    return SyncConflictRecord(
      id: data.id,
      operationId: data.operationId,
      conflictType: ConflictType.fromString(data.conflictType),
      details: parsedDetails,
      status: data.status,
      resolvedAt: data.resolvedAt,
      createdAt: data.createdAt,
    );
  }
}
