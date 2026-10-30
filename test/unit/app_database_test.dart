import 'dart:io';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:drift/drift.dart';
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

    test('schema version is 1 and PRAGMA foreign_keys is ON', () async {
      expect(db.schemaVersion, 1);

      // Verify PRAGMA foreign_keys is active
      final fkResult = await db
          .customSelect('PRAGMA foreign_keys;')
          .getSingle();
      expect(fkResult.data['foreign_keys'], 1);
    });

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
  });
}
