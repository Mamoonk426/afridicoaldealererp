import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../models/postgres_backup_models.dart';
import 'postgres_backup_storage_adapter.dart';

/// Service for managing independent PostgreSQL remote backups (CT-086 / SY-09 / SY-10).
///
/// Invariants:
/// - "A live Supabase database is NOT itself a backup." (PRD-RES-01 / Architecture §11).
/// - Remote snapshot is independently preserved in isolated remote storage.
/// - Validates double-entry general ledger balance (`debits == credits`).
/// - Asserts zero credentials, secret keys, or PIN verifiers are included (SEC-AUTH-02).
class PostgresBackupService {
  PostgresBackupService({
    required this.storageAdapter,
    this.supabaseClient,
    this.appDatabase,
    this.uuid = const Uuid(),
  });

  final PostgresBackupStorageAdapter storageAdapter;
  final SupabaseClient? supabaseClient;
  final AppDatabase? appDatabase;
  final Uuid uuid;

  /// Creates an independent snapshot from PostgreSQL/Supabase database tables for [dealerId].
  ///
  /// Can extract from live Supabase tables or from local synchronized database.
  Future<PostgresBackupPackage> createSnapshot({
    required String dealerId,
    String dealerBusinessName = 'Afridi Coal Traders',
    String retentionTier = 'manual',
  }) async {
    final snapshotId = uuid.v4();
    final now = DateTime.now().toUtc();

    PostgresBackupPayload payload;

    // If SupabaseClient is authenticated and available, extract from remote tables;
    // otherwise fallback to extracting from local synchronized DB.
    if (supabaseClient != null) {
      try {
        payload = await _extractFromSupabase(dealerId);
      } catch (_) {
        if (appDatabase != null) {
          payload = await _extractFromLocalDatabase(dealerId);
        } else {
          rethrow;
        }
      }
    } else if (appDatabase != null) {
      payload = await _extractFromLocalDatabase(dealerId);
    } else {
      payload = const PostgresBackupPayload();
    }

    // Security check: no credential leaks
    final leaks = payload.scanForCredentialLeaks();
    if (leaks.isNotEmpty) {
      throw StateError(
        'Security invariant violation: payload contains credentials: $leaks',
      );
    }

    // Accounting invariant check: GL balance
    final glTotals = payload.calculateJournalTotals();
    if (!glTotals.isBalanced) {
      throw StateError(
        'UnbalancedJournalException: General ledger is unbalanced. Debits=${glTotals.totalDebits}, Credits=${glTotals.totalCredits}.',
      );
    }

    final entityCounts = payload.getEntityCounts();
    final totalRecords = payload.totalRecords;
    final payloadChecksum = PostgresBackupPackage.calculatePayloadChecksum(
      payload,
    );

    final remoteUri =
        'supabase://dealer-backups/$dealerId/$snapshotId.cpg.json';

    final manifest = PostgresBackupSnapshot(
      snapshotId: snapshotId,
      dealerId: dealerId,
      dealerBusinessName: dealerBusinessName,
      createdAt: now,
      schemaVersion: AppDatabase.currentSchemaVersion,
      sourceDatabase: 'supabase_postgresql',
      retentionTier: retentionTier,
      totalRecords: totalRecords,
      entityCounts: entityCounts,
      payloadChecksumSha256: payloadChecksum,
      glTotalDebitsPaisa: glTotals.totalDebits,
      glTotalCreditsPaisa: glTotals.totalCredits,
      glIsBalanced: glTotals.isBalanced,
      remoteStorageUri: remoteUri,
    ).withComputedChecksum();

    final package = PostgresBackupPackage(manifest: manifest, payload: payload);

    // Store in independent remote storage adapter
    await storageAdapter.storeSnapshot(package);

    return package;
  }

  /// Lists all independent remote snapshots for [dealerId].
  Future<List<PostgresBackupSnapshot>> listSnapshots({
    required String dealerId,
  }) {
    return storageAdapter.listSnapshots(dealerId: dealerId);
  }

  /// Fetches an independent remote snapshot package.
  Future<PostgresBackupPackage?> fetchSnapshot({
    required String dealerId,
    required String snapshotId,
  }) {
    return storageAdapter.fetchSnapshot(
      dealerId: dealerId,
      snapshotId: snapshotId,
    );
  }

  /// Deletes an independent remote snapshot.
  Future<bool> deleteSnapshot({
    required String dealerId,
    required String snapshotId,
  }) {
    return storageAdapter.deleteSnapshot(
      dealerId: dealerId,
      snapshotId: snapshotId,
    );
  }

  /// Extracts dealer data from live Supabase tables.
  Future<PostgresBackupPayload> _extractFromSupabase(String dealerId) async {
    final client = supabaseClient!;

    Future<List<Map<String, dynamic>>> queryTable(String table) async {
      try {
        final res = await client.from(table).select().eq('dealer_id', dealerId);
        return (res as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
      } catch (_) {
        return [];
      }
    }

    Map<String, dynamic>? dealerProfile;
    try {
      final res = await client
          .from('dealer_profiles')
          .select()
          .eq('id', dealerId)
          .maybeSingle();
      if (res != null) {
        dealerProfile = Map<String, dynamic>.from(res);
      }
    } catch (_) {}

    final devices = await queryTable('devices');
    final systemSettings = await queryTable('system_settings');
    final accountingPeriods = await queryTable('accounting_periods');
    final parties = await queryTable('parties');
    final trucks = await queryTable('trucks');
    final drivers = await queryTable('drivers');
    final bankAccounts = await queryTable('bank_accounts');
    final deals = await queryTable('deals');
    final paymentVouchers = await queryTable('payment_vouchers');
    final expenseVouchers = await queryTable('expense_vouchers');
    final ownerDrawings = await queryTable('owner_drawings');
    final journalEntries = await queryTable('journal_entries');
    final syncEvents = await queryTable('sync_events');

    // Child tables linked to deals / vouchers / journals
    List<Map<String, dynamic>> purchases = [];
    List<Map<String, dynamic>> sales = [];
    List<Map<String, dynamic>> weighments = [];
    List<Map<String, dynamic>> virtualInventoryLots = [];
    List<Map<String, dynamic>> expenseLines = [];
    List<Map<String, dynamic>> journalLines = [];

    final dealIds = deals
        .map((d) => d['id']?.toString())
        .whereType<String>()
        .toList();
    if (dealIds.isNotEmpty) {
      try {
        final pRes = await client
            .from('purchases')
            .select()
            .inFilter('deal_id', dealIds);
        purchases = (pRes as List)
            .map((r) => Map<String, dynamic>.from(r as Map))
            .toList();
      } catch (_) {}

      try {
        final sRes = await client
            .from('sales')
            .select()
            .inFilter('deal_id', dealIds);
        sales = (sRes as List)
            .map((r) => Map<String, dynamic>.from(r as Map))
            .toList();
      } catch (_) {}

      try {
        final wRes = await client
            .from('weighments')
            .select()
            .inFilter('deal_id', dealIds);
        weighments = (wRes as List)
            .map((r) => Map<String, dynamic>.from(r as Map))
            .toList();
      } catch (_) {}

      try {
        final vRes = await client
            .from('virtual_inventory_lots')
            .select()
            .inFilter('deal_id', dealIds);
        virtualInventoryLots = (vRes as List)
            .map((r) => Map<String, dynamic>.from(r as Map))
            .toList();
      } catch (_) {}
    }

    final expVoucherIds = expenseVouchers
        .map((e) => e['id']?.toString())
        .whereType<String>()
        .toList();
    if (expVoucherIds.isNotEmpty) {
      try {
        final linesRes = await client
            .from('expense_lines')
            .select()
            .inFilter('expense_voucher_id', expVoucherIds);
        expenseLines = (linesRes as List)
            .map((r) => Map<String, dynamic>.from(r as Map))
            .toList();
      } catch (_) {}
    }

    final jEntryIds = journalEntries
        .map((j) => j['id']?.toString())
        .whereType<String>()
        .toList();
    if (jEntryIds.isNotEmpty) {
      try {
        final jLinesRes = await client
            .from('journal_lines')
            .select()
            .inFilter('entry_id', jEntryIds);
        journalLines = (jLinesRes as List)
            .map((r) => Map<String, dynamic>.from(r as Map))
            .toList();
      } catch (_) {}
    }

    return PostgresBackupPayload(
      dealerProfile: dealerProfile,
      devices: devices,
      systemSettings: systemSettings,
      accountingPeriods: accountingPeriods,
      parties: parties,
      trucks: trucks,
      drivers: drivers,
      bankAccounts: bankAccounts,
      deals: deals,
      purchases: purchases,
      sales: sales,
      weighments: weighments,
      virtualInventoryLots: virtualInventoryLots,
      paymentVouchers: paymentVouchers,
      expenseVouchers: expenseVouchers,
      expenseLines: expenseLines,
      ownerDrawings: ownerDrawings,
      journalEntries: journalEntries,
      journalLines: journalLines,
      syncEvents: syncEvents,
    );
  }

  /// Extracts dealer data from local synchronized database.
  Future<PostgresBackupPayload> _extractFromLocalDatabase(
    String dealerId,
  ) async {
    final db = appDatabase!;

    final profileRows = await (db.select(
      db.dealerProfiles,
    )..where((t) => t.id.equals(dealerId))).get();
    final profile = profileRows.isNotEmpty ? profileRows.first : null;
    final devices = await db.select(db.devices).get();
    final settings = await db.select(db.systemSettings).get();
    final periods = await db.select(db.accountingPeriods).get();
    final parties = await (db.select(
      db.parties,
    )..where((t) => t.dealerId.equals(dealerId))).get();
    final trucks = await db.select(db.trucks).get();
    final drivers = await db.select(db.drivers).get();
    final bankAccounts = await (db.select(
      db.bankAccounts,
    )..where((t) => t.dealerId.equals(dealerId))).get();
    final deals = await (db.select(
      db.deals,
    )..where((t) => t.dealerId.equals(dealerId))).get();
    final purchases = await db.select(db.purchases).get();
    final sales = await db.select(db.sales).get();
    final weighments = await db.select(db.weighments).get();
    final virtualLots = await db.select(db.virtualInventoryLots).get();
    final payments = await (db.select(
      db.paymentVouchers,
    )..where((t) => t.dealerId.equals(dealerId))).get();
    final expenses = await (db.select(
      db.expenseVouchers,
    )..where((t) => t.dealerId.equals(dealerId))).get();
    final expenseLines = await db.select(db.expenseLines).get();
    final drawings = await (db.select(
      db.ownerDrawings,
    )..where((t) => t.dealerId.equals(dealerId))).get();
    final jEntries = await db.select(db.journalEntries).get();
    final jLines = await db.select(db.journalLines).get();

    return PostgresBackupPayload(
      dealerProfile: profile?.toJson(),
      devices: devices.map((d) => d.toJson()).toList(),
      systemSettings: settings.map((s) => s.toJson()).toList(),
      accountingPeriods: periods.map((p) => p.toJson()).toList(),
      parties: parties.map((p) => p.toJson()).toList(),
      trucks: trucks.map((t) => t.toJson()).toList(),
      drivers: drivers.map((d) => d.toJson()).toList(),
      bankAccounts: bankAccounts.map((b) => b.toJson()).toList(),
      deals: deals.map((d) => d.toJson()).toList(),
      purchases: purchases.map((p) => p.toJson()).toList(),
      sales: sales.map((s) => s.toJson()).toList(),
      weighments: weighments.map((w) => w.toJson()).toList(),
      virtualInventoryLots: virtualLots.map((v) => v.toJson()).toList(),
      paymentVouchers: payments.map((pv) => pv.toJson()).toList(),
      expenseVouchers: expenses.map((ev) => ev.toJson()).toList(),
      expenseLines: expenseLines.map((el) => el.toJson()).toList(),
      ownerDrawings: drawings.map((od) => od.toJson()).toList(),
      journalEntries: jEntries.map((je) => je.toJson()).toList(),
      journalLines: jLines.map((jl) => jl.toJson()).toList(),
    );
  }
}
