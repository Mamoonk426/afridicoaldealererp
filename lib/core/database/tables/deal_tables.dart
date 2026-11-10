import 'package:drift/drift.dart';

import 'master_data_tables.dart';

/// Root deal transaction aggregate.
class Deals extends Table {
  TextColumn get id => text()();
  TextColumn get dealerId => text()();
  TextColumn get dealNumber => text().unique()(); // Permanent e.g. D-DSK-000001
  TextColumn get devicePrefix => text()();
  IntColumn get localSequence => integer()();
  TextColumn get status =>
      text()(); // 'draft', 'pending_sale', 'completed', 'reversed'
  BoolColumn get isReversed => boolean().withDefault(const Constant(false))();
  TextColumn get reversalReason => text().nullable()();
  TextColumn get reversalDealId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get closedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Exactly one recorded purchase per deal.
class Purchases extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().nullable()();
  TextColumn get dealId => text().references(Deals, #id)();
  TextColumn get supplierPartyId => text().references(Parties, #id)();
  TextColumn get truckId => text().nullable().references(Trucks, #id)();
  TextColumn get driverId => text().nullable().references(Drivers, #id)();
  TextColumn get purchaseDate => text()(); // YYYY-MM-DD
  IntColumn get purchasedWeightKg => integer()(); // kg (1 MT = 1,000 kg)
  IntColumn get ratePaisaPerMt => integer()(); // Paisa per MT
  IntColumn get totalAmountPaisa => integer()(); // Paisa
  TextColumn get mineName => text().nullable()();
  TextColumn get stagedExpensesJson => text().nullable()();
  TextColumn get status => text()(); // 'draft', 'posted', 'reversed'
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// At most one active finalized sale per deal.
class Sales extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().nullable()();
  TextColumn get dealId => text().references(Deals, #id)();
  TextColumn get customerPartyId => text().references(Parties, #id)();
  TextColumn get saleDate => text()(); // YYYY-MM-DD
  IntColumn get soldWeightKg => integer()(); // kg
  IntColumn get ratePaisaPerMt => integer()(); // Paisa per MT
  IntColumn get totalAmountPaisa => integer()(); // Paisa
  TextColumn get mineNo => text().nullable()();
  TextColumn get status => text()(); // 'draft', 'finalized', 'reversed'
  TextColumn get paymentStatus => text()(); // 'unpaid', 'partial', 'paid'
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Physical weighbridge records for gross, tare, net and shortage.
class Weighments extends Table {
  TextColumn get id => text()();
  TextColumn get dealId => text().references(Deals, #id)();
  IntColumn get grossWeightKg => integer().nullable()();
  IntColumn get tareWeightKg => integer().nullable()();
  IntColumn get netWeightKg => integer()();
  IntColumn get shortageKg => integer().withDefault(const Constant(0))();
  TextColumn get weighmentDate => text()(); // YYYY-MM-DD
  TextColumn get scaleName => text().nullable()();
  TextColumn get slipNumber => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Physical destination delivery confirmation events (CT-062).
class Deliveries extends Table {
  TextColumn get id => text()();
  TextColumn get dealId => text().references(Deals, #id)();
  IntColumn get deliveredWeightKg => integer()();
  IntColumn get shortageKg => integer().withDefault(const Constant(0))();
  TextColumn get deliveryDate => text()(); // YYYY-MM-DD
  TextColumn get status =>
      text()(); // 'confirmed', 'delivered_with_shortage', 'partial', 'rejected'
  TextColumn get receiverName => text().nullable()();
  TextColumn get destinationLocation => text().nullable()();
  TextColumn get receivingSlipNumber => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get confirmedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Virtual coal inventory lot tracked per truckload.
class VirtualInventoryLots extends Table {
  TextColumn get id => text()();
  TextColumn get dealId => text().references(Deals, #id)();
  IntColumn get weightKg => integer()();
  IntColumn get costBasisPaisa => integer()();
  BoolColumn get isReleased => boolean().withDefault(const Constant(false))();
  DateTimeColumn get releasedAt => dateTime().nullable()();
  IntColumn get cogsAmountPaisa => integer().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
