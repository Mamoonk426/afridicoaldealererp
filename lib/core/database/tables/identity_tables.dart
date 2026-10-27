import 'package:drift/drift.dart';

/// Master dealer identity profile.
class DealerProfiles extends Table {
  TextColumn get id => text()();
  TextColumn get businessName => text().withLength(min: 1, max: 200)();
  TextColumn get contactPhone => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get currency => text().withDefault(const Constant('PKR'))();
  TextColumn get weightUnit => text().withDefault(const Constant('MT'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Device installation profile and sequence counter.
class Devices extends Table {
  TextColumn get id => text()();
  TextColumn get deviceUuid => text().unique()();
  TextColumn get devicePrefix => text().unique()(); // e.g. DSK-01, MOB-01
  IntColumn get nextDealSeq => integer().withDefault(const Constant(1))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Versioned business settings and configurations.
class SystemSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Financial accounting periods and month-close status.
class AccountingPeriods extends Table {
  TextColumn get id => text()();
  TextColumn get periodName => text()(); // e.g. '2026-10'
  TextColumn get startDate => text()(); // YYYY-MM-DD
  TextColumn get endDate => text()(); // YYYY-MM-DD
  BoolColumn get isClosed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get closedAt => dateTime().nullable()();
  TextColumn get closedBy => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
