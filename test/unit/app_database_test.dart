import 'dart:io';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('AppDatabase CT-005 Acceptance Tests', () {
    late AppDatabase db;

    setUp(() {
      // Create a fresh in-memory database for each test
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('schema version is 8 and PRAGMA foreign_keys is ON', () async {
      expect(db.schemaVersion, 8);

      // Verify PRAGMA foreign_keys is active
      final fkResult = await db
          .customSelect('PRAGMA foreign_keys;')
          .getSingle();
      expect(fkResult.data['foreign_keys'], 1);

      final purchaseColumns = await db
          .customSelect("SELECT name FROM pragma_table_info('purchases')")
          .get();
      final saleColumns = await db
          .customSelect("SELECT name FROM pragma_table_info('sales')")
          .get();
      final partyColumns = await db
          .customSelect("SELECT name FROM pragma_table_info('parties')")
          .get();
      final expenseColumns = await db
          .customSelect("SELECT name FROM pragma_table_info('expense_vouchers')")
          .get();
      expect(
        purchaseColumns.map((row) => row.data['name']),
        contains('operation_id'),
      );
      expect(
        saleColumns.map((row) => row.data['name']),
        contains('operation_id'),
      );
      expect(
        partyColumns.map((row) => row.data['name']),
        contains('is_service_provider'),
      );
      expect(
        expenseColumns.map((row) => row.data['name']),
        containsAll(['settlement_mode', 'payee_party_id']),
      );
    });

    test(
      'v4 upgrade adds staged purchase expenses without losing drafts',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'purchase_expense_migration',
        );
        final dbFile = File('${tempDir.path}/migration.sqlite');
        final now = DateTime.now();
        var persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        await persistentDb
            .into(persistentDb.parties)
            .insert(
              PartiesCompanion.insert(
                id: 'supplier-1',
                dealerId: 'dealer-1',
                name: 'Existing Supplier',
                normalizedName: 'existing supplier',
                createdAt: now,
                updatedAt: now,
              ),
            );
        await persistentDb
            .into(persistentDb.deals)
            .insert(
              DealsCompanion.insert(
                id: 'deal-1',
                dealerId: 'dealer-1',
                dealNumber: 'D-TST-000001',
                devicePrefix: 'TST',
                localSequence: 1,
                status: 'draft',
                createdAt: now,
                updatedAt: now,
              ),
            );
        await persistentDb
            .into(persistentDb.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'purchase-1',
                dealId: 'deal-1',
                supplierPartyId: 'supplier-1',
                purchaseDate: '2026-10-31',
                purchasedWeightKg: 20000,
                ratePaisaPerMt: 1000000,
                totalAmountPaisa: 20000000,
                status: 'draft',
                createdAt: now,
              ),
            );
        await persistentDb.customStatement(
          'ALTER TABLE purchases DROP COLUMN staged_expenses_json',
        );
        await persistentDb.customStatement('PRAGMA user_version = 4');
        await persistentDb.close();

        persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        final purchase = await persistentDb
            .select(persistentDb.purchases)
            .getSingle();
        expect(purchase.id, 'purchase-1');
        expect(purchase.purchasedWeightKg, 20000);
        expect(purchase.stagedExpensesJson, equals(null));
        await persistentDb.close();
        tempDir.deleteSync(recursive: true);
      },
    );

    test(
      'v6 upgrade backfills purchase and sale posting operation identities',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'deal_operation_migration',
        );
        final dbFile = File('${tempDir.path}/migration.sqlite');
        final now = DateTime(2026, 11, 10);
        var persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));

        for (final party in [
          ('supplier-7', 'Supplier Seven'),
          ('customer-7', 'Customer Seven'),
        ]) {
          await persistentDb
              .into(persistentDb.parties)
              .insert(
                PartiesCompanion.insert(
                  id: party.$1,
                  dealerId: 'dealer-7',
                  name: party.$2,
                  normalizedName: party.$2.toLowerCase(),
                  createdAt: now,
                  updatedAt: now,
                ),
              );
        }
        await persistentDb
            .into(persistentDb.deals)
            .insert(
              DealsCompanion.insert(
                id: 'deal-7',
                dealerId: 'dealer-7',
                dealNumber: 'D-TST-000007',
                devicePrefix: 'TST',
                localSequence: 7,
                status: 'completed',
                createdAt: now,
                updatedAt: now,
              ),
            );
        await persistentDb
            .into(persistentDb.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'purchase-7',
                dealId: 'deal-7',
                supplierPartyId: 'supplier-7',
                purchaseDate: '2026-11-09',
                purchasedWeightKg: 10000,
                ratePaisaPerMt: 3000000,
                totalAmountPaisa: 30000000,
                status: 'posted',
                createdAt: now,
              ),
            );
        await persistentDb
            .into(persistentDb.sales)
            .insert(
              SalesCompanion.insert(
                id: 'sale-7',
                dealId: 'deal-7',
                customerPartyId: 'customer-7',
                saleDate: '2026-11-10',
                soldWeightKg: 10000,
                ratePaisaPerMt: 4000000,
                totalAmountPaisa: 40000000,
                status: 'finalized',
                paymentStatus: 'unpaid',
                createdAt: now,
              ),
            );
        await persistentDb
            .into(persistentDb.journalEntries)
            .insert(
              JournalEntriesCompanion.insert(
                id: '11111111-1111-4111-8111-111111111117',
                operationId: '21111111-1111-4111-8111-111111111117',
                accountingDate: '2026-11-09',
                memo: const Value('Purchase confirmation: D-TST-000007'),
                createdAt: now,
              ),
            );
        await persistentDb
            .into(persistentDb.journalEntries)
            .insert(
              JournalEntriesCompanion.insert(
                id: '31111111-1111-4111-8111-111111111117',
                operationId: '41111111-1111-4111-8111-111111111117',
                accountingDate: '2026-11-10',
                memo: const Value('Sale finalization: D-TST-000007'),
                createdAt: now,
              ),
            );
        await persistentDb.customStatement(
          'ALTER TABLE purchases DROP COLUMN operation_id',
        );
        await persistentDb.customStatement(
          'ALTER TABLE sales DROP COLUMN operation_id',
        );
        await persistentDb.customStatement('PRAGMA user_version = 6');
        await persistentDb.close();

        persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        expect(
          (await persistentDb.select(persistentDb.purchases).getSingle())
              .operationId,
          '21111111-1111-4111-8111-111111111117',
        );
        expect(
          (await persistentDb.select(persistentDb.sales).getSingle())
              .operationId,
          '41111111-1111-4111-8111-111111111117',
        );

        await persistentDb.close();
        tempDir.deleteSync(recursive: true);
      },
    );

    test('enforces foreign key constraints on purchases referencing deals and parties', () async {
      // Attempting to insert a purchase without existing deal and party must fail
      expect(() async {
        await db
            .into(db.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'purch-001',
                dealId: 'non-existent-deal',
                supplierPartyId: 'non-existent-party',
                purchaseDate: '2026-10-27',
                purchasedWeightKg: 42000,
                ratePaisaPerMt: 3500000,
                totalAmountPaisa: 147000000,
                status: 'draft',
                createdAt: DateTime.now(),
              ),
            );
      }, throwsA(isA<SqliteException>()));
    });

    test('allows historical sales but rejects a second active sale', () async {
      final now = DateTime.now();
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: 'sale-customer',
              dealerId: 'dealer-1',
              name: 'Customer',
              normalizedName: 'customer',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: 'resale-deal',
              dealerId: 'dealer-1',
              dealNumber: 'D-TST-000001',
              devicePrefix: 'TST',
              localSequence: 1,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
            ),
          );

      SalesCompanion sale(String id, String status) => SalesCompanion.insert(
        id: id,
        dealId: 'resale-deal',
        customerPartyId: 'sale-customer',
        saleDate: '2026-11-20',
        soldWeightKg: 20000,
        ratePaisaPerMt: 4000000,
        totalAmountPaisa: 80000000,
        status: status,
        paymentStatus: 'unpaid',
        createdAt: now,
      );

      await db.into(db.sales).insert(sale('first-sale', 'finalized'));
      await expectLater(
        db.into(db.sales).insert(sale('duplicate-sale', 'finalized')),
        throwsA(isA<SqliteException>()),
      );
      await (db.update(db.sales)..where((s) => s.id.equals('first-sale')))
          .write(const SalesCompanion(status: Value('reversed')));
      await db.into(db.sales).insert(sale('second-sale', 'finalized'));
      await db.into(db.sales).insert(sale('older-sale', 'reversed'));
      await expectLater(
        db.into(db.sales).insert(sale('duplicate-draft', 'draft')),
        throwsA(isA<SqliteException>()),
      );
      final rows = await db.select(db.sales).get();
      expect(rows.length, 3);
      expect(rows.where((s) => s.status == 'finalized').length, 1);
      expect(rows.where((s) => s.status == 'reversed').length, 2);
    });

    test('enforces unique constraint on deals.deal_number', () async {
      final now = DateTime.now();

      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: 'deal-uuid-1',
              dealerId: 'dealer-001',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK-01',
              localSequence: 1,
              status: 'pending_sale',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Attempting duplicate dealNumber must fail
      expect(() async {
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: 'deal-uuid-2',
                dealerId: 'dealer-001',
                dealNumber: 'D-DSK-000001', // duplicate
                devicePrefix: 'DSK-01',
                localSequence: 2,
                status: 'draft',
                createdAt: now,
                updatedAt: now,
              ),
            );
      }, throwsA(isA<SqliteException>()));
    });

    test('enforces unique constraint on devices.device_prefix and truck.plate_number', () async {
      final now = DateTime.now();

      await db
          .into(db.devices)
          .insert(
            DevicesCompanion.insert(
              id: 'dev-1',
              deviceUuid: 'uuid-1',
              devicePrefix: 'DSK-01',
              createdAt: now,
            ),
          );

      expect(() async {
        await db
            .into(db.devices)
            .insert(
              DevicesCompanion.insert(
                id: 'dev-2',
                deviceUuid: 'uuid-2',
                devicePrefix: 'DSK-01', // duplicate prefix
                createdAt: now,
              ),
            );
      }, throwsA(isA<SqliteException>()));

      await db
          .into(db.trucks)
          .insert(
            TrucksCompanion.insert(
              id: 'trk-1',
              plateNumber: 'PKS-8822',
              createdAt: now,
            ),
          );

      expect(() async {
        await db
            .into(db.trucks)
            .insert(
              TrucksCompanion.insert(
                id: 'trk-2',
                plateNumber: 'PKS-8822', // duplicate plate
                createdAt: now,
              ),
            );
      }, throwsA(isA<SqliteException>()));
    });

    test('full relational deal lifecycle insert and query', () async {
      final now = DateTime.now();

      // 1. Create Party (Supplier)
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: 'party-supp-1',
              dealerId: 'dealer-1',
              name: 'Quetta Coal Supply Co',
              normalizedName: 'quetta coal supply co',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // 2. Create Truck and Driver
      await db
          .into(db.trucks)
          .insert(
            TrucksCompanion.insert(
              id: 'truck-1',
              plateNumber: 'TK-9921',
              createdAt: now,
            ),
          );
      await db
          .into(db.drivers)
          .insert(
            DriversCompanion.insert(
              id: 'driver-1',
              name: 'Sher Khan',
              phone: const Value('03001234567'),
              createdAt: now,
            ),
          );

      // 3. Create Deal
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: 'deal-1',
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK-01',
              localSequence: 1,
              status: 'pending_sale',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // 4. Create Purchase
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'purch-1',
              dealId: 'deal-1',
              supplierPartyId: 'party-supp-1',
              truckId: const Value('truck-1'),
              driverId: const Value('driver-1'),
              purchaseDate: '2026-10-27',
              purchasedWeightKg: 45000,
              ratePaisaPerMt: 3500000,
              totalAmountPaisa: 157500000,
              status: 'posted',
              createdAt: now,
            ),
          );

      // 5. Query and verify relations
      final queriedDeal = await (db.select(
        db.deals,
      )..where((tbl) => tbl.id.equals('deal-1'))).getSingle();
      expect(queriedDeal.dealNumber, 'D-DSK-000001');
      expect(queriedDeal.status, 'pending_sale');

      final queriedPurchase = await (db.select(
        db.purchases,
      )..where((tbl) => tbl.dealId.equals('deal-1'))).getSingle();
      expect(queriedPurchase.purchasedWeightKg, 45000);
      expect(queriedPurchase.totalAmountPaisa, 157500000);
      expect(queriedPurchase.supplierPartyId, 'party-supp-1');
    });

    test('offline restart retains committed data on disk', () async {
      final tempDir = Directory.systemTemp.createTempSync('drift_restart_test');
      final dbFile = File('${tempDir.path}/restart_test.sqlite');

      final now = DateTime.now();

      // Step 1: Open file database, write dealer and outbox data, close connection
      var persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
      await persistentDb
          .into(persistentDb.dealerProfiles)
          .insert(
            DealerProfilesCompanion.insert(
              id: 'dealer-afridi-1',
              businessName: 'Afridi Coal Traders',
              contactPhone: const Value('+92-300-9876543'),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await persistentDb
          .into(persistentDb.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'outbox-1',
              operationId: 'op-uuid-101',
              aggregateType: 'DEAL',
              aggregateId: 'deal-uuid-1',
              eventType: 'DEAL_PURCHASE_COMMITTED',
              payloadJson: '{"dealId":"deal-uuid-1"}',
              createdAt: now,
            ),
          );
      await persistentDb.close();

      // Step 2: Reopen database from same file (simulating app restart)
      persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));

      final loadedDealer = await persistentDb
          .select(persistentDb.dealerProfiles)
          .getSingle();
      expect(loadedDealer.id, 'dealer-afridi-1');
      expect(loadedDealer.businessName, 'Afridi Coal Traders');
      expect(loadedDealer.currency, 'PKR');
      expect(loadedDealer.weightUnit, 'MT');

      final loadedOutbox = await persistentDb
          .select(persistentDb.syncOutbox)
          .getSingle();
      expect(loadedOutbox.operationId, 'op-uuid-101');
      expect(loadedOutbox.status, 'pending');
      expect(loadedOutbox.retryCount, 0);

      await persistentDb.close();
      tempDir.deleteSync(recursive: true);
    });

    test(
      'v1 upgrade creates deliveries without losing existing data',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'drift_delivery_migration_test',
        );
        final dbFile = File('${tempDir.path}/migration_test.sqlite');
        final now = DateTime.now();

        var persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        await persistentDb
            .into(persistentDb.deals)
            .insert(
              DealsCompanion.insert(
                id: 'existing-deal',
                dealerId: 'dealer-1',
                dealNumber: 'D-DSK-000001',
                devicePrefix: 'DSK',
                localSequence: 1,
                status: 'completed',
                createdAt: now,
                updatedAt: now,
              ),
            );

        // Reproduce an installed v1 database created before Deliveries existed.
        await persistentDb.customStatement('DROP TABLE deliveries');
        await persistentDb.customStatement('PRAGMA user_version = 1');
        await persistentDb.close();

        persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        expect(
          (await persistentDb.select(persistentDb.deals).getSingle()).id,
          'existing-deal',
        );
        await persistentDb
            .into(persistentDb.deliveries)
            .insert(
              DeliveriesCompanion.insert(
                id: 'delivery-1',
                dealId: 'existing-deal',
                deliveredWeightKg: 28000,
                deliveryDate: '2026-10-30',
                status: 'confirmed',
                confirmedAt: now,
                createdAt: now,
              ),
            );
        expect(
          (await persistentDb.select(persistentDb.deliveries).getSingle()).id,
          'delivery-1',
        );

        await persistentDb.close();
        tempDir.deleteSync(recursive: true);
      },
    );

    test(
      'v2 upgrade repairs legacy sync_outbox columns and keeps queued rows',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'drift_outbox_migration_test',
        );
        final dbFile = File('${tempDir.path}/migration_test.sqlite');
        final now = DateTime.now();

        var persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        await persistentDb
            .into(persistentDb.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'legacy-outbox-1',
                operationId: 'legacy-operation-1',
                aggregateType: 'DELIVERY',
                aggregateId: 'delivery-1',
                eventType: 'DELIVERY_CONFIRMED',
                payloadJson: '{"deliveryId":"delivery-1"}',
                createdAt: now,
              ),
            );

        for (final column in [
          'payload_hash',
          'dealer_id',
          'device_id',
          'schema_version',
          'remote_commit_id',
          'remote_ack_json',
        ]) {
          await persistentDb.customStatement(
            'ALTER TABLE sync_outbox DROP COLUMN $column',
          );
        }
        await persistentDb.customStatement('PRAGMA user_version = 2');
        await persistentDb.close();

        persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        final legacyRow = await persistentDb
            .select(persistentDb.syncOutbox)
            .getSingle();
        expect(legacyRow.operationId, 'legacy-operation-1');
        expect(legacyRow.payloadHash, '');

        await persistentDb
            .into(persistentDb.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'new-outbox-2',
                operationId: 'new-operation-2',
                aggregateType: 'DELIVERY',
                aggregateId: 'delivery-2',
                eventType: 'DELIVERY_CONFIRMED',
                payloadJson: '{"deliveryId":"delivery-2"}',
                payloadHash: const Value('sha256-value'),
                dealerId: const Value('dealer-1'),
                deviceId: const Value('device-1'),
                schemaVersion: const Value(1),
                createdAt: now,
              ),
            );
        expect(
          await persistentDb
              .select(persistentDb.syncOutbox)
              .get()
              .then((rows) => rows.length),
          2,
        );

        await persistentDb.close();
        tempDir.deleteSync(recursive: true);
      },
    );

    test('v3 upgrade creates all missing sync support tables', () async {
      final tempDir = Directory.systemTemp.createTempSync(
        'drift_sync_tables_migration_test',
      );
      final dbFile = File('${tempDir.path}/migration_test.sqlite');
      final now = DateTime.now();

      var persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
      await persistentDb
          .into(persistentDb.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'preserved-outbox',
              operationId: 'preserved-operation',
              aggregateType: 'DELIVERY',
              aggregateId: 'delivery-1',
              eventType: 'DELIVERY_CONFIRMED',
              payloadJson: '{}',
              createdAt: now,
            ),
          );
      for (final table in [
        'sync_watermarks',
        'inbox_dedup',
        'sync_conflicts',
        'sync_dependency_queue',
        'audit_logs',
      ]) {
        await persistentDb.customStatement('DROP TABLE $table');
      }
      await persistentDb.customStatement('PRAGMA user_version = 3');
      await persistentDb.close();

      persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
      expect(
        (await persistentDb.select(persistentDb.syncOutbox).getSingle())
            .operationId,
        'preserved-operation',
      );
      expect(
        await persistentDb.select(persistentDb.syncWatermarks).get(),
        isEmpty,
      );
      await persistentDb
          .into(persistentDb.syncWatermarks)
          .insert(
            SyncWatermarksCompanion.insert(
              streamName: 'cloud_pull',
              updatedAt: now,
            ),
          );
      expect(
        (await persistentDb.select(persistentDb.syncWatermarks).getSingle())
            .streamName,
        'cloud_pull',
      );

      final restoredTables = await persistentDb
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name IN ('sync_watermarks', 'inbox_dedup', 'sync_conflicts', "
            "'sync_dependency_queue', 'audit_logs')",
          )
          .get();
      expect(restoredTables, hasLength(5));

      await persistentDb.close();
      tempDir.deleteSync(recursive: true);
    });

    test('vouchers, double-entry journals and accounts adhere to schema invariants', () async {
      final now = DateTime.now();

      // Create Bank and Cash Accounts
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: 'cash-singleton',
              dealerId: 'dealer-1',
              accountType: 'CASH',
              accountLabel: 'Cash in Hand',
              isSystemCash: const Value(true),
              createdAt: now,
            ),
          );

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: 'bank-meezan-1',
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Main',
              bankName: const Value('Meezan Bank Ltd'),
              accountNumber: const Value('01010101010101'),
              iban: const Value('PK64MEZN0000000101010101'),
              createdAt: now,
            ),
          );

      // Create Payment Voucher
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'vouch-1',
              operationId: 'op-pay-1',
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: 'bank-meezan-1',
              amountPaisa: 50000000,
              paymentDate: '2026-10-27',
              createdAt: now,
            ),
          );

      // Double-entry Journal Entry and Lines
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'je-1',
              operationId: 'op-pay-1',
              accountingDate: '2026-10-27',
              memo: const Value('Customer advance receipt'),
              createdAt: now,
            ),
          );

      // Debit Bank (Asset) 500,000 PKR
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'jl-1',
              entryId: 'je-1',
              accountId: const Value('bank-meezan-1'),
              accountType: 'asset',
              debitPaisa: const Value(50000000),
            ),
          );

      // Credit Customer Payable/Receivable control
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'jl-2',
              entryId: 'je-1',
              accountType: 'liability',
              creditPaisa: const Value(50000000),
            ),
          );

      final lines = await (db.select(
        db.journalLines,
      )..where((tbl) => tbl.entryId.equals('je-1'))).get();
      expect(lines.length, 2);

      final totalDebits = lines.fold<int>(
        0,
        (sum, line) => sum + line.debitPaisa,
      );
      final totalCredits = lines.fold<int>(
        0,
        (sum, line) => sum + line.creditPaisa,
      );
      expect(totalDebits, totalCredits);
      expect(totalDebits, 50000000);
    });

    test(
      'v7 upgrade adds is_service_provider, nullable account_id, and migrates expense_vouchers as paid',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'on_account_v8_migration',
        );
        final dbFile = File('${tempDir.path}/v8_migration.sqlite');
        final now = DateTime(2026, 12, 1);

        var persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        await persistentDb
            .into(persistentDb.parties)
            .insert(
              PartiesCompanion.insert(
                id: 'party-1',
                dealerId: 'dealer-1',
                name: 'Legacy Transporter',
                normalizedName: 'legacy transporter',
                isTransporter: const Value(true),
                createdAt: now,
                updatedAt: now,
              ),
            );
        await persistentDb
            .into(persistentDb.bankAccounts)
            .insert(
              BankAccountsCompanion.insert(
                id: 'acc-1',
                dealerId: 'dealer-1',
                accountType: 'CASH',
                accountLabel: 'Cash',
                createdAt: now,
              ),
            );
        await persistentDb
            .into(persistentDb.expenseVouchers)
            .insert(
              ExpenseVouchersCompanion.insert(
                id: 'ev-legacy',
                operationId: 'op-ev-legacy',
                dealerId: 'dealer-1',
                accountId: const Value('acc-1'),
                totalAmountPaisa: 500000,
                expenseDate: '2026-12-01',
                createdAt: now,
              ),
            );
        await persistentDb
            .into(persistentDb.expenseLines)
            .insert(
              ExpenseLinesCompanion.insert(
                id: 'el-legacy',
                expenseVoucherId: 'ev-legacy',
                category: 'freight',
                amountPaisa: 500000,
              ),
            );

        // Recreate exact v7 parties and expense_vouchers schemas before reopening.
        await persistentDb.customStatement('PRAGMA foreign_keys = OFF');
        await persistentDb.customStatement(
          'ALTER TABLE parties DROP COLUMN is_service_provider',
        );
        await persistentDb.customStatement('''
          CREATE TABLE expense_vouchers_v7 (
            id TEXT NOT NULL PRIMARY KEY,
            operation_id TEXT NOT NULL UNIQUE,
            dealer_id TEXT NOT NULL,
            account_id TEXT NOT NULL REFERENCES bank_accounts (id),
            total_amount_paisa INTEGER NOT NULL,
            expense_date TEXT NOT NULL,
            description TEXT NULL,
            is_reversed INTEGER NOT NULL DEFAULT 0 CHECK (is_reversed IN (0, 1)),
            created_at INTEGER NOT NULL
          )
        ''');
        await persistentDb.customStatement('''
          INSERT INTO expense_vouchers_v7 (
            id, operation_id, dealer_id, account_id, total_amount_paisa,
            expense_date, description, is_reversed, created_at
          )
          SELECT id, operation_id, dealer_id, account_id, total_amount_paisa,
                 expense_date, description, is_reversed, created_at
          FROM expense_vouchers
        ''');
        await persistentDb.customStatement('DROP TABLE expense_vouchers');
        await persistentDb.customStatement(
          'ALTER TABLE expense_vouchers_v7 RENAME TO expense_vouchers',
        );
        await persistentDb.customStatement('PRAGMA user_version = 7');
        await persistentDb.close();

        persistentDb = AppDatabase.forTesting(NativeDatabase(dbFile));
        final upgradedParty = await (persistentDb.select(
          persistentDb.parties,
        )..where((p) => p.id.equals('party-1'))).getSingle();
        expect(upgradedParty.isServiceProvider, isFalse);

        final migratedVoucher = await (persistentDb.select(
          persistentDb.expenseVouchers,
        )..where((v) => v.id.equals('ev-legacy'))).getSingle();
        expect(migratedVoucher.accountId, 'acc-1');
        expect(migratedVoucher.settlementMode, 'paid');
        expect(migratedVoucher.payeePartyId, isNull);

        // Existing expense_lines child FK remains valid and queryable.
        final line = await (persistentDb.select(
          persistentDb.expenseLines,
        )..where((l) => l.expenseVoucherId.equals('ev-legacy'))).getSingle();
        expect(line.amountPaisa, 500000);

        // On-account insert now succeeds with null account_id.
        await persistentDb
            .into(persistentDb.expenseVouchers)
            .insert(
              ExpenseVouchersCompanion.insert(
                id: 'ev-on-acc',
                operationId: 'op-ev-on-acc',
                dealerId: 'dealer-1',
                accountId: const Value(null),
                settlementMode: const Value('on_account'),
                payeePartyId: const Value('party-1'),
                totalAmountPaisa: 250000,
                expenseDate: '2026-12-01',
                createdAt: now,
              ),
            );

        // CHECK constraint rejects invalid paid/on_account combinations.
        await expectLater(
          persistentDb
              .into(persistentDb.expenseVouchers)
              .insert(
                ExpenseVouchersCompanion.insert(
                  id: 'ev-bad',
                  operationId: 'op-ev-bad',
                  dealerId: 'dealer-1',
                  accountId: const Value('acc-1'),
                  settlementMode: const Value('on_account'),
                  payeePartyId: const Value('party-1'),
                  totalAmountPaisa: 10000,
                  expenseDate: '2026-12-01',
                  createdAt: now,
                ),
              ),
          throwsA(anything),
        );

        await persistentDb.close();
        tempDir.deleteSync(recursive: true);
      },
    );
  });
}
