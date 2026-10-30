import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/features/backup_restore/models/backup_manifest.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_package.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_payload.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_validation_result.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_validation_service.dart';

void main() {
  const validator = BackupValidationService();
  const testDealerId = '11111111-1111-4111-8111-111111111111';

  BackupPackage buildValidTestPackage({
    String dealerId = testDealerId,
    int schemaVersion = 1,
    int debitPaisa = 50000000,
    int creditPaisa = 50000000,
  }) {
    final payload = BackupPayload(
      dealerProfile: {
        'id': dealerId,
        'businessName': 'Afridi Coal Traders',
        'currency': 'PKR',
        'weightUnit': 'MT',
      },
      parties: [
        {
          'id': 'party-1',
          'dealerId': dealerId,
          'name': 'Khyber Pit Mines',
          'phone': '03001234567',
        },
      ],
      journalEntries: [
        {'id': 'je-1', 'operationId': 'op-1', 'accountingDate': '2026-01-15'},
      ],
      journalLines: [
        {
          'id': 'jl-1',
          'entryId': 'je-1',
          'accountType': 'asset',
          'debitPaisa': debitPaisa,
          'creditPaisa': 0,
        },
        {
          'id': 'jl-2',
          'entryId': 'je-1',
          'accountType': 'liability',
          'debitPaisa': 0,
          'creditPaisa': creditPaisa,
        },
      ],
    );

    final payloadChecksum = BackupPackage.calculatePayloadChecksum(payload);

    final manifest = BackupManifest(
      manifestVersion: 1,
      schemaVersion: schemaVersion,
      exportId: '99999999-9999-4999-8999-999999999999',
      exportedAt: DateTime.utc(2026, 1, 15, 12, 0, 0),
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

  group('BackupValidationService (CT-084 / CT-087 Acceptance)', () {
    test('valid backup package passes all checks with status valid', () {
      final package = buildValidTestPackage();
      final result = validator.validatePackage(
        package,
        expectedDealerId: testDealerId,
      );

      expect(result.isValid, isTrue);
      expect(result.status, equals(BackupValidationStatus.valid));
      expect(result.errors, isEmpty);
      expect(result.isJournalBalanced, isTrue);
      expect(result.totalDebits, equals(50000000));
      expect(result.totalCredits, equals(50000000));
    });

    test('tampered payload fails cryptographic SHA-256 checksum check (ACCEPTANCE)', () {
      final package = buildValidTestPackage();

      // Tamper with party name inside payload without updating manifest checksum
      final tamperedParties = [
        Map<String, dynamic>.from(package.payload.parties.first)
          ..['name'] = 'Tampered Miner Name Altered',
      ];
      final tamperedPayload = BackupPayload(
        dealerProfile: package.payload.dealerProfile,
        parties: tamperedParties,
        journalEntries: package.payload.journalEntries,
        journalLines: package.payload.journalLines,
      );

      final tamperedPackage = BackupPackage(
        manifest: package.manifest,
        payload: tamperedPayload,
      );

      final result = validator.validatePackage(
        tamperedPackage,
        expectedDealerId: testDealerId,
      );

      expect(result.isValid, isFalse);
      expect(result.status, equals(BackupValidationStatus.tamperedChecksum));
      expect(result.errors.any((e) => e.code == 'CHECKSUM_MISMATCH'), isTrue);
    });

    test('incomplete export with count mismatch is rejected (ACCEPTANCE)', () {
      final package = buildValidTestPackage();

      // Corrupt manifest entityCounts to declare 5 parties when only 1 exists
      final corruptedCounts = Map<String, int>.from(
        package.manifest.entityCounts,
      )..['parties'] = 5;
      final corruptedManifest = package.manifest
          .copyWith(entityCounts: corruptedCounts)
          .withComputedChecksum();

      // Recompute payload checksum so checksum passes, isolating count check
      final packageWithBadCount = BackupPackage(
        manifest: corruptedManifest,
        payload: package.payload,
      );

      final result = validator.validatePackage(
        packageWithBadCount,
        expectedDealerId: testDealerId,
      );

      expect(result.isValid, isFalse);
      expect(result.status, equals(BackupValidationStatus.incompleteExport));
      expect(result.errors.any((e) => e.code == 'COUNT_MISMATCH'), isTrue);
    });

    test(
      'unsupported schema version is rejected with UNSUPPORTED_SCHEMA_VERSION',
      () {
        final package = buildValidTestPackage(schemaVersion: 99);

        final result = validator.validatePackage(
          package,
          maxSupportedSchemaVersion: 1,
        );

        expect(result.isValid, isFalse);
        expect(result.status, equals(BackupValidationStatus.unsupportedSchema));
        expect(
          result.errors.any((e) => e.code == 'UNSUPPORTED_SCHEMA_VERSION'),
          isTrue,
        );
      },
    );

    test(
      'foreign backup from different dealer is rejected with OWNER_MISMATCH',
      () {
        final package = buildValidTestPackage(
          dealerId: '88888888-8888-4888-8888-888888888888',
        );

        final result = validator.validatePackage(
          package,
          expectedDealerId: testDealerId,
        );

        expect(result.isValid, isFalse);
        expect(result.status, equals(BackupValidationStatus.ownerMismatch));
        expect(result.errors.any((e) => e.code == 'OWNER_MISMATCH'), isTrue);
      },
    );

    test('unbalanced journal entry (debits != credits) is rejected with UNBALANCED_JOURNAL', () {
      final package = buildValidTestPackage(
        debitPaisa: 50000000,
        creditPaisa: 40000000,
      );

      final result = validator.validatePackage(
        package,
        expectedDealerId: testDealerId,
      );

      expect(result.isValid, isFalse);
      expect(result.isJournalBalanced, isFalse);
      expect(result.status, equals(BackupValidationStatus.unbalancedJournal));
      expect(result.errors.any((e) => e.code == 'UNBALANCED_JOURNAL'), isTrue);
    });

    test('injected PIN hash or credential is strictly rejected with CREDENTIAL_LEAK_DETECTED (SEC-AUTH-02)', () {
      // Injected malicious payload containing PIN hash
      final leakedPayload = BackupPayload(
        dealerProfile: {
          'id': testDealerId,
          'businessName': 'Afridi Coal Traders',
          'local_pin_hash': 'a1b2c3d4e5f6', // Injected credential
        },
      );

      final package = BackupPackage(
        manifest: BackupManifest(
          manifestVersion: 1,
          schemaVersion: 1,
          exportId: '99999999-9999-4999-8999-999999999999',
          exportedAt: DateTime.utc(2026, 1, 15),
          dealerId: testDealerId,
          dealerBusinessName: 'Afridi Coal Traders',
          deviceId: '22222222-2222-4222-8222-222222222222',
          devicePrefix: 'DSK1',
          appVersion: '1.0.0+1',
          entityCounts: leakedPayload.getEntityCounts(),
          payloadChecksumSha256: BackupPackage.calculatePayloadChecksum(
            leakedPayload,
          ),
        ),
        payload: leakedPayload,
      );

      final result = validator.validatePackage(
        package,
        expectedDealerId: testDealerId,
      );

      expect(result.isValid, isFalse);
      expect(
        result.status,
        equals(BackupValidationStatus.credentialLeakDetected),
      );
      expect(
        result.errors.any((e) => e.code == 'CREDENTIAL_LEAK_DETECTED'),
        isTrue,
      );
    });

    test(
      'malformed JSON syntax or empty string returns malformedPackage status',
      () {
        final emptyResult = validator.validateJsonString('');
        expect(emptyResult.isValid, isFalse);
        expect(
          emptyResult.status,
          equals(BackupValidationStatus.malformedPackage),
        );

        final badSyntaxResult = validator.validateJsonString(
          '{"manifest": { invalid json',
        );
        expect(badSyntaxResult.isValid, isFalse);
        expect(
          badSyntaxResult.status,
          equals(BackupValidationStatus.malformedPackage),
        );

        final missingPayloadResult = validator.validateJsonString(
          '{"manifest": {}}',
        );
        expect(missingPayloadResult.isValid, isFalse);
        expect(
          missingPayloadResult.status,
          equals(BackupValidationStatus.malformedPackage),
        );
      },
    );
  });
}
