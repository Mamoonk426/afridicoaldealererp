import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/models/sync_conflict.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/dependency_ordering_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_retry_worker.dart';
import 'package:afridicoaldealererp/core/sync/services/sync_conflict_policy.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

/// Centralized cloud storage simulation managing global event log with sequential cursors (CT-083).
class SimulatedCentralCloud implements OutboxDispatcher, CloudPullClient {
  SimulatedCentralCloud({required this.uuidService});

  final UuidService uuidService;
  final List<CloudSyncEvent> eventLog = [];
  final Map<String, String> operationCommitMap = {};
  final Map<String, AppDatabase> registeredDatabases = {};
  int _sequenceCounter = 0;

  void registerDeviceDatabase(String devicePrefix, AppDatabase db) {
    registeredDatabases[devicePrefix] = db;
  }

  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData entry) async {
    final opId = entry.operationId.toLowerCase();

    // Deduplication check (Idempotent server ack per Architecture §7 & §10)
    if (operationCommitMap.containsKey(opId)) {
      return OutboxDispatchResult.success(
        remoteCommitId: operationCommitMap[opId],
        rawResponse: {'status': 'duplicate', 'operation_id': opId},
      );
    }

    _sequenceCounter++;
    final commitId = 'cmt_${_sequenceCounter.toString().padLeft(6, '0')}';
    final cursor = 'cur_${_sequenceCounter.toString().padLeft(6, '0')}';
    operationCommitMap[opId] = commitId;

    Map<String, dynamic> payload = {};
    try {
      payload = jsonDecode(entry.payloadJson) as Map<String, dynamic>;
    } catch (_) {
      payload = {'raw': entry.payloadJson};
    }

    // Lookup double-entry journal from sending device database if registered
    CloudJournalEntryDto? cloudJournal;
    for (final db in registeredDatabases.values) {
      final je = await (db.select(
        db.journalEntries,
      )..where((tbl) => tbl.operationId.equals(opId))).getSingleOrNull();
      if (je != null) {
        final lines = await (db.select(
          db.journalLines,
        )..where((tbl) => tbl.entryId.equals(je.id))).get();
        cloudJournal = CloudJournalEntryDto(
          id: je.id,
          operationId: je.operationId,
          accountingDate: je.accountingDate,
          memo: je.memo,
          reversalOfEntryId: je.reversalOfEntryId,
          isReversed: je.isReversed,
          lines: lines
              .map(
                (l) => CloudJournalLineDto(
                  id: l.id,
                  accountId: l.accountId,
                  partyId: l.partyId,
                  accountType: l.accountType,
                  debitPaisa: l.debitPaisa,
                  creditPaisa: l.creditPaisa,
                  memo: l.memo,
                ),
              )
              .toList(),
        );
        break;
      }
    }

    final cloudEvent = CloudSyncEvent(
      id: uuidService.generate(),
      operationId: opId,
      dealerId: entry.dealerId ?? 'dealer-001',
      aggregateType: entry.aggregateType.toUpperCase(),
      aggregateId: entry.aggregateId,
      eventType: entry.eventType,
      payload: payload,
      createdAt: entry.createdAt,
      cursor: cursor,
      journalEntry: cloudJournal,
    );

    eventLog.add(cloudEvent);

    return OutboxDispatchResult.success(
      remoteCommitId: commitId,
      rawResponse: {
        'status': 'applied',
        'operation_id': opId,
        'commit_id': commitId,
      },
    );
  }

  /// Broadcasts an explicitly formed cloud event into the central stream (e.g. for divergence / out-of-order tests).
  void ingestRawEvent(CloudSyncEvent event) {
    _sequenceCounter++;
    final cursor = 'cur_${_sequenceCounter.toString().padLeft(6, '0')}';
    final eventWithCursor = CloudSyncEvent(
      id: event.id,
      operationId: event.operationId.toLowerCase(),
      dealerId: event.dealerId,
      aggregateType: event.aggregateType,
      aggregateId: event.aggregateId,
      eventType: event.eventType,
      payload: event.payload,
      createdAt: event.createdAt,
      cursor: cursor,
      journalEntry: event.journalEntry,
    );
    eventLog.add(eventWithCursor);
    operationCommitMap[event.operationId.toLowerCase()] = 'cmt_$cursor';
  }

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    if (afterCursor == null || afterCursor.isEmpty) {
      return eventLog.take(limit).toList();
    }

    final startIndex = eventLog.indexWhere((e) => e.cursor == afterCursor);
    if (startIndex == -1) {
      return eventLog.take(limit).toList();
    }

    return eventLog.skip(startIndex + 1).take(limit).toList();
  }
}

/// Simulated client device terminal running an isolated SQLite in-memory database.
class DeviceTerminal {
  DeviceTerminal({
    required this.devicePrefix,
    required this.deviceId,
    required this.dealerId,
    required this.cloud,
    required this.uuidService,
  }) {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    cloud.registerDeviceDatabase(devicePrefix, db);

    connectivity = ControllableNetworkConnectivityService(initialOnline: false);
    unitOfWork = UnitOfWork(db: db, uuidService: uuidService);
    projectionsService = ProjectionsService(db);
    dealService = DealService(
      database: db,
      uuidService: uuidService,
      unitOfWork: unitOfWork,
      dealerId: dealerId,
    );
    paymentService = PaymentService(
      db: db,
      unitOfWork: unitOfWork,
      uuidService: uuidService,
      projectionsService: projectionsService,
    );
    dependencyService = DependencyOrderingService(
      db: db,
      uuidService: uuidService,
    );
    conflictPolicy = SyncConflictPolicy(db: db);
    retryWorker = OutboxRetryWorker(
      db: db,
      dispatcher: cloud,
      connectivityService: connectivity,
    );
    pullService = CloudPullService(
      db: db,
      pullClient: cloud,
      projectionsService: projectionsService,
      dependencyService: dependencyService,
      conflictPolicy: conflictPolicy,
      connectivityService: connectivity,
    );
  }

  final String devicePrefix;
  final DeviceId deviceId;
  final String dealerId;
  final SimulatedCentralCloud cloud;
  final UuidService uuidService;

  late final AppDatabase db;
  late final ControllableNetworkConnectivityService connectivity;
  late final UnitOfWork unitOfWork;
  late final ProjectionsService projectionsService;
  late final DealService dealService;
  late final PaymentService paymentService;
  late final DependencyOrderingService dependencyService;
  late final SyncConflictPolicy conflictPolicy;
  late final OutboxRetryWorker retryWorker;
  late final CloudPullService pullService;

  Future<void> initializeSeedData({
    required PartyId supplierId,
    required PartyId customerId,
    required AccountId bankAccountId,
    required BusinessDate goLiveDate,
  }) async {
    final now = DateTime(2026, 10, 25);

    // 1. Dealer profile & Device installation identity
    await db
        .into(db.dealerProfiles)
        .insert(
          DealerProfilesCompanion.insert(
            id: dealerId,
            businessName: 'Afridi Coal Traders',
            currency: const Value('PKR'),
            weightUnit: const Value('MT'),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.devices)
        .insert(
          DevicesCompanion.insert(
            id: deviceId.value,
            deviceUuid: deviceId.value,
            devicePrefix: devicePrefix,
            createdAt: now,
          ),
        );

    // 2. Shared Master Parties
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: supplierId.value,
            dealerId: dealerId,
            name: 'Balochistan Mining Corp',
            normalizedName: 'balochistan mining corp',
            isSupplier: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: customerId.value,
            dealerId: dealerId,
            name: 'Lucky Cement Industries',
            normalizedName: 'lucky cement industries',
            isCustomer: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );

    // 3. Shared Bank Account
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: bankAccountId.value,
            dealerId: dealerId,
            accountType: 'BANK',
            accountLabel: 'MCB Islamic - Main Ops',
            bankName: const Value('MCB Bank'),
            accountNumber: const Value('0987-12345678'),
            createdAt: now,
          ),
        );

    // 4. Initial Go-Live Cutoff and Starting Balances
    await db
        .into(db.accountingPeriods)
        .insert(
          AccountingPeriodsCompanion.insert(
            id: 'period_2026_10',
            periodName: '2026-10',
            startDate: '2026-10-01',
            endDate: '2026-10-31',
            isClosed: const Value(false),
          ),
        );

    // Starting funds in bank account: Rs 2,000,000 (200,000,000 paisa)
    final initialEntryId = uuidService.generate();
    await db
        .into(db.journalEntries)
        .insert(
          JournalEntriesCompanion.insert(
            id: initialEntryId,
            operationId: 'op_opening_$devicePrefix',
            accountingDate: goLiveDate.toIsoDate(),
            memo: const Value('Go-live opening bank funds'),
            createdAt: now,
          ),
        );
    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: uuidService.generate(),
            entryId: initialEntryId,
            accountId: Value(bankAccountId.value),
            accountType: 'asset',
            debitPaisa: const Value(200000000), // Rs 2,000,000
            creditPaisa: const Value(0),
            memo: const Value('Opening liquid funds'),
          ),
        );
    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: uuidService.generate(),
            entryId: initialEntryId,
            accountType: 'equity',
            debitPaisa: const Value(0),
            creditPaisa: const Value(200000000),
            memo: const Value('Owner equity capital'),
          ),
        );
  }

  Future<void> dispose() async {
    retryWorker.stopPeriodicSync();
    await db.close();
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group(
    'CT-083: Concurrent Multi-Device Synchronization Integration Test Suite',
    () {
      const uuidService = UuidService();
      late SimulatedCentralCloud cloud;
      late DeviceTerminal device1;
      late DeviceTerminal device2;

      const dealerId = 'dealer-001';
      final supplierId = PartyId('11111111-1111-4111-8111-111111111111');
      final customerId = PartyId('22222222-2222-4222-8222-222222222222');
      final bankAccountId = AccountId('33333333-3333-4333-8333-333333333333');
      final goLiveDate = BusinessDate(2026, 10, 1);

      setUp(() async {
        cloud = SimulatedCentralCloud(uuidService: uuidService);

        // Terminal 1: Desktop Terminal (Prefix 'DSK1')
        device1 = DeviceTerminal(
          devicePrefix: 'DSK1',
          deviceId: DeviceId('44444444-4444-4444-8444-444444444444'),
          dealerId: dealerId,
          cloud: cloud,
          uuidService: uuidService,
        );

        // Terminal 2: Mobile / Weighbridge Terminal (Prefix 'MOB1')
        device2 = DeviceTerminal(
          devicePrefix: 'MOB1',
          deviceId: DeviceId('55555555-5555-4555-8555-555555555555'),
          dealerId: dealerId,
          cloud: cloud,
          uuidService: uuidService,
        );

        await device1.initializeSeedData(
          supplierId: supplierId,
          customerId: customerId,
          bankAccountId: bankAccountId,
          goLiveDate: goLiveDate,
        );

        await device2.initializeSeedData(
          supplierId: supplierId,
          customerId: customerId,
          bankAccountId: bankAccountId,
          goLiveDate: goLiveDate,
        );
      });

      tearDown(() async {
        await device1.dispose();
        await device2.dispose();
      });

      test('Scenario 1: Two offline devices create deals and confirm purchases without number collision or lost journals (CT-030 / CT-083 Acceptance)', () async {
        // 1. Both devices operate strictly offline
        expect(device1.connectivity.isOnline, isFalse);
        expect(device2.connectivity.isOnline, isFalse);

        // 2. Device 1 creates deal D-DSK1-000001 and confirms purchase of 20 MT @ Rs 35,000/MT (Rs 700,000)
        final deal1 = await device1.dealService.createDraftDeal(
          devicePrefix: 'DSK1',
          localSequence: 1,
          dealNumber: 'D-DSK1-000001',
        );
        await device1.dealService.recordPurchase(
          dealId: deal1.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 20),
          purchasedWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 3500000, // Rs 35,000 / MT
          mineName: 'Chamalang Pit A',
          isDraft: true,
        );
        final opId1 = uuidService.generateOperationId();
        final agg1 = await device1.dealService.confirmPurchasePosting(
          dealId: deal1.id,
          operationId: opId1,
        );
        expect(agg1.deal.dealNumber, equals('D-DSK1-000001'));
        expect(agg1.deal.status, equals(DealStatus.pendingSale));

        // 3. Device 2 concurrently creates deal D-MOB1-000001 and confirms purchase of 15 MT @ Rs 36,000/MT (Rs 540,000)
        final deal2 = await device2.dealService.createDraftDeal(
          devicePrefix: 'MOB1',
          localSequence: 1,
          dealNumber: 'D-MOB1-000001',
        );
        await device2.dealService.recordPurchase(
          dealId: deal2.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 21),
          purchasedWeight: WeightMt.fromMt(15.0),
          ratePaisaPerMt: 3600000, // Rs 36,000 / MT
          mineName: 'Duki Pit B',
          isDraft: true,
        );
        final opId2 = uuidService.generateOperationId();
        final agg2 = await device2.dealService.confirmPurchasePosting(
          dealId: deal2.id,
          operationId: opId2,
        );
        expect(agg2.deal.dealNumber, equals('D-MOB1-000001'));
        expect(agg2.deal.status, equals(DealStatus.pendingSale));

        // Invariant Check A: Permanent Display Number Allocation (No Collision)
        expect(deal1.dealNumber, isNot(equals(deal2.dealNumber)));
        expect(deal1.dealNumber, equals('D-DSK1-000001'));
        expect(deal2.dealNumber, equals('D-MOB1-000001'));

        // 4. Both devices connect to network and push outbox entries to cloud
        device1.connectivity.setOnline(true);
        device2.connectivity.setOnline(true);

        final pushedD1 = await device1.retryWorker.processPendingQueue();
        final pushedD2 = await device2.retryWorker.processPendingQueue();
        expect(pushedD1, greaterThanOrEqualTo(1));
        expect(pushedD2, greaterThanOrEqualTo(1));

        // Each device sends its draft snapshots followed by its posting.
        expect(
          cloud.eventLog
              .where((event) => event.eventType == 'PURCHASE_CONFIRMED')
              .length,
          equals(2),
        );

        // 5. Cross-device synchronization:
        // Device 1 pulls Device 2's event; Device 2 pulls Device 1's event
        final pullResult1 = await device1.pullService.pullAndReplay(
          dealerId: dealerId,
        );
        final pullResult2 = await device2.pullService.pullAndReplay(
          dealerId: dealerId,
        );

        expect(pullResult1.isSuccess, isTrue, reason: pullResult1.errorMessage);
        expect(pullResult2.isSuccess, isTrue, reason: pullResult2.errorMessage);
        expect(pullResult1.eventsApplied, greaterThanOrEqualTo(1));
        expect(pullResult2.eventsApplied, greaterThanOrEqualTo(1));

        // 6. Projections & Ledgers Verification on BOTH devices:
        final d1Deals = await device1.db.select(device1.db.deals).get();
        final d2Deals = await device2.db.select(device2.db.deals).get();

        // Both devices must have both deals (D-DSK1-000001 and D-MOB1-000001)
        expect(d1Deals.length, equals(2));
        expect(d2Deals.length, equals(2));
        expect(
          d1Deals.map((d) => d.dealNumber).toSet(),
          equals({'D-DSK1-000001', 'D-MOB1-000001'}),
        );
        expect(
          d2Deals.map((d) => d.dealNumber).toSet(),
          equals({'D-DSK1-000001', 'D-MOB1-000001'}),
        );

        // Verify Double-Entry Accounting: No lost journals!
        // Total supplier liability = Rs 700,000 + Rs 540,000 = Rs 1,240,000 (Credit -1,240,000)
        final d1SupplierBalance = await device1.projectionsService
            .getPartyLedgerStatement(supplierId);
        final d2SupplierBalance = await device2.projectionsService
            .getPartyLedgerStatement(supplierId);

        expect(
          d1SupplierBalance.closingSignedBalance.paisa,
          equals(-124000000),
        );
        expect(
          d2SupplierBalance.closingSignedBalance.paisa,
          equals(-124000000),
        );
        expect(
          d1SupplierBalance.closingSignedBalance,
          equals(d2SupplierBalance.closingSignedBalance),
        );
      });

      test('Scenario 2: Concurrent multi-device payments update party and bank accounts without overwriting absolute balances (SY-03 / CT-083 Acceptance)', () async {
        // 1. Both devices go offline
        device1.connectivity.setOnline(false);
        device2.connectivity.setOnline(false);

        // 2. Device 1 records a payment of Rs 200,000 to the supplier
        final draft1 = MakePaymentDraft(
          accountId: bankAccountId,
          partyId: supplierId,
          amount: const PkrAmount.fromPaisa(20000000), // Rs 200,000
          paymentDate: BusinessDate(2026, 10, 26),
          notes: 'Payment installment from Terminal 1',
        );
        final voucher1 = await device1.paymentService.postMakePaymentVoucher(
          draft: draft1,
        );
        expect(voucher1.amount.paisa, equals(20000000));

        // 3. Device 2 records a payment of Rs 300,000 to the supplier from the same bank account
        final draft2 = MakePaymentDraft(
          accountId: bankAccountId,
          partyId: supplierId,
          amount: const PkrAmount.fromPaisa(30000000), // Rs 300,000
          paymentDate: BusinessDate(2026, 10, 26),
          notes: 'Payment installment from Terminal 2',
        );
        final voucher2 = await device2.paymentService.postMakePaymentVoucher(
          draft: draft2,
        );
        expect(voucher2.amount.paisa, equals(30000000));

        // 4. Go online and synchronize both ways
        device1.connectivity.setOnline(true);
        device2.connectivity.setOnline(true);

        await device1.retryWorker.processPendingQueue();
        await device2.retryWorker.processPendingQueue();

        await device1.pullService.pullAndReplay(dealerId: dealerId);
        await device2.pullService.pullAndReplay(dealerId: dealerId);

        // 5. Assert Mathematical Convergence on Bank Account:
        // Starting balance: Rs 2,000,000
        // Device 1 payment: -Rs 200,000
        // Device 2 payment: -Rs 300,000
        // Final liquid funds: Rs 1,500,000 on BOTH devices!
        final d1BankStatement = await device1.projectionsService
            .getAccountStatement(bankAccountId);
        final d2BankStatement = await device2.projectionsService
            .getAccountStatement(bankAccountId);

        expect(d1BankStatement.closingBalance.paisa, equals(150000000));
        expect(d2BankStatement.closingBalance.paisa, equals(150000000));
        expect(
          d1BankStatement.closingBalance,
          equals(d2BankStatement.closingBalance),
        );

        // 6. Assert Mathematical Convergence on Supplier Balance:
        // Device 1 payment: Debit Liability +Rs 200,000
        // Device 2 payment: Debit Liability +Rs 300,000
        // Net supplier balance = +Rs 500,000 on BOTH devices
        final d1SupplierStmt = await device1.projectionsService
            .getPartyLedgerStatement(supplierId);
        final d2SupplierStmt = await device2.projectionsService
            .getPartyLedgerStatement(supplierId);

        expect(d1SupplierStmt.closingSignedBalance.paisa, equals(50000000));
        expect(d2SupplierStmt.closingSignedBalance.paisa, equals(50000000));
        expect(
          d1SupplierStmt.closingSignedBalance,
          equals(d2SupplierStmt.closingSignedBalance),
        );
      });

      test('Scenario 3: Multi-re-push and multi-re-pull are completely idempotent (CT-079 / CT-080 / CT-083 Acceptance)', () async {
        device1.connectivity.setOnline(true);
        device2.connectivity.setOnline(true);

        // Create a single payment on Device 1
        final draft = MakePaymentDraft(
          accountId: bankAccountId,
          partyId: supplierId,
          amount: const PkrAmount.fromPaisa(10000000), // Rs 100,000
          paymentDate: BusinessDate(2026, 10, 26),
        );
        await device1.paymentService.postMakePaymentVoucher(draft: draft);

        // Re-push 3 times from Device 1
        final p1 = await device1.retryWorker.processPendingQueue(
          forceRetry: true,
        );
        final p2 = await device1.retryWorker.processPendingQueue(
          forceRetry: true,
        );
        final p3 = await device1.retryWorker.processPendingQueue(
          forceRetry: true,
        );

        expect(p1, equals(1));
        expect(p2, equals(0)); // Already synced
        expect(p3, equals(0));

        // Re-pull 3 times into Device 2
        final pull1 = await device2.pullService.pullAndReplay(
          dealerId: dealerId,
        );
        final pull2 = await device2.pullService.pullAndReplay(
          dealerId: dealerId,
        );
        final pull3 = await device2.pullService.pullAndReplay(
          dealerId: dealerId,
        );

        expect(pull1.eventsApplied, equals(1));
        expect(pull2.eventsApplied, equals(0));
        expect(pull3.eventsApplied, equals(0));

        // Assert zero ledger duplication or balance inflation on Device 2
        final d2BankStatement = await device2.projectionsService
            .getAccountStatement(bankAccountId);
        expect(
          d2BankStatement.closingBalance.paisa,
          equals(190000000),
        ); // Exactly 2,000,000 - 100,000
      });

      test('Scenario 4: Divergent posted financial mutations flag conflict and prevent Last-Write-Wins overwrites (SEC-FIN-04 / CT-081 / CT-083 Acceptance)', () async {
        device1.connectivity.setOnline(true);

        // 1. Device 1 records and posts a purchase for 20 MT (Rs 700,000)
        final deal = await device1.dealService.createDraftDeal(
          devicePrefix: 'DSK1',
          localSequence: 1,
          dealNumber: 'D-DSK1-000001',
        );
        await device1.dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 20),
          purchasedWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 3500000,
          isDraft: true,
        );
        final opId = uuidService.generateOperationId();
        await device1.dealService.confirmPurchasePosting(
          dealId: deal.id,
          operationId: opId,
        );

        // Initial GL check: 1 posted purchase journal for Rs 700,000
        final initialSupplierStmt = await device1.projectionsService
            .getPartyLedgerStatement(supplierId);
        expect(
          initialSupplierStmt.closingSignedBalance.paisa,
          equals(-70000000),
        );

        // 2. Simulate a concurrent divergent event from another device attempting to overwrite the purchase with 25 MT (Rs 875,000)
        final divergentJournal = CloudJournalEntryDto(
          id: uuidService.generate(),
          operationId: 'op_divergent_purchase',
          accountingDate: '2026-10-20',
          memo: 'Divergent remote purchase update',
          lines: [
            CloudJournalLineDto(
              id: uuidService.generate(),
              accountType: 'asset',
              debitPaisa: 87500000,
              creditPaisa: 0,
              memo: 'Virtual inventory',
            ),
            CloudJournalLineDto(
              id: uuidService.generate(),
              partyId: supplierId.value,
              accountType: 'liability',
              debitPaisa: 0,
              creditPaisa: 87500000,
              memo: 'Supplier payable',
            ),
          ],
        );

        final divergentEvent = CloudSyncEvent(
          id: uuidService.generate(),
          operationId: 'op_divergent_purchase',
          dealerId: dealerId,
          aggregateType: 'DEAL',
          aggregateId: deal.id.value,
          eventType: 'PURCHASE_CONFIRMED',
          payload: {
            'deal_id': deal.id.value,
            'deal_number': 'D-DSK1-000001',
            'purchased_weight_kg': 25000,
            'total_amount_paisa': 87500000,
          },
          createdAt: DateTime.now().add(
            const Duration(hours: 2),
          ), // Newer timestamp
          cursor: 'cur_divergent',
          journalEntry: divergentJournal,
        );

        cloud.ingestRawEvent(divergentEvent);

        // 3. Device 1 pulls the cloud stream
        final pullResult = await device1.pullService.pullAndReplay(
          dealerId: dealerId,
        );

        // Invariant Check B: No Financial LWW (SEC-FIN-04)
        expect(pullResult.eventsConflictFlagged, equals(1));

        // Assert conflict logged in sync_conflicts
        final conflicts = await device1.db
            .select(device1.db.syncConflicts)
            .get();
        expect(conflicts.length, equals(1));
        expect(
          conflicts.first.conflictType,
          equals(ConflictType.postedFinancialDivergence.dbValue),
        );
        expect(conflicts.first.status, equals('open'));

        // Assert Device 1's local journal balance remains strictly Rs 700,000 (No LWW overwrite!)
        final postPullSupplierStmt = await device1.projectionsService
            .getPartyLedgerStatement(supplierId);
        expect(
          postPullSupplierStmt.closingSignedBalance.paisa,
          equals(-70000000),
        );

        // 4. Dealer acknowledges conflict: status moves to resolved without altering journal entries
        await (device1.db.update(
          device1.db.syncConflicts,
        )..where((tbl) => tbl.id.equals(conflicts.first.id))).write(
          SyncConflictsCompanion(
            status: const Value('resolved'),
            resolvedAt: Value(DateTime.now()),
          ),
        );

        final resolvedConflict = await device1.db
            .select(device1.db.syncConflicts)
            .getSingle();
        expect(resolvedConflict.status, equals('resolved'));
        expect(resolvedConflict.resolvedAt, isNotNull);
      });

      test('Scenario 5: Out-of-order child event is requeued until parent arrives, then automatically unblocked (CT-081 / CT-083 Acceptance)', () async {
        device1.connectivity.setOnline(true);

        const parentDealId = 'deal_parent_999';
        const childVoucherId = 'voucher_child_999';
        const childOpId = 'op_child_voucher';

        // 1. Child payment voucher referencing parent deal
        final childVoucherEvent = CloudSyncEvent(
          id: uuidService.generate(),
          operationId: childOpId,
          dealerId: dealerId,
          aggregateType: 'PAYMENT_VOUCHER',
          aggregateId: childVoucherId,
          eventType: 'PAYMENT_RECEIVED',
          payload: {
            'voucher_id': childVoucherId,
            'account_id': bankAccountId.value,
            'party_id': customerId.value,
            'deal_id': parentDealId, // Missing parent on Device 1
            'amount_paisa': 15000000, // Rs 150,000
          },
          createdAt: DateTime(2026, 10, 26, 10, 0),
          cursor: 'cur_01',
        );

        // Deliver child voucher FIRST before parent deal exists
        cloud.ingestRawEvent(childVoucherEvent);

        final pullResult1 = await device1.pullService.pullAndReplay(
          dealerId: dealerId,
        );
        expect(pullResult1.eventsRequeued, equals(1));
        expect(pullResult1.eventsApplied, equals(0));

        // Verify child voucher is in sync_dependency_queue
        final queuedDeps = await device1.db
            .select(device1.db.syncDependencyQueue)
            .get();
        expect(queuedDeps.length, equals(1));
        expect(queuedDeps.first.missingAggregateType, equals('DEAL'));
        expect(queuedDeps.first.missingAggregateId, equals(parentDealId));

        // Verify child voucher is NOT in payment_vouchers yet
        final vouchersBefore = await device1.db
            .select(device1.db.paymentVouchers)
            .get();
        expect(vouchersBefore.any((v) => v.id == childVoucherId), isFalse);

        // 2. Parent Deal arrives in the stream
        final parentDealEvent = CloudSyncEvent(
          id: uuidService.generate(),
          operationId: 'op_parent_deal',
          dealerId: dealerId,
          aggregateType: 'DEAL',
          aggregateId: parentDealId,
          eventType: 'PURCHASE_CONFIRMED',
          payload: {
            'deal_id': parentDealId,
            'deal_number': 'D-MOB1-000099',
            'purchase_id': uuidService.generate(),
            'inventory_lot_id': uuidService.generate(),
            'supplier_party_id': supplierId.value,
            'purchase_date': '2026-10-25',
            'purchased_weight_kg': 30000,
            'rate_paisa_per_mt': 3500000,
            'total_amount_paisa': 105000000,
          },
          createdAt: DateTime(2026, 10, 26, 9, 0),
          cursor: 'cur_02',
        );

        cloud.ingestRawEvent(parentDealEvent);

        // Pull stream again: parent deal arrives, which automatically triggers resolution of waiting child
        final pullResult2 = await device1.pullService.pullAndReplay(
          dealerId: dealerId,
        );
        expect(pullResult2.eventsApplied, equals(1)); // Parent applied

        // Verify parent deal is created
        final deals = await device1.db.select(device1.db.deals).get();
        expect(deals.any((d) => d.id == parentDealId), isTrue);

        // Verify child voucher is unblocked and now created in payment_vouchers
        final vouchersAfter = await device1.db
            .select(device1.db.paymentVouchers)
            .get();
        expect(vouchersAfter.any((v) => v.id == childVoucherId), isTrue);

        // Verify dependency queue is completely drained
        final queuedDepsAfter = await device1.db
            .select(device1.db.syncDependencyQueue)
            .get();
        expect(queuedDepsAfter, isEmpty);
      });
    },
  );
}
