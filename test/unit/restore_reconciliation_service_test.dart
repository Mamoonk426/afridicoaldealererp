import 'dart:convert';

import 'package:drift/drift.dart' as drift show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_manifest.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_package.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_payload.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/restore_reconciliation_models.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/restore_reconciliation_service.dart';

class MockCloudPullClient implements CloudPullClient {
  final List<CloudSyncEvent> events = [];

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    var filtered = events.where((e) => e.dealerId == dealerId).toList();
    if (afterCursor != null && afterCursor.isNotEmpty) {
      final idx = filtered.indexWhere((e) => e.cursor == afterCursor);
      if (idx != -1) {
        filtered = filtered.sublist(idx + 1);
      }
    }
    return filtered.take(limit).toList();
  }
}

void main() {
  setUpAll(() {
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('RestoreReconciliationService Unit & Integration Tests (CT-088)', () {
    late AppDatabase db;
    late RestoreReconciliationService reconService;
    const uuidService = UuidService();

    const testDealerId = '11111111-1111-4111-8111-111111111111';

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      reconService = RestoreReconciliationService(
        database: db,
        uuidService: uuidService,
      );

      // Seed Dealer Profile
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

      // Seed Initial Device
      await db
          .into(db.devices)
          .insert(
            DevicesCompanion.insert(
              id: '33333333-3333-4333-8333-333333333333',
              deviceUuid: '22222222-2222-4222-8222-222222222222',
              devicePrefix: 'DSK1',
              nextDealSeq: const drift.Value(10),
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    BackupPackage createPackage({
      required List<String> operationIds,
      DateTime? exportedAt,
    }) {
      final exportTime = exportedAt ?? DateTime.utc(2026, 1, 10, 12, 0, 0);

      final journalEntries = operationIds
          .map(
            (opId) => {
              'id': 'je_$opId',
              'operationId': opId,
              'accountingDate': '2026-01-10',
              'memo': 'Test entry $opId',
              'createdAt': exportTime.toIso8601String(),
            },
          )
          .toList();

      final journalLines = <Map<String, dynamic>>[];
      for (final je in journalEntries) {
        journalLines.add({
          'id': 'jl_dr_${je['operationId']}',
          'entryId': je['id'],
          'accountType': 'asset',
          'debitPaisa': 5000000,
          'creditPaisa': 0,
        });
        journalLines.add({
          'id': 'jl_cr_${je['operationId']}',
          'entryId': je['id'],
          'accountType': 'liability',
          'debitPaisa': 0,
          'creditPaisa': 5000000,
        });
      }

      final payload = BackupPayload(
        dealerProfile: {
          'id': testDealerId,
          'businessName': 'Afridi Coal Traders',
        },
        parties: [
          {
            'id': 'party_quetta_1',
            'dealerId': testDealerId,
            'name': 'Quetta Pit 1',
          },
        ],
        bankAccounts: [
          {
            'id': 'bank_meezan_1',
            'dealerId': testDealerId,
            'accountLabel': 'Meezan Bank Quetta',
            'accountType': 'BANK',
          },
        ],
        deals: [
          {
            'id': 'deal_1',
            'dealerId': testDealerId,
            'dealNumber': 'D-DSK1-00001',
            'devicePrefix': 'DSK1',
            'localSequence': 1,
            'status': 'pending_sale',
          },
        ],
        devices: [
          {
            'id': '33333333-3333-4333-8333-333333333333',
            'deviceUuid': '22222222-2222-4222-8222-222222222222',
            'devicePrefix': 'DSK1',
            'nextDealSeq': 5, // older sequence in backup
          },
        ],
        journalEntries: journalEntries,
        journalLines: journalLines,
      );

      final checksum = BackupPackage.calculatePayloadChecksum(payload);
      final manifest = BackupManifest(
        manifestVersion: 1,
        schemaVersion: 1,
        exportId: uuidService.generate(),
        exportedAt: exportTime,
        dealerId: testDealerId,
        dealerBusinessName: 'Afridi Coal Traders',
        deviceId: '22222222-2222-4222-8222-222222222222',
        devicePrefix: 'DSK1',
        appVersion: '1.0.0+1',
        entityCounts: payload.getEntityCounts(),
        payloadChecksumSha256: checksum,
      ).withComputedChecksum();

      return BackupPackage(manifest: manifest, payload: payload);
    }

    test('capturePreRestoreState captures pending outbox events, watermarks, and max device sequence', () async {
      // 1. Insert pending and failed outbox operations
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'outbox_1',
              operationId: 'op_unpushed_1',
              aggregateType: 'PAYMENT_VOUCHER',
              aggregateId: 'pv_1',
              eventType: 'PAYMENT_MADE',
              payloadJson: jsonEncode({
                'party_id': 'party_quetta_1',
                'amount_paisa': 100000,
              }),
              status: const drift.Value('pending'),
              createdAt: DateTime.utc(2026, 1, 15, 10, 0),
            ),
          );

      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'outbox_2',
              operationId: 'op_unpushed_2',
              aggregateType: 'DEAL',
              aggregateId: 'deal_2',
              eventType: 'PURCHASE_CONFIRMED',
              payloadJson: jsonEncode({'deal_id': 'deal_1'}),
              status: const drift.Value('failed'),
              createdAt: DateTime.utc(2026, 1, 15, 11, 0),
            ),
          );

      // Already synced outbox event should NOT be captured as unpushed
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'outbox_synced',
              operationId: 'op_already_synced',
              aggregateType: 'PAYMENT_VOUCHER',
              aggregateId: 'pv_synced',
              eventType: 'PAYMENT_MADE',
              payloadJson: jsonEncode({'amount_paisa': 50000}),
              status: const drift.Value('synced'),
              createdAt: DateTime.utc(2026, 1, 12),
            ),
          );

      // 2. Set pull watermark
      await db
          .into(db.syncWatermarks)
          .insert(
            SyncWatermarksCompanion.insert(
              streamName: 'cloud_pull',
              lastCursor: const drift.Value('cursor-050'),
              lastAckOperationId: const drift.Value('op_acked_prev'),
              updatedAt: DateTime.utc(2026, 1, 15),
            ),
          );

      // 3. Capture state
      final preState = await reconService.capturePreRestoreState();

      expect(preState.unpushedOutboxEvents.length, equals(2));
      expect(
        preState.unpushedOutboxEvents.map((e) => e.operationId),
        containsAll(['op_unpushed_1', 'op_unpushed_2']),
      );
      expect(preState.currentPullWatermark, isNotNull);
      expect(preState.currentPullWatermark!.lastCursor, equals('cursor-050'));
      expect(preState.maxDeviceSequences['DSK1'], equals(10));
    });

    test('coordinatePostRestoreInvariants seeds inbox_dedup and protects device sequence from regression', () async {
      final package = createPackage(operationIds: ['op_hist_1', 'op_hist_2']);

      final preState = PreRestoreSyncState(
        unpushedOutboxEvents: const [],
        currentPullWatermark: null,
        maxDeviceSequences: {
          'DSK1': 14,
        }, // High-water mark on active device is 14
        capturedAt: DateTime.utc(2026, 1, 15),
      );

      // Execute coordination
      final seededCount = await reconService.coordinatePostRestoreInvariants(
        preState: preState,
        package: package,
      );

      expect(seededCount, equals(2));

      // 1. Verify inbox_dedup contains both operation IDs
      final dedupRows = await db.select(db.inboxDedup).get();
      final dedupOpIds = dedupRows.map((r) => r.operationId).toSet();
      expect(dedupOpIds, contains('op_hist_1'));
      expect(dedupOpIds, contains('op_hist_2'));

      // 2. Verify cloud_pull watermark was reset to allow subsequent cloud pull
      final pullWatermark = await (db.select(
        db.syncWatermarks,
      )..where((t) => t.streamName.equals('cloud_pull'))).getSingle();
      expect(pullWatermark.lastCursor, isNull);

      // 3. Verify nextDealSeq on device did not regress to backup's older value (5), but remained >= 14
      final dev = await db.select(db.devices).getSingle();
      expect(dev.nextDealSeq, equals(14));
    });

    test('reconcileUnpushedOperations preserves unpushed changes: re-enqueues valid, flags broken references as conflicts', () async {
      // 1. Seed Restored Master Data
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: 'party_quetta_1',
              dealerId: testDealerId,
              name: 'Quetta Pit 1',
              normalizedName: 'quetta pit 1',
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: 'bank_meezan_1',
              dealerId: testDealerId,
              accountLabel: 'Meezan Bank Quetta',
              accountType: 'BANK',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: 'deal_1',
              dealerId: testDealerId,
              dealNumber: 'D-DSK1-00001',
              devicePrefix: 'DSK1',
              localSequence: 1,
              status: 'pending_sale',
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      final package = createPackage(operationIds: ['op_hist_1']);

      // 2. Build 4 test unpushed operations:
      // a) op_already_in_backup -> alreadyRestored
      // b) op_already_synced -> alreadySynced
      // c) op_compatible -> requeued in sync_outbox
      // d) op_missing_party -> conflicted in sync_conflicts
      final preState = PreRestoreSyncState(
        unpushedOutboxEvents: [
          SyncOutboxData(
            id: 'unpushed_1',
            operationId: 'op_hist_1', // already in package
            aggregateType: 'PAYMENT_VOUCHER',
            aggregateId: 'pv_1',
            eventType: 'PAYMENT_MADE',
            payloadJson: jsonEncode({'amount_paisa': 1000}),
            payloadHash: '',
            status: 'pending',
            retryCount: 0,
            createdAt: DateTime.utc(2026, 1, 15),
            schemaVersion: 1,
          ),
          SyncOutboxData(
            id: 'unpushed_2',
            operationId: 'op_remote_acked', // acknowledged on server
            aggregateType: 'PAYMENT_VOUCHER',
            aggregateId: 'pv_2',
            eventType: 'PAYMENT_MADE',
            payloadJson: jsonEncode({'amount_paisa': 2000}),
            payloadHash: '',
            status: 'pending',
            retryCount: 0,
            createdAt: DateTime.utc(2026, 1, 15),
            schemaVersion: 1,
          ),
          SyncOutboxData(
            id: 'unpushed_3',
            operationId: 'op_compatible', // valid party & account exist
            aggregateType: 'PAYMENT_VOUCHER',
            aggregateId: 'pv_3',
            eventType: 'PAYMENT_MADE',
            payloadJson: jsonEncode({
              'party_id': 'party_quetta_1',
              'account_id': 'bank_meezan_1',
              'amount_paisa': 500000,
            }),
            payloadHash: 'hash3',
            status: 'pending',
            retryCount: 0,
            createdAt: DateTime.utc(2026, 1, 15),
            schemaVersion: 1,
          ),
          SyncOutboxData(
            id: 'unpushed_4',
            operationId: 'op_broken_ref', // references party_lost_999 which does NOT exist
            aggregateType: 'PAYMENT_VOUCHER',
            aggregateId: 'pv_4',
            eventType: 'PAYMENT_MADE',
            payloadJson: jsonEncode({
              'party_id': 'party_lost_999',
              'amount_paisa': 750000,
            }),
            payloadHash: 'hash4',
            status: 'pending',
            retryCount: 0,
            createdAt: DateTime.utc(2026, 1, 15),
            schemaVersion: 1,
          ),
        ],
        currentPullWatermark: null,
        maxDeviceSequences: {'DSK1': 10},
        capturedAt: DateTime.utc(2026, 1, 15),
        unpushedJournalEntries: [
          JournalEntry(
            id: 'journal_compatible_1',
            operationId: 'op_compatible',
            accountingDate: '2026-01-15',
            memo: 'Compatible payment voucher',
            reversalOfEntryId: null,
            isReversed: false,
            createdAt: DateTime.utc(2026, 1, 15),
          ),
        ],
        unpushedJournalLines: [
          JournalLine(
            id: 'line_compatible_1',
            entryId: 'journal_compatible_1',
            accountId: null,
            partyId: 'party_quetta_1',
            accountType: 'asset',
            debitPaisa: 500000,
            creditPaisa: 0,
            memo: null,
          ),
          JournalLine(
            id: 'line_compatible_2',
            entryId: 'journal_compatible_1',
            accountId: 'bank_meezan_1',
            partyId: null,
            accountType: 'asset',
            debitPaisa: 0,
            creditPaisa: 500000,
            memo: null,
          ),
        ],
        unpushedPaymentVouchers: [
          PaymentVoucher(
            id: 'pv_compatible_1',
            operationId: 'op_compatible',
            dealerId: testDealerId,
            voucherType: 'party_payment_made',
            accountId: 'bank_meezan_1',
            destinationAccountId: null,
            partyId: 'party_quetta_1',
            dealId: null,
            amountPaisa: 500000,
            paymentDate: '2026-01-15',
            notes: 'Test payment',
            isReversed: false,
            reversalOfId: null,
            createdAt: DateTime.utc(2026, 1, 15),
          ),
        ],
      );

      final report = await reconService.reconcileUnpushedOperations(
        preState: preState,
        package: package,
        remotelyAcknowledgedOpIds: {'op_remote_acked'},
      );

      // Verify counts
      expect(report.unpushedOperationsTotal, equals(4));
      expect(report.operationsAlreadyRestored, equals(1));
      expect(report.operationsAlreadySynced, equals(1));
      expect(report.operationsRequeued, equals(1));
      expect(report.operationsConflicted, equals(1));

      // Verify compatible operation was safely re-enqueued to sync_outbox
      final outboxItems = await db.select(db.syncOutbox).get();
      expect(outboxItems.length, equals(1));
      expect(outboxItems.first.operationId, equals('op_compatible'));
      expect(outboxItems.first.status, equals('pending'));

      // Verify missing local financial effects were restored into SQLite (CT-088)
      final restoredVouchers = await db.select(db.paymentVouchers).get();
      expect(
        restoredVouchers.any((v) => v.operationId == 'op_compatible'),
        isTrue,
      );

      final restoredJournals = await db.select(db.journalEntries).get();
      expect(
        restoredJournals.any((j) => j.operationId == 'op_compatible'),
        isTrue,
      );

      final restoredLines = await db.select(db.journalLines).get();
      expect(
        restoredLines.any((l) => l.entryId == 'journal_compatible_1'),
        isTrue,
      );

      // Verify broken operation was preserved in sync_conflicts (zero silent loss)
      final conflicts = await db.select(db.syncConflicts).get();
      expect(conflicts.length, equals(1));
      expect(conflicts.first.operationId, equals('op_broken_ref'));
      expect(conflicts.first.conflictType, equals('RESTORE_UNSYNCED_MUTATION'));
      expect(conflicts.first.status, equals('open'));
      expect(conflicts.first.detailsJson, contains('party_lost_999'));
    });

    test('ACCEPTANCE: Older restore cannot silently overwrite or duplicate newer remote/device events (CT-088)', () async {
      const supplierPartyId = '55555555-5555-4555-8555-555555555555';
      const bankAccountId = '66666666-6666-4666-8666-666666666666';

      // -----------------------------------------------------------------------
      // Setup: Master Data
      // -----------------------------------------------------------------------
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId,
              dealerId: testDealerId,
              name: 'Alpha Mines Quetta',
              normalizedName: 'alpha mines quetta',
              isSupplier: const drift.Value(true),
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId,
              dealerId: testDealerId,
              accountLabel: 'Meezan Bank Quetta',
              accountType: 'BANK',
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );

      // -----------------------------------------------------------------------
      // Step 1: Older Backup at T1 (Jan 10)
      // Contains Initial Purchase of Rs. 1,000,000 (op_t1_purchase)
      // -----------------------------------------------------------------------
      final packageT1 = createPackage(
        operationIds: ['op_t1_purchase'],
        exportedAt: DateTime.utc(2026, 1, 10, 10, 0, 0),
      );

      // Hydrate DB with package T1
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'je_t1',
              operationId: 'op_t1_purchase',
              accountingDate: '2026-01-10',
              memo: const drift.Value('T1 Initial Purchase'),
              createdAt: DateTime.utc(2026, 1, 10),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'jl_t1_dr',
              entryId: 'je_t1',
              accountType: 'asset',
              debitPaisa: const drift.Value(
                100000000,
              ), // Rs. 1,000,000 Inventory
              creditPaisa: const drift.Value(0),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'jl_t1_cr',
              entryId: 'je_t1',
              partyId: const drift.Value(supplierPartyId),
              accountType: 'liability',
              debitPaisa: const drift.Value(0),
              creditPaisa: const drift.Value(
                100000000,
              ), // Rs. 1,000,000 Supplier Payable
            ),
          );

      // Pre-Restore Sync State on Device 1
      final preState = PreRestoreSyncState(
        unpushedOutboxEvents: const [],
        currentPullWatermark: null,
        maxDeviceSequences: {'DSK1': 5},
        capturedAt: DateTime.utc(2026, 1, 20),
      );

      // Coordinate post-restore invariants for package T1
      await reconService.coordinatePostRestoreInvariants(
        preState: preState,
        package: packageT1,
      );

      // -----------------------------------------------------------------------
      // Step 2: Remote Cloud Stream Progresses on other devices (T2 and T3)
      // Cloud Stream has:
      // - Event 1 (at cursor-001): op_t1_purchase (already inside T1 backup!)
      // - Event 2 (at cursor-002): op_t2_payment (Newer remote payment of Rs. 400,000 made on Device 2)
      // - Event 3 (at cursor-003): op_t3_payment (Newer remote payment of Rs. 200,000 made on Device 2)
      // -----------------------------------------------------------------------
      final mockCloud = MockCloudPullClient();

      mockCloud.events.add(
        CloudSyncEvent(
          id: 'cloud_1',
          operationId: 'op_t1_purchase', // SAME OP ID as in T1 backup!
          dealerId: testDealerId,
          aggregateType: 'PURCHASE',
          aggregateId: 'purch_1',
          eventType: 'PURCHASE_CONFIRMED',
          payload: {'amount_paisa': 100000000},
          createdAt: DateTime.utc(2026, 1, 10),
          cursor: 'cursor-001',
          journalEntry: CloudJournalEntryDto(
            id: 'je_cloud_1',
            operationId: 'op_t1_purchase',
            accountingDate: '2026-01-10',
            memo: 'Cloud purchase copy',
            lines: [
              CloudJournalLineDto(
                id: 'jl_c1_dr',
                accountType: 'asset',
                debitPaisa: 100000000,
                creditPaisa: 0,
              ),
              CloudJournalLineDto(
                id: 'jl_c1_cr',
                partyId: supplierPartyId,
                accountType: 'liability',
                debitPaisa: 0,
                creditPaisa: 100000000,
              ),
            ],
          ),
        ),
      );

      mockCloud.events.add(
        CloudSyncEvent(
          id: 'cloud_2',
          operationId: 'op_t2_payment', // NEWER REMOTE EVENT
          dealerId: testDealerId,
          aggregateType: 'PAYMENT_VOUCHER',
          aggregateId: 'pv_t2',
          eventType: 'PAYMENT_MADE',
          payload: {
            'party_id': supplierPartyId,
            'account_id': bankAccountId,
            'amount_paisa': 40000000,
          },
          createdAt: DateTime.utc(2026, 1, 15),
          cursor: 'cursor-002',
          journalEntry: CloudJournalEntryDto(
            id: 'je_cloud_2',
            operationId: 'op_t2_payment',
            accountingDate: '2026-01-15',
            memo: 'Newer remote payment 1',
            lines: [
              CloudJournalLineDto(
                id: 'jl_c2_dr',
                partyId: supplierPartyId,
                accountType: 'liability',
                debitPaisa: 40000000, // Debit supplier payable Rs. 400,000
                creditPaisa: 0,
              ),
              CloudJournalLineDto(
                id: 'jl_c2_cr',
                accountId: bankAccountId,
                accountType: 'asset',
                debitPaisa: 0,
                creditPaisa: 40000000,
              ),
            ],
          ),
        ),
      );

      mockCloud.events.add(
        CloudSyncEvent(
          id: 'cloud_3',
          operationId: 'op_t3_payment', // NEWER REMOTE EVENT
          dealerId: testDealerId,
          aggregateType: 'PAYMENT_VOUCHER',
          aggregateId: 'pv_t3',
          eventType: 'PAYMENT_MADE',
          payload: {
            'party_id': supplierPartyId,
            'account_id': bankAccountId,
            'amount_paisa': 20000000,
          },
          createdAt: DateTime.utc(2026, 1, 18),
          cursor: 'cursor-003',
          journalEntry: CloudJournalEntryDto(
            id: 'je_cloud_3',
            operationId: 'op_t3_payment',
            accountingDate: '2026-01-18',
            memo: 'Newer remote payment 2',
            lines: [
              CloudJournalLineDto(
                id: 'jl_c3_dr',
                partyId: supplierPartyId,
                accountType: 'liability',
                debitPaisa: 20000000, // Debit supplier payable Rs. 200,000
                creditPaisa: 0,
              ),
              CloudJournalLineDto(
                id: 'jl_c3_cr',
                accountId: bankAccountId,
                accountType: 'asset',
                debitPaisa: 0,
                creditPaisa: 20000000,
              ),
            ],
          ),
        ),
      );

      // -----------------------------------------------------------------------
      // Step 3: Run CloudPullService after restore on Device 1
      // -----------------------------------------------------------------------
      final projections = ProjectionsService(db);
      final pullService = CloudPullService(
        db: db,
        pullClient: mockCloud,
        projectionsService: projections,
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );

      // Prior to pull: Supplier payable is Rs. 1,000,000 (signed balance -Rs. 1,000,000)
      final prePullBal = await projections.getPartyBalance(
        PartyId(supplierPartyId),
      );
      expect(
        prePullBal.signedNetBalance,
        equals(PkrAmount.fromRupees(-1000000)),
      );

      // Execute pull and replay
      final pullResult = await pullService.pullAndReplay(
        dealerId: testDealerId,
      );

      // CRITICAL ASSERTIONS:
      // 1. Total events pulled: 3
      expect(pullResult.eventsPulled, equals(3));
      // 2. Events applied: 2 (op_t2_payment and op_t3_payment)
      expect(pullResult.eventsApplied, equals(2));
      // 3. Events skipped as duplicate: 1 (op_t1_purchase was recognized from inbox_dedup and NEVER duplicated!)
      expect(pullResult.eventsSkippedDuplicate, equals(1));
      // 4. Watermark successfully advanced to cursor-003
      expect(pullResult.lastCursor, equals('cursor-003'));

      // 5. Post-restore projections converged cleanly without duplicate entries!
      // Initial payable: 1,000,000
      // Newer payments applied: 400,000 + 200,000 = 600,000
      // Net remaining payable: 1,000,000 - 600,000 = 400,000 (signed balance -Rs. 400,000)
      final postPullBal = await projections.getPartyBalance(
        PartyId(supplierPartyId),
      );
      expect(
        postPullBal.signedNetBalance,
        equals(PkrAmount.fromRupees(-400000)),
      );

      // 6. Bank outflow recorded from newer remote events (-Rs. 600,000)
      final bankBal = await projections.getAccountBalance(
        AccountId(bankAccountId),
      );
      expect(bankBal.currentBalance, equals(PkrAmount.fromRupees(-600000)));

      // 7. Double-entry ledger remains 100% balanced across entire restored + replayed history
      final glCheck = await db
          .customSelect(
            'SELECT COALESCE(SUM(debit_paisa), 0) AS total_debits, '
            '       COALESCE(SUM(credit_paisa), 0) AS total_credits '
            'FROM journal_lines;',
          )
          .getSingle();
      expect(
        glCheck.read<int>('total_debits'),
        equals(glCheck.read<int>('total_credits')),
      );
    });
  });
}
