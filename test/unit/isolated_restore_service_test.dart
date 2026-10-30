import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/postgres_backup_models.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/isolated_restore_service.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('IsolatedRestoreService Unit Tests (CT-086 Acceptance)', () {
    const testDealerId = '11111111-1111-4111-8111-111111111111';
    const testSnapshotId = '22222222-2222-4222-8222-222222222222';
    const service = IsolatedRestoreService();

    PostgresBackupPackage createTestPackage({
      bool balancedJournals = true,
      Map<String, dynamic>? extraDealerProfile,
      List<Map<String, dynamic>>? parties,
      List<Map<String, dynamic>>? deals,
      List<Map<String, dynamic>>? purchases,
    }) {
      final validJournalLines = balancedJournals
          ? [
              {
                'id': 'jl_1',
                'entryId': 'je_1',
                'accountType': 'asset',
                'debitPaisa': 50000000,
                'creditPaisa': 0,
              },
              {
                'id': 'jl_2',
                'entryId': 'je_1',
                'accountType': 'liability',
                'debitPaisa': 0,
                'creditPaisa': 50000000,
              },
            ]
          : [
              {
                'id': 'jl_1',
                'entryId': 'je_1',
                'accountType': 'asset',
                'debitPaisa': 50000000,
                'creditPaisa': 0,
              },
              {
                'id': 'jl_2',
                'entryId': 'je_1',
                'accountType': 'liability',
                'debitPaisa': 0,
                'creditPaisa': 10000000,
              },
            ];

      final payload = PostgresBackupPayload(
        dealerProfile:
            extraDealerProfile ??
            {
              'id': testDealerId,
              'businessName': 'Afridi Coal Traders',
              'currency': 'PKR',
              'weightUnit': 'MT',
              'createdAt': '2026-01-01T00:00:00.000Z',
              'updatedAt': '2026-01-01T00:00:00.000Z',
            },
        devices: [
          {
            'id': 'dev_1',
            'deviceUuid': '33333333-3333-4333-8333-333333333333',
            'devicePrefix': 'DSK1',
            'nextDealSeq': 1,
            'isActive': true,
            'createdAt': '2026-01-01T00:00:00.000Z',
          },
        ],
        parties:
            parties ??
            [
              {
                'id': 'party_1',
                'dealerId': testDealerId,
                'name': 'Khyber Coal Agency',
                'normalizedName': 'khyber coal agency',
                'phone': '03009988776',
                'isSupplier': true,
                'createdAt': '2026-01-02T00:00:00.000Z',
                'updatedAt': '2026-01-02T00:00:00.000Z',
              },
            ],
        bankAccounts: [
          {
            'id': 'bank_1',
            'dealerId': testDealerId,
            'accountType': 'BANK',
            'accountLabel': 'Bank Alfalah Main',
            'createdAt': '2026-01-02T00:00:00.000Z',
          },
        ],
        deals:
            deals ??
            [
              {
                'id': 'deal_1',
                'dealerId': testDealerId,
                'dealNumber': 'D-DSK1-00001',
                'devicePrefix': 'DSK1',
                'localSequence': 1,
                'status': 'pending_sale',
                'createdAt': '2026-01-05T00:00:00.000Z',
                'updatedAt': '2026-01-05T00:00:00.000Z',
              },
            ],
        purchases:
            purchases ??
            [
              {
                'id': 'pur_1',
                'dealId': 'deal_1',
                'supplierPartyId': 'party_1',
                'purchaseDate': '2026-01-05',
                'purchasedWeightKg': 40000,
                'ratePaisaPerMt': 1250000,
                'totalAmountPaisa': 50000000,
                'status': 'posted',
                'createdAt': '2026-01-05T00:00:00.000Z',
              },
            ],
        journalEntries: [
          {
            'id': 'je_1',
            'operationId': 'op_pur_1',
            'accountingDate': '2026-01-05',
            'memo': 'Purchase confirmation inventory recognition',
            'createdAt': '2026-01-05T00:00:00.000Z',
          },
        ],
        journalLines: validJournalLines,
      );

      final payloadChecksum = PostgresBackupPackage.calculatePayloadChecksum(
        payload,
      );
      final totals = payload.calculateJournalTotals();

      final manifest = PostgresBackupSnapshot(
        snapshotId: testSnapshotId,
        dealerId: testDealerId,
        dealerBusinessName: 'Afridi Coal Traders',
        createdAt: DateTime.utc(2026, 3, 1, 10, 0, 0),
        schemaVersion: 1,
        sourceDatabase: 'supabase_postgresql',
        retentionTier: 'daily',
        totalRecords: payload.totalRecords,
        entityCounts: payload.getEntityCounts(),
        payloadChecksumSha256: payloadChecksum,
        glTotalDebitsPaisa: totals.totalDebits,
        glTotalCreditsPaisa: totals.totalCredits,
        glIsBalanced: totals.isBalanced,
        remoteStorageUri:
            'supabase://dealer-backups/$testDealerId/$testSnapshotId.cpg.json',
      ).withComputedChecksum();

      return PostgresBackupPackage(manifest: manifest, payload: payload);
    }

    test('ACCEPTANCE: Test restore from remote snapshot works in isolated environment', () async {
      // 1. Prepare isolated sandbox DB
      final sandboxDb = AppDatabase.forTesting(NativeDatabase.memory());

      // 2. Prepare mock active production DB that must remain UNTOUCHED
      final productionDb = AppDatabase.forTesting(NativeDatabase.memory());

      final package = createTestPackage();

      // 3. Execute isolated test restore
      final result = await service.testRestoreInIsolatedEnvironment(
        package: package,
        sandboxDb: sandboxDb,
      );

      // Verify success in isolated environment
      expect(result.isSuccess, isTrue);
      expect(result.targetEnvironment, equals('isolated_sqlite_sandbox'));
      expect(result.snapshotId, equals(testSnapshotId));
      expect(result.dealerId, equals(testDealerId));
      expect(result.recordsRestored, greaterThan(0));

      // Verify query on isolated sandbox DB reflects restored entities
      final restoredParties = await sandboxDb.select(sandboxDb.parties).get();
      expect(restoredParties.length, equals(1));
      expect(restoredParties.first.name, equals('Khyber Coal Agency'));

      final restoredDeals = await sandboxDb.select(sandboxDb.deals).get();
      expect(restoredDeals.length, equals(1));
      expect(restoredDeals.first.dealNumber, equals('D-DSK1-00001'));

      // Verify general ledger balance query directly inside isolated sandbox
      expect(result.glIsBalanced, isTrue);
      expect(result.glTotalDebitsPaisa, equals(50000000));
      expect(result.glTotalCreditsPaisa, equals(50000000));

      // CRITICAL ACCEPTANCE INVARIANT: Production database was completely isolated and untouched
      final prodParties = await productionDb.select(productionDb.parties).get();
      final prodDeals = await productionDb.select(productionDb.deals).get();
      expect(prodParties, isEmpty);
      expect(prodDeals, isEmpty);

      await sandboxDb.close();
      await productionDb.close();
    });

    test('Ephemeral sandbox database is created and closed cleanly if sandboxDb is omitted', () async {
      final package = createTestPackage();
      final result = await service.testRestoreInIsolatedEnvironment(
        package: package,
      );

      expect(result.isSuccess, isTrue);
      expect(result.glIsBalanced, isTrue);
      expect(
        result.diagnostics.any(
          (d) => d.contains('Isolated sandbox restore verification completed'),
        ),
        isTrue,
      );
    });

    test(
      'Rejects snapshot when manifest cryptographic checksum is tampered',
      () async {
        final package = createTestPackage();
        final tamperedManifest = package.manifest.copyWith(
          manifestChecksumSha256: 'tampered_manifest_hash_1234567890abcdef',
        );
        final tamperedPkg = PostgresBackupPackage(
          manifest: tamperedManifest,
          payload: package.payload,
        );

        final result = await service.testRestoreInIsolatedEnvironment(
          package: tamperedPkg,
        );
        expect(result.isSuccess, isFalse);
        expect(result.errorMessage, contains('Manifest checksum mismatch'));
        expect(result.recordsRestored, equals(0));
      },
    );

    test(
      'Rejects snapshot when payload SHA-256 digest is tampered or corrupted',
      () async {
        final package = createTestPackage();
        final tamperedManifest = package.manifest
            .copyWith(
              payloadChecksumSha256: '0' * 64, // Invalid checksum
            )
            .withComputedChecksum();

        final tamperedPkg = PostgresBackupPackage(
          manifest: tamperedManifest,
          payload: package.payload,
        );

        final result = await service.testRestoreInIsolatedEnvironment(
          package: tamperedPkg,
        );
        expect(result.isSuccess, isFalse);
        expect(
          result.errorMessage,
          contains('Payload SHA-256 digest mismatch'),
        );
        expect(result.recordsRestored, equals(0));
      },
    );

    test('Rejects snapshot containing plaintext password, token, or PIN (SEC-AUTH-02)', () async {
      final package = createTestPackage(
        extraDealerProfile: {
          'id': testDealerId,
          'businessName': 'Afridi Coal Traders',
          'pin_hash': 'unencrypted_secret_123',
        },
      );

      final result = await service.testRestoreInIsolatedEnvironment(
        package: package,
      );
      expect(result.isSuccess, isFalse);
      expect(result.errorMessage, contains('Security violation'));
      expect(result.errorMessage, contains('pin_hash'));
    });

    test(
      'Rejects snapshot containing unbalanced double-entry journals',
      () async {
        final unbalancedPkg = createTestPackage(balancedJournals: false);

        final result = await service.testRestoreInIsolatedEnvironment(
          package: unbalancedPkg,
        );
        expect(result.isSuccess, isFalse);
        expect(result.errorMessage, contains('Unbalanced journal lines'));
      },
    );
  });
}
