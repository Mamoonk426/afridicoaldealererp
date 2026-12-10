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

/// Expense voucher header (paid or on-account direct expenses, plus paid general expenses).
class ExpenseVouchers extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().unique()();
  TextColumn get dealerId => text()();
  TextColumn get accountId => text().nullable().references(BankAccounts, #id)();
  TextColumn get settlementMode =>
      text().withDefault(const Constant('paid'))();
  TextColumn get payeePartyId => text().nullable().references(Parties, #id)();
  IntColumn get totalAmountPaisa => integer()();
  TextColumn get expenseDate => text()(); // YYYY-MM-DD
  TextColumn get description => text().nullable()();
  BoolColumn get isReversed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (settlement_mode IN ('paid', 'on_account'))",
    "CHECK ((settlement_mode = 'paid' AND account_id IS NOT NULL AND payee_party_id IS NULL) OR (settlement_mode = 'on_account' AND payee_party_id IS NOT NULL AND account_id IS NULL))",
  ];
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
