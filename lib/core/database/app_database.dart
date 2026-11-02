import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tables/deal_tables.dart';
import 'tables/identity_tables.dart';
import 'tables/master_data_tables.dart';
import 'tables/sync_tables.dart';
import 'tables/voucher_tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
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
  ],
)
class AppDatabase extends _$AppDatabase {
  static const currentSchemaVersion = 6;

  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => currentSchemaVersion;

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
      if (from < 2 && !await _tableExists('deliveries')) {
        await m.createTable(deliveries);
      }
      if (from < 3) {
        await _addMissingSyncOutboxColumns(m);
      }
      if (from < 4) {
        await _createMissingSyncSupportTables(m);
      }
      if (from < 5) {
        if (!await _purchaseColumnExists('staged_expenses_json')) {
          await m.addColumn(purchases, purchases.stagedExpensesJson);
        }
      }
      if (from < 6) {
        // CT-094: Mutable record sync (offline edit & deletion synchronization).
        // All required tables (sync_watermarks, inbox_dedup, sync_conflicts,
        // sync_dependency_queue, audit_logs) were created in the v4 migration.
        // This guard is idempotent: _createMissingSyncSupportTables checks each
        // table individually before creating, so running it again is safe.
        await _createMissingSyncSupportTables(m);
      }
    },
  );

  Future<void> _addMissingSyncOutboxColumns(Migrator m) async {
    if (!await _tableExists('sync_outbox')) {
      await m.createTable(syncOutbox);
      return;
    }
    if (!await _syncOutboxColumnExists('payload_hash')) {
      await m.addColumn(syncOutbox, syncOutbox.payloadHash);
    }
    if (!await _syncOutboxColumnExists('status')) {
      await m.addColumn(syncOutbox, syncOutbox.status);
    }
    if (!await _syncOutboxColumnExists('retry_count')) {
      await m.addColumn(syncOutbox, syncOutbox.retryCount);
    }
    if (!await _syncOutboxColumnExists('last_error')) {
      await m.addColumn(syncOutbox, syncOutbox.lastError);
    }
    if (!await _syncOutboxColumnExists('next_retry_at')) {
      await m.addColumn(syncOutbox, syncOutbox.nextRetryAt);
    }
    if (!await _syncOutboxColumnExists('dealer_id')) {
      await m.addColumn(syncOutbox, syncOutbox.dealerId);
    }
    if (!await _syncOutboxColumnExists('device_id')) {
      await m.addColumn(syncOutbox, syncOutbox.deviceId);
    }
    if (!await _syncOutboxColumnExists('schema_version')) {
      await m.addColumn(syncOutbox, syncOutbox.schemaVersion);
    }
    if (!await _syncOutboxColumnExists('synced_at')) {
      await m.addColumn(syncOutbox, syncOutbox.syncedAt);
    }
    if (!await _syncOutboxColumnExists('remote_commit_id')) {
      await m.addColumn(syncOutbox, syncOutbox.remoteCommitId);
    }
    if (!await _syncOutboxColumnExists('remote_ack_json')) {
      await m.addColumn(syncOutbox, syncOutbox.remoteAckJson);
    }
  }

  Future<void> _createMissingSyncSupportTables(Migrator m) async {
    if (!await _tableExists('sync_watermarks')) {
      await m.createTable(syncWatermarks);
    }
    if (!await _tableExists('inbox_dedup')) {
      await m.createTable(inboxDedup);
    }
    if (!await _tableExists('sync_conflicts')) {
      await m.createTable(syncConflicts);
    }
    if (!await _tableExists('sync_dependency_queue')) {
      await m.createTable(syncDependencyQueue);
    }
    if (!await _tableExists('audit_logs')) {
      await m.createTable(auditLogs);
    }
  }

  Future<bool> _syncOutboxColumnExists(String columnName) async {
    final result = await customSelect(
      "SELECT 1 FROM pragma_table_info('sync_outbox') "
      'WHERE name = ? LIMIT 1',
      variables: [Variable<String>(columnName)],
    ).get();
    return result.isNotEmpty;
  }

  Future<bool> _purchaseColumnExists(String columnName) async {
    final result = await customSelect(
      "SELECT 1 FROM pragma_table_info('purchases') WHERE name = ? LIMIT 1",
      variables: [Variable<String>(columnName)],
    ).get();
    return result.isNotEmpty;
  }

  Future<bool> _tableExists(String tableName) async {
    final result = await customSelect(
      'SELECT 1 FROM sqlite_master WHERE type = ? AND name = ? LIMIT 1',
      variables: [Variable<String>('table'), Variable<String>(tableName)],
    ).get();
    return result.isNotEmpty;
  }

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
