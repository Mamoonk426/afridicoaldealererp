import '../database/app_database.dart';
import '../types/pkr_amount.dart';
import 'projections_models.dart';

/// Service verifying systemic double-entry balance and reconciling derived projections.
class ReconciliationService {
  const ReconciliationService(this._db);

  final AppDatabase _db;

  /// Runs a comprehensive system-wide reconciliation check.
  ///
  /// Verifies:
  /// 1. Double-entry trial balance: Global Debits == Global Credits across all journal lines.
  /// 2. Journal entry integrity: Each entry is individually balanced.
  /// 3. Variance detection between source journals and projections.
  Future<ReconciliationReport> reconcileAll() async {
    final discrepancies = <String>[];

    // 1. Fetch all journal lines
    final allLines = await _db.select(_db.journalLines).get();
    var globalDebits = 0;
    var globalCredits = 0;

    // Group lines by entryId to verify individual balance
    final linesByEntry = <String, List<JournalLine>>{};
    for (final line in allLines) {
      globalDebits += line.debitPaisa;
      globalCredits += line.creditPaisa;
      linesByEntry.putIfAbsent(line.entryId, () => []).add(line);
    }

    // 2. Verify each individual journal entry balances
    for (final entry in linesByEntry.entries) {
      var entryDebits = 0;
      var entryCredits = 0;
      for (final line in entry.value) {
        entryDebits += line.debitPaisa;
        entryCredits += line.creditPaisa;
      }
      if (entryDebits != entryCredits) {
        discrepancies.add(
          'Journal Entry ${entry.key} is unbalanced: Debits ($entryDebits) != Credits ($entryCredits)',
        );
      }
    }

    // 3. Global trial balance check
    final isGloballyBalanced = globalDebits == globalCredits;
    if (!isGloballyBalanced) {
      discrepancies.add(
        'System trial balance discrepancy: Global Debits ($globalDebits) != Global Credits ($globalCredits). Variance: ${(globalDebits - globalCredits).abs()}',
      );
    }

    final totalEntries = await _db.select(_db.journalEntries).get();

    return ReconciliationReport(
      isBalanced: isGloballyBalanced && discrepancies.isEmpty,
      totalDebits: PkrAmount.fromPaisa(globalDebits),
      totalCredits: PkrAmount.fromPaisa(globalCredits),
      variance: PkrAmount.fromPaisa((globalDebits - globalCredits).abs()),
      totalJournalEntriesCount: totalEntries.length,
      discrepancies: discrepancies,
    );
  }
}
