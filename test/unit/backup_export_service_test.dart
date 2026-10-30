import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:afridicoaldealererp/core/identity/device_installation.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_package.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_export_service.dart';

void main() {
  late AppDatabase db;
  late UuidService uuidService;
  late DeviceEnrollmentService deviceEnrollmentService;
  late BackupExportService exportService;

  const testDealerId = '11111111-1111-4111-8111-111111111111';
  const testDeviceId = '22222222-2222-4222-8222-222222222222';
  const testDeviceRowId = '33333333-3333-4333-8333-333333333333';
  const testDevicePrefix = 'DSK1';

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    uuidService = const UuidService();
    deviceEnrollmentService = DeviceEnrollmentService(
      database: db,
      uuidService: uuidService,
      defaultPlatform: DevicePlatform.desktop,
    );
    exportService = BackupExportService(
      database: db,
      uuidService: uuidService,
      deviceEnrollmentService: deviceEnrollmentService,
    );

    // 1. Seed Dealer Profile
    await db
        .into(db.dealerProfiles)
        .insert(
          DealerProfilesCompanion.insert(
            id: testDealerId,
            businessName: 'Afridi Coal Traders',
            currency: const Value('PKR'),
            weightUnit: const Value('MT'),
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );

    // 2. Seed Device
    await db
        .into(db.devices)
        .insert(
          DevicesCompanion.insert(
            id: testDeviceRowId,
            deviceUuid: testDeviceId,
            devicePrefix: testDevicePrefix,
            nextDealSeq: const Value(1),
            isActive: const Value(true),
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        );

    // 3. Seed Master Data (Parties, Bank Accounts)
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: 'party_1',
            dealerId: testDealerId,
            name: 'Quetta Mining Co',
            normalizedName: 'quetta mining co',
            phone: const Value('03001234567'),
            address: const Value('Quetta, Balochistan'),
            notes: const Value('Primary coal pit supplier'),
            createdAt: DateTime.utc(2026, 1, 2),
            updatedAt: DateTime.utc(2026, 1, 2),
          ),
        );

    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: 'acc_1',
            dealerId: testDealerId,
            accountType: 'BANK',
            accountLabel: 'Meezan Bank Main',
            accountNumber: const Value('PK99HABB0001234567890101'),
            bankName: const Value('Meezan Bank Ltd'),
            isSystemCash: const Value(false),
            createdAt: DateTime.utc(2026, 1, 2),
          ),
        );

    // 4. Seed Double-Entry Journal Entry and Lines (Debits = Credits = Rs 500,000 = 50,000,000 paisas)
    await db
        .into(db.journalEntries)
        .insert(
          JournalEntriesCompanion.insert(
            id: 'je_1',
            operationId: 'op_purchase_1',
            accountingDate: '2026-01-15',
            memo: const Value('Purchase confirmed inventory recognition'),
            createdAt: DateTime.utc(2026, 1, 15),
          ),
        );

    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: 'jl_1',
            entryId: 'je_1',
            accountType: 'asset',
            debitPaisa: const Value(50000000),
            creditPaisa: const Value(0),
          ),
        );

    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: 'jl_2',
            entryId: 'je_1',
            accountType: 'liability',
            debitPaisa: const Value(0),
            creditPaisa: const Value(50000000),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  group('BackupExportService (CT-084)', () {
    test('creates consistent backup package with schema version, manifest, and correct entity counts', () async {
      final package = await exportService.createBackupPackage();

      expect(package.manifest.schemaVersion, equals(db.schemaVersion));
      expect(package.manifest.manifestVersion, equals(1));
      expect(package.manifest.dealerId, equals(testDealerId));
      expect(
        package.manifest.dealerBusinessName,
        equals('Afridi Coal Traders'),
      );
      expect(package.manifest.exportId, isNotEmpty);
      expect(package.manifest.exportedAt, isNotNull);

      // Verify entity counts match seeded database rows
      final counts = package.manifest.entityCounts;
      expect(counts['dealerProfile'], equals(1));
      expect(counts['parties'], equals(1));
      expect(counts['bankAccounts'], equals(1));
      expect(counts['journalEntries'], equals(1));
      expect(counts['journalLines'], equals(2));
      expect(counts['deals'], equals(0));
    });

    test('payload checksum matches cryptographic SHA-256 of canonical payload JSON', () async {
      final package = await exportService.createBackupPackage();

      final recomputed = BackupPackage.calculatePayloadChecksum(
        package.payload,
      );
      expect(package.manifest.payloadChecksumSha256, equals(recomputed));
      expect(package.manifest.payloadChecksumSha256, hasLength(64));
    });

    test('exported double-entry journal maintains debit == credit financial balance', () async {
      final package = await exportService.createBackupPackage();

      final totals = package.payload.calculateJournalTotals();
      expect(totals.isBalanced, isTrue);
      expect(totals.totalDebits, equals(50000000));
      expect(totals.totalCredits, equals(50000000));
    });

    test(
      'serializes to formatted JSON string and deserializes without loss',
      () async {
        final jsonString = await exportService.exportToJsonString(pretty: true);
        expect(jsonString, contains('"manifest"'));
        expect(jsonString, contains('"payload"'));
        expect(jsonString, contains('"payloadChecksumSha256"'));

        final restoredPackage = BackupPackage.fromJsonString(jsonString);
        expect(restoredPackage.manifest.exportId, isNotEmpty);
        expect(restoredPackage.manifest.dealerId, equals(testDealerId));
        expect(restoredPackage.payload.parties, hasLength(1));
        expect(restoredPackage.payload.journalLines, hasLength(2));
      },
    );

    test('exportToBytes produces valid UTF-8 encoded byte array', () async {
      final bytes = await exportService.exportToBytes();
      expect(bytes, isNotEmpty);

      final decoded = utf8.decode(bytes);
      final package = BackupPackage.fromJsonString(decoded);
      expect(
        package.manifest.dealerBusinessName,
        equals('Afridi Coal Traders'),
      );
    });
  });
}
