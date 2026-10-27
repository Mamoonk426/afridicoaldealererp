import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tables/deal_tables.dart';
import 'tables/identity_tables.dart';
import 'tables/master_data_tables.dart';
import 'tables/sync_tables.dart';
import 'tables/voucher_tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [
  // Identity & System
  DealerProfiles,
  Devices,
  SystemSettings,
  AccountingPeriods,
  // Master Data
  Parties,
  Trucks,
  Drivers,
  BankAccounts,
  // Deals & Inventory
  Deals,
  Purchases,
  Sales,
  Weighments,
  VirtualInventoryLots,
  // Vouchers & Double-Entry Ledger
  PaymentVouchers,
  ExpenseVouchers,
  ExpenseLines,
  OwnerDrawings,
  JournalEntries,
  JournalLines,
  // Sync & Audit
  SyncOutbox,
  InboxDedup,
  SyncConflicts,
  AuditLogs,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          // Enforce foreign key constraints in SQLite
          await customStatement('PRAGMA foreign_keys = ON;');
        },
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // Versioned schema upgrades will be defined here
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'afridi_coal_dealer_erp');
  }
}

/// Global provider for accessing the local database instance.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});
