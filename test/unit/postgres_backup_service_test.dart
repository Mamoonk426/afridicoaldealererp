import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/postgres_backup_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/postgres_backup_storage_adapter.dart';

void main() {
  group('PostgresBackupService Unit Tests (CT-086)', () {
    late AppDatabase db;
    late InMemoryPostgresBackupStorageAdapter storageAdapter;
    late PostgresBackupService service;

    const testDealerId = '11111111-1111-4111-8111-111111111111';

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      storageAdapter = InMemoryPostgresBackupStorageAdapter();
      service = PostgresBackupService(
        storageAdapter: storageAdapter,
        appDatabase: db,
      );

      // Seed dealer profile
      await db
          .into(db.dealerProfiles)
          .insert(
            DealerProfilesCompanion.insert(
              id: testDealerId,
              businessName: 'Afridi Coal Traders',
              currency: const drift.Value('PKR'),
              weightUnit: const drift.Value('MT'),
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed device
      await db
          .into(db.devices)
          .insert(
            DevicesCompanion.insert(
              id: 'dev_1',
              deviceUuid: '22222222-2222-4222-8222-222222222222',
              devicePrefix: 'DSK1',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: 'party_1',
              dealerId: testDealerId,
              name: 'Baloch Mining Group',
              normalizedName: 'baloch mining group',
              phone: const drift.Value('03001234567'),
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed bank account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: 'bank_1',
              dealerId: testDealerId,
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Hub',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // Seed balanced journal entry and lines (Rs 200,000 = 20,000,000 paisas)
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'je_1',
              operationId: 'op_purchase_101',
              accountingDate: '2026-02-01',
              memo: const drift.Value('Purchase inventory recognition'),
              createdAt: DateTime.utc(2026, 2, 1),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'jl_1',
              entryId: 'je_1',
              accountType: 'asset',
              debitPaisa: const drift.Value(20000000),
              creditPaisa: const drift.Value(0),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'jl_2',
              entryId: 'je_1',
              accountType: 'liability',
              debitPaisa: const drift.Value(0),
              creditPaisa: const drift.Value(20000000),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('createSnapshot extracts data, validates GL balance, and persists snapshot', () async {
      final package = await service.createSnapshot(
        dealerId: testDealerId,
        dealerBusinessName: 'Afridi Coal Traders',
        retentionTier: 'daily',
      );

      final manifest = package.manifest;
      expect(manifest.dealerId, equals(testDealerId));
      expect(manifest.retentionTier, equals('daily'));
      expect(manifest.schemaVersion, equals(db.schemaVersion));
      expect(manifest.glIsBalanced, isTrue);
      expect(manifest.glTotalDebitsPaisa, equals(20000000));
      expect(manifest.glTotalCreditsPaisa, equals(20000000));
      expect(manifest.payloadChecksumSha256.length, equals(64));

      // Check stored in adapter
      final storedList = await storageAdapter.listSnapshots(
        dealerId: testDealerId,
      );
      expect(storedList.length, equals(1));
      expect(storedList.first.snapshotId, equals(manifest.snapshotId));

      final fetchedPkg = await service.fetchSnapshot(
        dealerId: testDealerId,
        snapshotId: manifest.snapshotId,
      );
      expect(fetchedPkg, isNotNull);
      expect(fetchedPkg!.payload.parties.length, equals(1));
      expect(
        fetchedPkg.payload.parties.first['name'],
        equals('Baloch Mining Group'),
      );
    });

    test(
      'listSnapshots returns multiple snapshots in chronological order',
      () async {
        final pkg1 = await service.createSnapshot(
          dealerId: testDealerId,
          retentionTier: 'manual',
        );
        await Future.delayed(const Duration(milliseconds: 10));
        final pkg2 = await service.createSnapshot(
          dealerId: testDealerId,
          retentionTier: 'weekly',
        );

        final list = await service.listSnapshots(dealerId: testDealerId);
        expect(list.length, equals(2));
        expect(list.first.snapshotId, equals(pkg2.manifest.snapshotId));
        expect(list.last.snapshotId, equals(pkg1.manifest.snapshotId));
      },
    );

    test(
      'createSnapshot throws StateError if general ledger is unbalanced',
      () async {
        // Insert unbalanced line
        await db
            .into(db.journalLines)
            .insert(
              JournalLinesCompanion.insert(
                id: 'jl_unbalanced',
                entryId: 'je_1',
                accountType: 'asset',
                debitPaisa: const drift.Value(5000000),
                creditPaisa: const drift.Value(0),
              ),
            );

        expect(
          () => service.createSnapshot(dealerId: testDealerId),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('UnbalancedJournalException'),
            ),
          ),
        );
      },
    );

    test('deleteSnapshot removes snapshot from remote storage', () async {
      final pkg = await service.createSnapshot(dealerId: testDealerId);
      expect(
        (await service.listSnapshots(dealerId: testDealerId)).length,
        equals(1),
      );

      final deleted = await service.deleteSnapshot(
        dealerId: testDealerId,
        snapshotId: pkg.manifest.snapshotId,
      );
      expect(deleted, isTrue);
      expect((await service.listSnapshots(dealerId: testDealerId)), isEmpty);
    });
  });
}
