import 'dart:io';

import 'package:drift/drift.dart' as drift show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_manifest.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_package.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_payload.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_export_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_validation_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/database_restore_service.dart';

void main() {
  setUpAll(() {
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('DatabaseRestoreService Unit Tests (CT-087)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late DeviceEnrollmentService deviceService;
    late BackupExportService exportService;
    late BackupValidationService validationService;
    late DatabaseRestoreService restoreService;
    late Directory tempSafetyDir;

    const testDealerId = '11111111-1111-4111-8111-111111111111';
    const foreignDealerId = '99999999-9999-4999-8999-999999999999';

    BackupPackage createTestPackage({
      String dealerId = testDealerId,
      bool balancedJournals = true,
      String partyName = 'Quetta Coal Supply',
      int dealCount = 1,
    }) {
      final validJournalLines = balancedJournals
          ? [
              {
                'id': 'jl_incoming_1',
                'entryId': 'je_incoming_1',
                'accountType': 'asset',
                'debitPaisa': 45000000,
                'creditPaisa': 0,
              },
              {
                'id': 'jl_incoming_2',
                'entryId': 'je_incoming_1',
                'accountType': 'liability',
                'debitPaisa': 0,
                'creditPaisa': 45000000,
              },
            ]
          : [
              {
                'id': 'jl_incoming_1',
                'entryId': 'je_incoming_1',
                'accountType': 'asset',
                'debitPaisa': 45000000,
                'creditPaisa': 0,
              },
              {
                'id': 'jl_incoming_2',
                'entryId': 'je_incoming_1',
                'accountType': 'liability',
                'debitPaisa': 0,
                'creditPaisa': 20000000,
              },
            ];

      final payload = BackupPayload(
        dealerProfile: {
          'id': dealerId,
          'businessName': 'Afridi Coal Traders',
          'currency': 'PKR',
          'weightUnit': 'MT',
          'createdAt': '2026-01-01T00:00:00.000Z',
          'updatedAt': '2026-01-01T00:00:00.000Z',
        },
        parties: [
          {
            'id': 'party_incoming_1',
            'dealerId': dealerId,
            'name': partyName,
            'normalizedName': partyName.toLowerCase(),
            'phone': '03001234567',
            'isSupplier': true,
            'createdAt': '2026-01-02T00:00:00.000Z',
            'updatedAt': '2026-01-02T00:00:00.000Z',
          },
        ],
        deals: List.generate(
          dealCount,
          (i) => {
            'id': 'deal_incoming_$i',
            'dealerId': dealerId,
            'dealNumber': 'D-DSK1-0000$i',
            'devicePrefix': 'DSK1',
            'localSequence': i + 1,
            'status': 'pending_sale',
            'createdAt': '2026-01-05T00:00:00.000Z',
            'updatedAt': '2026-01-05T00:00:00.000Z',
          },
        ),
        journalEntries: [
          {
            'id': 'je_incoming_1',
            'operationId': 'op_incoming_1',
            'accountingDate': '2026-01-05',
            'memo': 'Incoming restored purchase',
            'createdAt': '2026-01-05T00:00:00.000Z',
          },
        ],
        journalLines: validJournalLines,
      );

      final payloadChecksum = BackupPackage.calculatePayloadChecksum(payload);
      final manifest = BackupManifest(
        manifestVersion: 1,
        schemaVersion: 1,
        exportId: '77777777-7777-4777-8777-777777777777',
        exportedAt: DateTime.utc(2026, 1, 20, 10, 0, 0),
        dealerId: dealerId,
        dealerBusinessName: 'Afridi Coal Traders',
        deviceId: '22222222-2222-4222-8222-222222222222',
        devicePrefix: 'DSK1',
        appVersion: '1.0.0+1',
        entityCounts: payload.getEntityCounts(),
        payloadChecksumSha256: payloadChecksum,
      ).withComputedChecksum();

      return BackupPackage(manifest: manifest, payload: payload);
    }

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      deviceService = DeviceEnrollmentService(
        database: db,
        uuidService: uuidService,
        defaultPlatform: DevicePlatform.desktop,
      );
      exportService = BackupExportService(
        database: db,
        uuidService: uuidService,
        deviceEnrollmentService: deviceService,
      );
      validationService = const BackupValidationService();
      restoreService = DatabaseRestoreService(
        database: db,
        validationService: validationService,
        exportService: exportService,
      );

      tempSafetyDir = await Directory.systemTemp.createTemp('ct087_safety_');

      // Seed initial local database state (Current live state)
      await db
          .into(db.dealerProfiles)
          .insert(
            DealerProfilesCompanion.insert(
              id: testDealerId,
              businessName: 'Afridi Coal Traders',
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      await db
          .into(db.devices)
          .insert(
            DevicesCompanion.insert(
              id: '33333333-3333-4333-8333-333333333333',
              deviceUuid: '22222222-2222-4222-8222-222222222222',
              devicePrefix: 'DSK1',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: 'party_current_1',
              dealerId: testDealerId,
              name: 'Original Local Supplier',
              normalizedName: 'original local supplier',
              phone: const drift.Value('03009999999'),
              createdAt: DateTime.utc(2026, 1, 2),
              updatedAt: DateTime.utc(2026, 1, 2),
            ),
          );

      // Initial balanced journal in local DB
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'je_current_1',
              operationId: 'op_initial',
              accountingDate: '2026-01-02',
              createdAt: DateTime.utc(2026, 1, 2),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'jl_current_1',
              entryId: 'je_current_1',
              accountType: 'asset',
              debitPaisa: const drift.Value(10000000),
              creditPaisa: const drift.Value(0),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'jl_current_2',
              entryId: 'je_current_1',
              accountType: 'liability',
              debitPaisa: const drift.Value(0),
              creditPaisa: const drift.Value(10000000),
            ),
          );
    });

    tearDown(() async {
      await db.close();
      if (await tempSafetyDir.exists()) {
        await tempSafetyDir.delete(recursive: true);
      }
    });

    test(
      'calculateImpact computes record deltas and detects data-loss risks',
      () async {
        // Add a pending event to sync_outbox to simulate unsynced offline work
        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'outbox_1',
                operationId: 'op_offline_1',
                aggregateType: 'deal',
                aggregateId: 'deal_1',
                eventType: 'deal.created',
                schemaVersion: const drift.Value(1),
                dealerId: const drift.Value(testDealerId),
                deviceId: const drift.Value(
                  '22222222-2222-4222-8222-222222222222',
                ),
                payloadJson: '{}',
                status: const drift.Value('pending'),
                createdAt: DateTime.utc(2026, 1, 25),
              ),
            );

        final package = createTestPackage(dealCount: 3);

        final impact = await restoreService.calculateImpact(
          package: package,
          currentDealerId: testDealerId,
        );

        expect(impact.currentDealerId, equals(testDealerId));
        expect(impact.unsyncedOutboxCount, equals(1));
        expect(impact.hasDataLossRisk, isTrue);
        expect(
          impact.warningMessages.any(
            (w) => w.contains('pending offline operation(s)'),
          ),
          isTrue,
        );

        final dealsDelta = impact.tableDeltas.firstWhere(
          (td) => td.tableName == 'deals',
        );
        expect(dealsDelta.currentCount, equals(0));
        expect(dealsDelta.incomingCount, equals(3));
        expect(dealsDelta.delta, equals(3));
      },
    );

    test(
      'ACCEPTANCE: Corrupt/tampered backup cannot replace local state',
      () async {
        final package = createTestPackage();
        final tamperedManifest = package.manifest.copyWith(
          payloadChecksumSha256: '0' * 64, // Tampered checksum
        );
        final tamperedPkg = BackupPackage(
          manifest: tamperedManifest,
          payload: package.payload,
        );

        expect(
          () => restoreService.executeRestore(
            package: tamperedPkg,
            currentDealerId: testDealerId,
            userConfirmed: true,
            safetyBackupDir: tempSafetyDir,
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('Restore rejected: Invariant validation failed'),
            ),
          ),
        );

        // Verify local database was NOT altered
        final parties = await db.select(db.parties).get();
        expect(parties.length, equals(1));
        expect(parties.first.name, equals('Original Local Supplier'));
      },
    );

    test(
      'ACCEPTANCE: Foreign dealer backup cannot replace local state',
      () async {
        final foreignPkg = createTestPackage(dealerId: foreignDealerId);

        expect(
          () => restoreService.executeRestore(
            package: foreignPkg,
            currentDealerId: testDealerId,
            userConfirmed: true,
            safetyBackupDir: tempSafetyDir,
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('Restore rejected: Invariant validation failed'),
            ),
          ),
        );

        // Verify local database was NOT altered
        final parties = await db.select(db.parties).get();
        expect(parties.first.name, equals('Original Local Supplier'));
      },
    );

    test('ACCEPTANCE: Missing user confirmation rejects restore and leaves state intact', () async {
      final package = createTestPackage();

      expect(
        () => restoreService.executeRestore(
          package: package,
          currentDealerId: testDealerId,
          userConfirmed: false, // NOT confirmed!
          safetyBackupDir: tempSafetyDir,
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Explicit deliberate confirmation is required'),
          ),
        ),
      );

      // Verify local database was NOT altered
      final parties = await db.select(db.parties).get();
      expect(parties.first.name, equals('Original Local Supplier'));
    });

    test('ACCEPTANCE: Valid confirmed restore replaces local database and creates safety copy', () async {
      final package = createTestPackage(
        partyName: 'Incoming Restored Supplier',
        dealCount: 2,
      );

      final result = await restoreService.executeRestore(
        package: package,
        currentDealerId: testDealerId,
        userConfirmed: true,
        safetyBackupDir: tempSafetyDir,
      );

      expect(result.isSuccess, isTrue);
      expect(result.glIsBalanced, isTrue);
      expect(result.preRestoreSafetyBackupPath, isNotNull);

      // Verify safety rollback copy was written to disk
      final safetyFile = File(result.preRestoreSafetyBackupPath!);
      expect(await safetyFile.exists(), isTrue);
      final safetyContent = await safetyFile.readAsString();
      expect(safetyContent, contains('Original Local Supplier'));

      // Verify local database now reflects the incoming restored data
      final parties = await db.select(db.parties).get();
      expect(parties.length, equals(1));
      expect(parties.first.name, equals('Incoming Restored Supplier'));

      final deals = await db.select(db.deals).get();
      expect(deals.length, equals(2));

      // Verify post-restore ledger balance
      expect(result.glTotalDebitsPaisa, equals(45000000));
      expect(result.glTotalCreditsPaisa, equals(45000000));

      // Invariant: Triggers are active again after restore!
      // Attempting to delete a journal entry directly must be rejected by SQLite trigger
      expect(
        () => db.delete(db.journalEntries).go(),
        throwsA(isA<Exception>()),
      );
    });

    test('Unbalanced journal package fails closed and does not replace local state', () async {
      final unbalancedPkg = createTestPackage(balancedJournals: false);

      expect(
        () => restoreService.executeRestore(
          package: unbalancedPkg,
          currentDealerId: testDealerId,
          userConfirmed: true,
          safetyBackupDir: tempSafetyDir,
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Double-entry balance check failed'),
          ),
        ),
      );

      // Verify local state was preserved
      final parties = await db.select(db.parties).get();
      expect(parties.first.name, equals('Original Local Supplier'));
    });

    test('ACCEPTANCE: Safety backup failure aborts restore and leaves local state intact (CT-087)', () async {
      final package = createTestPackage(
        partyName: 'Incoming Restored Supplier',
        dealCount: 2,
      );

      // Pass an invalid / unwritable directory to force safety backup write failure
      final invalidDir = Directory('/non_existent_root_dir_12345/safety');

      expect(
        () => restoreService.executeRestore(
          package: package,
          currentDealerId: testDealerId,
          userConfirmed: true,
          safetyBackupDir: invalidDir,
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Failed to create pre-restore safety snapshot'),
          ),
        ),
      );

      // Verify local database was NOT altered
      final parties = await db.select(db.parties).get();
      expect(parties.first.name, equals('Original Local Supplier'));
    });
  });
}
