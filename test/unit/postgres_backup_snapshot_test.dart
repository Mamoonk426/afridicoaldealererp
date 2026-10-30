import 'package:flutter_test/flutter_test.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/postgres_backup_models.dart';

void main() {
  group('PostgresBackupSnapshot & Models Tests (CT-086)', () {
    const testDealerId = '11111111-1111-4111-8111-111111111111';
    const testSnapshotId = '22222222-2222-4222-8222-222222222222';

    test('PostgresBackupSnapshot calculates deterministic manifest checksum', () {
      final snapshot = PostgresBackupSnapshot(
        snapshotId: testSnapshotId,
        dealerId: testDealerId,
        dealerBusinessName: 'Afridi Coal Traders',
        createdAt: DateTime.utc(2026, 3, 1, 10, 0, 0),
        schemaVersion: 1,
        sourceDatabase: 'supabase_postgresql',
        retentionTier: 'daily',
        totalRecords: 10,
        entityCounts: const {'parties': 2, 'deals': 3, 'journalLines': 5},
        payloadChecksumSha256: 'a' * 64,
        glTotalDebitsPaisa: 50000000,
        glTotalCreditsPaisa: 50000000,
        glIsBalanced: true,
        remoteStorageUri:
            'supabase://dealer-backups/$testDealerId/$testSnapshotId.cpg.json',
      );

      final checksum1 = snapshot.calculateManifestChecksum();
      final checksum2 = snapshot.calculateManifestChecksum();
      expect(checksum1, equals(checksum2));
      expect(checksum1.length, equals(64));

      final withChecksum = snapshot.withComputedChecksum();
      expect(withChecksum.manifestChecksumSha256, equals(checksum1));
    });

    test('PostgresBackupSnapshot detects tampering in manifest metadata', () {
      final snapshot = PostgresBackupSnapshot(
        snapshotId: testSnapshotId,
        dealerId: testDealerId,
        dealerBusinessName: 'Afridi Coal Traders',
        createdAt: DateTime.utc(2026, 3, 1, 10, 0, 0),
        schemaVersion: 1,
        sourceDatabase: 'supabase_postgresql',
        retentionTier: 'daily',
        totalRecords: 10,
        entityCounts: const {'parties': 2, 'deals': 3, 'journalLines': 5},
        payloadChecksumSha256: 'a' * 64,
        glTotalDebitsPaisa: 50000000,
        glTotalCreditsPaisa: 50000000,
        glIsBalanced: true,
        remoteStorageUri:
            'supabase://dealer-backups/$testDealerId/$testSnapshotId.cpg.json',
      ).withComputedChecksum();

      // Tamper with records count
      final tampered = snapshot.copyWith(totalRecords: 999);
      expect(
        tampered.calculateManifestChecksum(),
        isNot(equals(snapshot.manifestChecksumSha256)),
      );
    });

    test(
      'PostgresBackupPayload correctly calculates double-entry GL totals',
      () {
        final balancedPayload = PostgresBackupPayload(
          journalLines: [
            {'id': 'l1', 'debitPaisa': 75000000, 'creditPaisa': 0},
            {'id': 'l2', 'debitPaisa': 0, 'creditPaisa': 75000000},
          ],
        );

        final balancedTotals = balancedPayload.calculateJournalTotals();
        expect(balancedTotals.isBalanced, isTrue);
        expect(balancedTotals.totalDebits, equals(75000000));
        expect(balancedTotals.totalCredits, equals(75000000));

        final unbalancedPayload = PostgresBackupPayload(
          journalLines: [
            {'id': 'l1', 'debitPaisa': 75000000, 'creditPaisa': 0},
            {'id': 'l2', 'debitPaisa': 0, 'creditPaisa': 50000000},
          ],
        );

        final unbalancedTotals = unbalancedPayload.calculateJournalTotals();
        expect(unbalancedTotals.isBalanced, isFalse);
        expect(unbalancedTotals.totalDebits, equals(75000000));
        expect(unbalancedTotals.totalCredits, equals(50000000));
      },
    );

    test('PostgresBackupPayload detects and reports credential leaks (SEC-AUTH-02)', () {
      final cleanPayload = PostgresBackupPayload(
        dealerProfile: {'id': testDealerId, 'businessName': 'Afridi Coal'},
        parties: [
          {'name': 'Supplier A', 'phone': '03001234567'},
        ],
      );
      expect(cleanPayload.scanForCredentialLeaks(), isEmpty);

      final leakedPayload = PostgresBackupPayload(
        dealerProfile: {
          'id': testDealerId,
          'businessName': 'Afridi Coal',
          'password_hash': 'supersecret123',
        },
        parties: [
          {'name': 'Supplier A', 'pin': '123456'},
        ],
      );

      final leaks = leakedPayload.scanForCredentialLeaks();
      expect(leaks.length, equals(2));
      expect(leaks.any((l) => l.contains('password_hash')), isTrue);
      expect(leaks.any((l) => l.contains('pin')), isTrue);
    });

    test('PostgresBackupPackage serializes and deserializes accurately', () {
      final payload = PostgresBackupPayload(
        dealerProfile: {'id': testDealerId, 'businessName': 'Afridi Coal'},
        parties: [
          {'id': 'p1', 'name': 'Quetta Pit 1'},
        ],
        journalLines: [
          {'id': 'jl1', 'debitPaisa': 1000, 'creditPaisa': 0},
          {'id': 'jl2', 'debitPaisa': 0, 'creditPaisa': 1000},
        ],
      );

      final payloadChecksum = PostgresBackupPackage.calculatePayloadChecksum(
        payload,
      );

      final manifest = PostgresBackupSnapshot(
        snapshotId: testSnapshotId,
        dealerId: testDealerId,
        dealerBusinessName: 'Afridi Coal',
        createdAt: DateTime.utc(2026, 3, 1, 12, 0, 0),
        schemaVersion: 1,
        sourceDatabase: 'supabase_postgresql',
        retentionTier: 'weekly',
        totalRecords: payload.totalRecords,
        entityCounts: payload.getEntityCounts(),
        payloadChecksumSha256: payloadChecksum,
        glTotalDebitsPaisa: 1000,
        glTotalCreditsPaisa: 1000,
        glIsBalanced: true,
        remoteStorageUri:
            'supabase://dealer-backups/$testDealerId/$testSnapshotId.cpg.json',
      ).withComputedChecksum();

      final pkg = PostgresBackupPackage(manifest: manifest, payload: payload);
      final jsonStr = pkg.toJsonString();

      final restoredPkg = PostgresBackupPackage.fromJsonString(jsonStr);
      expect(restoredPkg.manifest.snapshotId, equals(testSnapshotId));
      expect(restoredPkg.manifest.retentionTier, equals('weekly'));
      expect(
        restoredPkg.manifest.payloadChecksumSha256,
        equals(payloadChecksum),
      );
      expect(restoredPkg.payload.parties.length, equals(1));
      expect(restoredPkg.payload.parties.first['name'], equals('Quetta Pit 1'));
    });
  });
}
