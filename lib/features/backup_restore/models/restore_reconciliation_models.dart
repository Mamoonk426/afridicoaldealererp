import 'package:flutter/foundation.dart';

import '../../../core/database/app_database.dart';

/// Status of an unpushed local operation during post-restore reconciliation (CT-088).
enum ReconciledOperationStatus {
  /// Operation was safely re-enqueued in sync_outbox with its original UUID.
  requeued,

  /// Operation was already acknowledged on the remote cloud server.
  alreadySynced,

  /// Operation is already present in the incoming restored backup payload.
  alreadyRestored,

  /// Operation cannot be cleanly applied to the restored state; preserved in sync_conflicts.
  conflicted,
}

/// Details of a single reconciled unpushed operation (CT-088).
@immutable
class ReconciledOperationDetail {
  const ReconciledOperationDetail({
    required this.operationId,
    required this.eventType,
    required this.aggregateType,
    required this.aggregateId,
    required this.status,
    this.reason,
  });

  final String operationId;
  final String eventType;
  final String aggregateType;
  final String aggregateId;
  final ReconciledOperationStatus status;
  final String? reason;
}

/// Pre-restore snapshot capturing the local device's sync state and unpushed financial records (CT-088).
@immutable
class PreRestoreSyncState {
  const PreRestoreSyncState({
    required this.unpushedOutboxEvents,
    required this.currentPullWatermark,
    required this.maxDeviceSequences,
    required this.capturedAt,
    this.unpushedJournalEntries = const [],
    this.unpushedJournalLines = const [],
    this.unpushedPaymentVouchers = const [],
    this.unpushedExpenseVouchers = const [],
    this.unpushedExpenseLines = const [],
    this.unpushedOwnerDrawings = const [],
  });

  /// Unpushed operations sitting in sync_outbox (status 'pending' or 'failed').
  final List<SyncOutboxData> unpushedOutboxEvents;

  /// The active sync watermark for the 'cloud_pull' stream prior to restore.
  final SyncWatermark? currentPullWatermark;

  /// Highest deal sequence allocated per device prefix prior to restore.
  final Map<String, int> maxDeviceSequences;

  /// UTC timestamp when pre-restore state was captured.
  final DateTime capturedAt;

  /// Preserved journal entries linked to unpushed operations.
  final List<JournalEntry> unpushedJournalEntries;

  /// Preserved journal lines linked to unpushed operations.
  final List<JournalLine> unpushedJournalLines;

  /// Preserved payment vouchers linked to unpushed operations.
  final List<PaymentVoucher> unpushedPaymentVouchers;

  /// Preserved expense vouchers linked to unpushed operations.
  final List<ExpenseVoucher> unpushedExpenseVouchers;

  /// Preserved expense lines linked to unpushed operations.
  final List<ExpenseLine> unpushedExpenseLines;

  /// Preserved owner drawings linked to unpushed operations.
  final List<OwnerDrawing> unpushedOwnerDrawings;
}

/// Comprehensive report of the post-restore reconciliation process (CT-088).
@immutable
class RestoreReconciliationReport {
  const RestoreReconciliationReport({
    required this.unpushedOperationsTotal,
    required this.operationsRequeued,
    required this.operationsAlreadySynced,
    required this.operationsAlreadyRestored,
    required this.operationsConflicted,
    required this.inboxDedupSeeded,
    required this.coordinatedPullCursor,
    required this.coordinatedDeviceSequences,
    required this.details,
  });

  /// Total count of unpushed outbox operations discovered prior to restore.
  final int unpushedOperationsTotal;

  /// Count of operations safely re-enqueued to sync_outbox.
  final int operationsRequeued;

  /// Count of operations that were already recorded on the remote server.
  final int operationsAlreadySynced;

  /// Count of operations already present in the restored backup payload.
  final int operationsAlreadyRestored;

  /// Count of operations that conflicted with the restored state and were preserved in sync_conflicts.
  final int operationsConflicted;

  /// Total count of operation IDs seeded into inbox_dedup from the restored package.
  final int inboxDedupSeeded;

  /// The coordinated 'cloud_pull' cursor watermark after restore.
  final String? coordinatedPullCursor;

  /// Coordinated device sequence counters (preventing sequence regression).
  final Map<String, int> coordinatedDeviceSequences;

  /// Itemized breakdown of each reconciled operation.
  final List<ReconciledOperationDetail> details;

  /// Whether any unpushed operations were flagged as conflicts requiring review.
  bool get hasConflicts => operationsConflicted > 0;

  /// Whether any operations were preserved and re-enqueued.
  bool get hasRequeued => operationsRequeued > 0;
}
