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
  Deliveries,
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
  SyncWatermarks,
  InboxDedup,
  SyncConflicts,
  SyncDependencyQueue,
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
          // CT-027: one system Cash in Hand account per dealer, even if a
          // future code path writes directly through the local database.
          await customStatement(
            'CREATE UNIQUE INDEX IF NOT EXISTS idx_bank_accounts_one_cash_per_dealer '
            'ON bank_accounts (dealer_id) WHERE is_system_cash = 1;',
          );
          // CT-042: posted journals are append-only. Corrections must be
          // represented by a linked reversal journal, never by mutating or
          // deleting the original entry or its lines.
          await customStatement('''
            CREATE TRIGGER IF NOT EXISTS prevent_journal_entries_update
            BEFORE UPDATE ON journal_entries
            BEGIN
              SELECT RAISE(ABORT, 'Posted journal entries are immutable; post a linked reversal.');
            END;
          ''');
          await customStatement('''
            CREATE TRIGGER IF NOT EXISTS prevent_journal_entries_delete
            BEFORE DELETE ON journal_entries
            BEGIN
              SELECT RAISE(ABORT, 'Posted journal entries are immutable; post a linked reversal.');
            END;
          ''');
          await customStatement('''
            CREATE TRIGGER IF NOT EXISTS prevent_journal_lines_update
            BEFORE UPDATE ON journal_lines
            BEGIN
              SELECT RAISE(ABORT, 'Posted journal lines are immutable; post a linked reversal.');
            END;
          ''');
          await customStatement('''
            CREATE TRIGGER IF NOT EXISTS prevent_journal_lines_delete
            BEFORE DELETE ON journal_lines
            BEGIN
              SELECT RAISE(ABORT, 'Posted journal lines are immutable; post a linked reversal.');
            END;
          ''');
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
