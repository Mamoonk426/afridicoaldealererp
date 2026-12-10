import 'package:drift/drift.dart';

/// Unified party directory (Suppliers, Customers, Transporters, Miners).
class Parties extends Table {
  TextColumn get id => text()();
  TextColumn get dealerId => text()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get normalizedName => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isSupplier => boolean().withDefault(const Constant(false))();
  BoolColumn get isCustomer => boolean().withDefault(const Constant(false))();
  BoolColumn get isTransporter =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isMiner => boolean().withDefault(const Constant(false))();
  BoolColumn get isServiceProvider =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Reusable truck registry.
class Trucks extends Table {
  TextColumn get id => text()();
  TextColumn get plateNumber => text().unique()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Reusable driver registry.
class Drivers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get phone => text().nullable()();
  TextColumn get cnic => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Owned financial accounts (Single system Cash in Hand + multiple Bank accounts).
class BankAccounts extends Table {
  TextColumn get id => text()();
  TextColumn get dealerId => text()();
  TextColumn get accountType => text()(); // 'CASH' or 'BANK'
  TextColumn get accountLabel => text().withLength(min: 1, max: 100)();
  TextColumn get bankName => text().nullable()();
  TextColumn get accountNumber => text().nullable()();
  TextColumn get iban => text().nullable()();
  TextColumn get branchName => text().nullable()();
  BoolColumn get isSystemCash => boolean().withDefault(const Constant(false))();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
