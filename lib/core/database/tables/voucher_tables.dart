import 'package:drift/drift.dart';

import 'deal_tables.dart';
import 'master_data_tables.dart';

/// Payment transactions (Party payments made, Party receipts received, Internal transfers).
class PaymentVouchers extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().unique()();
  TextColumn get dealerId => text()();
  TextColumn get voucherType => text()(); // 'party_payment_made', 'party_receipt_received', 'internal_transfer'
  @ReferenceName('sourceVouchers')
  TextColumn get accountId => text().references(BankAccounts, #id)();

  @ReferenceName('destinationVouchers')
  TextColumn get destinationAccountId =>
      text().nullable().references(BankAccounts, #id)();
  TextColumn get partyId => text().nullable().references(Parties, #id)();
  TextColumn get dealId =>
      text().nullable().references(Deals, #id)(); // Optional deal reference
  IntColumn get amountPaisa => integer()();
  TextColumn get paymentDate => text()(); // YYYY-MM-DD
  TextColumn get notes => text().nullable()();
  BoolColumn get isReversed => boolean().withDefault(const Constant(false))();
  TextColumn get reversalOfId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Paid general operating expense voucher header.
class ExpenseVouchers extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().unique()();
  TextColumn get dealerId => text()();
  TextColumn get accountId => text().references(BankAccounts, #id)();
  IntColumn get totalAmountPaisa => integer()();
  TextColumn get expenseDate => text()(); // YYYY-MM-DD
  TextColumn get description => text().nullable()();
  BoolColumn get isReversed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Itemized expense lines with optional direct deal attribution.
class ExpenseLines extends Table {
  TextColumn get id => text()();
  TextColumn get expenseVoucherId => text().references(ExpenseVouchers, #id)();
  TextColumn get category => text()();
  TextColumn get dealId => text().nullable().references(Deals, #id)();
  IntColumn get amountPaisa => integer()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Personal drawings by owner (direct equity reduction, never operating expense).
class OwnerDrawings extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().unique()();
  TextColumn get dealerId => text()();
  TextColumn get accountId => text().references(BankAccounts, #id)();
  IntColumn get amountPaisa => integer()();
  TextColumn get drawingDate => text()(); // YYYY-MM-DD
  TextColumn get notes => text().nullable()();
  BoolColumn get isReversed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Double-entry journal header.
class JournalEntries extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().unique()();
  TextColumn get accountingDate => text()(); // YYYY-MM-DD
  TextColumn get memo => text().nullable()();
  TextColumn get reversalOfEntryId => text().nullable()();
  BoolColumn get isReversed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Double-entry journal line legs (balanced debits and credits).
class JournalLines extends Table {
  TextColumn get id => text()();
  TextColumn get entryId => text().references(JournalEntries, #id)();
  TextColumn get accountId => text().nullable().references(BankAccounts, #id)();
  TextColumn get partyId => text().nullable().references(Parties, #id)();
  TextColumn get accountType =>
      text()(); // 'asset', 'liability', 'equity', 'revenue', 'expense'
  IntColumn get debitPaisa => integer().withDefault(const Constant(0))();
  IntColumn get creditPaisa => integer().withDefault(const Constant(0))();
  TextColumn get memo => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
