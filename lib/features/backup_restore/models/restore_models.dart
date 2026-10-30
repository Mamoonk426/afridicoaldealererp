import '../models/backup_manifest.dart';
import 'restore_reconciliation_models.dart';

export 'restore_reconciliation_models.dart';

/// Represents a change in record count for a table between current local database and incoming backup.
class TableDelta {
  const TableDelta({
    required this.tableName,
    required this.currentCount,
    required this.incomingCount,
  });

  final String tableName;
  final int currentCount;
  final int incomingCount;

  int get delta => incomingCount - currentCount;
}

/// Data-loss boundary and impact preview before executing database restore (CT-087 / Architecture §11).
///
/// Invariants:
/// - Explicitly compares current local database state with incoming backup state.
/// - Warns if unpushed offline outbox operations exist that will be replaced.
/// - Warns if current local transactions have occurred after the backup timestamp.
class RestoreImpactPreview {
  const RestoreImpactPreview({
    required this.incomingManifest,
    required this.currentDealerId,
    required this.currentDealerBusinessName,
    required this.currentTotalRecords,
    required this.incomingTotalRecords,
    required this.tableDeltas,
    required this.unsyncedOutboxCount,
    required this.lastLocalTransactionDate,
    required this.backupTimestamp,
    required this.hasDataLossRisk,
    required this.warningMessages,
  });

  /// Metadata manifest of the incoming backup package.
  final BackupManifest incomingManifest;

  /// Active dealer tenant ID.
  final String currentDealerId;

  /// Active dealer business name.
  final String currentDealerBusinessName;

  /// Total entity count currently residing in the local database.
  final int currentTotalRecords;

  /// Total entity count declared in incoming backup package.
  final int incomingTotalRecords;

  /// Delta breakdown per table.
  final List<TableDelta> tableDeltas;

  /// Count of unsent offline events in `sync_outbox`.
  final int unsyncedOutboxCount;

  /// Latest timestamp of committed local activity if available.
  final DateTime? lastLocalTransactionDate;

  /// UTC timestamp when incoming backup was created.
  final DateTime backupTimestamp;

  /// True if replacing local database risks losing unpushed outbox events or newer local edits.
  final bool hasDataLossRisk;

  /// Detailed human-readable warning messages about potential data loss.
  final List<String> warningMessages;
}

/// Result of an atomic live database restore execution (CT-087).
///
/// Acceptance criteria:
/// - Corrupt/foreign backup cannot replace local state.
/// - Prior state is preserved in a local pre-restore safety snapshot.
/// - Complete transaction verification ensures double-entry journal balance.
class RestoreExecutionResult {
  const RestoreExecutionResult({
    required this.isSuccess,
    this.preRestoreSafetyBackupPath,
    required this.recordsRestored,
    required this.restoredTableCounts,
    required this.glTotalDebitsPaisa,
    required this.glTotalCreditsPaisa,
    required this.glIsBalanced,
    required this.completedAt,
    this.reconciliationReport,
    this.errorMessage,
  });

  /// True if database was atomically replaced, all entities hydrated, and journal balanced.
  final bool isSuccess;

  /// File path of the automatically created safety snapshot before restoration began.
  final String? preRestoreSafetyBackupPath;

  /// Total rows restored into live database.
  final int recordsRestored;

  /// Map of table names to counts restored.
  final Map<String, int> restoredTableCounts;

  /// Total debits in paisa queried from restored journal lines.
  final int glTotalDebitsPaisa;

  /// Total credits in paisa queried from restored journal lines.
  final int glTotalCreditsPaisa;

  /// Confirms that debit and credit balances in live database are 100% equal.
  final bool glIsBalanced;

  /// Completion timestamp.
  final DateTime completedAt;

  /// Reconciliation report coordinating outbox events, watermarks, and sequences (CT-088).
  final RestoreReconciliationReport? reconciliationReport;

  /// Error message if restore failed or was rolled back.
  final String? errorMessage;
}
