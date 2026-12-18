import 'package:drift/drift.dart';

/// Append-only audit trail of linked transaction reversals and replacements.
///
/// A row links the original posted transaction to its reversal journal and,
/// when applicable, to the replacement transaction/journal. Rows are inserted
/// atomically with the corresponding financial command and are never edited to
/// rewrite history.
class TransactionCorrections extends Table {
  TextColumn get id => text()();
  TextColumn get dealerId => text().nullable()();
  TextColumn get transactionType => text()();
  TextColumn get originalTransactionId => text()();
  TextColumn get originalOperationId => text().nullable()();
  TextColumn get originalJournalEntryId => text().nullable()();
  TextColumn get reversalJournalEntryId => text().nullable()();
  TextColumn get reversalOperationId => text().nullable()();
  TextColumn get replacementTransactionId => text().nullable()();
  TextColumn get replacementOperationId => text().nullable()();
  TextColumn get replacementJournalEntryId => text().nullable()();
  TextColumn get relatedDealId => text().nullable()();
  TextColumn get replacementDealId => text().nullable()();
  TextColumn get reason => text()();
  TextColumn get postingDate => text()();
  TextColumn get status => text().withDefault(const Constant('completed'))();
  TextColumn get previousCorrectionId => text().nullable()();
  TextColumn get replacementSummaryJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
