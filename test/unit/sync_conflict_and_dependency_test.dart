import 'dart:convert';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/dependency_ordering_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/sync_conflict_policy.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class StubCloudPullClient implements CloudPullClient {
  final List<CloudSyncEvent> stream = [];

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    return stream;
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('CT-081 Dependency Ordering and Conflict Policy Tests', () {
    late AppDatabase db;
    late DependencyOrderingService dependencyService;
    late SyncConflictPolicy conflictPolicy;
    late ProjectionsService projectionsService;
    late StubCloudPullClient stubPullClient;
    late CloudPullService pullService;
    const uuidService = UuidService();

    final supplierPartyId = uuidService.generatePartyId();
    final bankAccountId = uuidService.generateAccountId();
    final altBankAccountId = uuidService.generateAccountId();
    const dealerId = 'dealer-quetta-1';

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      dependencyService = DependencyOrderingService(
        db: db,
        uuidService: uuidService,
      );
      conflictPolicy = SyncConflictPolicy(db: db, uuidService: uuidService);
      projectionsService = ProjectionsService(db);
      stubPullClient = StubCloudPullClient();
      pullService = CloudPullService(
        db: db,
        pullClient: stubPullClient,
        projectionsService: projectionsService,
        dependencyService: dependencyService,
        conflictPolicy: conflictPolicy,
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );

      // Seed party and accounts
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: dealerId,
              name: 'Balochistan Minerals',
              normalizedName: 'balochistan minerals',
              isSupplier: const Value(true),
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId.value,
              dealerId: dealerId,
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Quetta',
              createdAt: DateTime.now(),
            ),
          );

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: altBankAccountId.value,
              dealerId: dealerId,
              accountType: 'BANK',
              accountLabel: 'Habib Bank Quetta',
              createdAt: DateTime.now(),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('No financial LWW: divergent posted changes flagged as conflict in sync_conflicts (ACCEPTANCE)', () async {
      final voucherId = uuidService.generate();
      final opId = uuidService.generateOperationId();

      // Step 1: Locally commit posted payment voucher for Rs. 500,000 on Meezan Bank
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: voucherId,
              operationId: opId.value.toLowerCase(),
              dealerId: dealerId,
              voucherType: 'party_payment_made',
              partyId: Value(supplierPartyId.value),
              accountId: bankAccountId.value,
              amountPaisa: 50000000, // Rs. 500,000
              paymentDate: '2026-10-29',
              createdAt: DateTime(2026, 10, 29, 10, 0),
            ),
          );

      // Step 2: Incoming sync event arrives attempting to overwrite the posted voucher with divergent values:
      // Amount: Rs. 850,000, Account: Habib Bank (divergence!)
      final conflictingEvent = CloudSyncEvent(
        id: 'evt-conflicting-1',
        operationId: uuidService.generateOperationId().value.toLowerCase(),
        dealerId: dealerId,
        aggregateType: 'PAYMENT_VOUCHER',
        aggregateId: voucherId,
        eventType: 'PAYMENT_MADE',
        payload: {
          'voucher_id': voucherId,
          'party_id': supplierPartyId.value,
          'account_id': altBankAccountId.value, // Divergent account!
          'amount_paisa': 85000000, // Divergent amount: Rs. 850,000!
          'payment_date': '2026-10-29',
        },
        createdAt: DateTime(2026, 10, 29, 11, 0),
        cursor: 'cursor-conflicting-1',
      );

      stubPullClient.stream.add(conflictingEvent);

      // Step 3: Run pull and replay
      final pullResult = await pullService.pullAndReplay(dealerId: dealerId);

      // Invariant: Event is detected as conflict
      expect(pullResult.eventsConflictFlagged, equals(1));
      expect(pullResult.eventsApplied, equals(0));

      // VERIFY ACCEPTANCE CRITERIA:
      // 1. NO FINANCIAL LWW: Posted voucher values are NOT overwritten
      final existingVoucher = await (db.select(
        db.paymentVouchers,
      )..where((tbl) => tbl.id.equals(voucherId))).getSingle();
      expect(
        existingVoucher.amountPaisa,
        equals(50000000),
      ); // Still Rs. 500,000!
      expect(
        existingVoucher.accountId,
        equals(bankAccountId.value),
      ); // Still Meezan Bank!

      // 2. Conflict flagged in sync_conflicts table
      final conflicts = await db.select(db.syncConflicts).get();
      expect(conflicts.length, equals(1));

      final conflict = conflicts.first;
      expect(conflict.conflictType, equals('POSTED_FINANCIAL_DIVERGENCE'));
      expect(conflict.status, equals('open'));

      final details = jsonDecode(conflict.detailsJson) as Map<String, dynamic>;
      expect(details['aggregate_id'], equals(voucherId));
      expect(details['existing']['amount_paisa'], equals(50000000));
      expect(details['incoming']['amount_paisa'], equals(85000000));
      expect(details['reason'], contains('No Last-Write-Wins permitted'));
    });

    test('requeues child event when parent dependency is missing and unblocks when parent arrives', () async {
      final missingDealId = uuidService.generateDealId().value;
      final childVoucherId = uuidService.generate();
      final childOpId = uuidService.generateOperationId();

      // Child event referencing non-existent deal
      final childEvent = CloudSyncEvent(
        id: 'child-evt-1',
        operationId: childOpId.value.toLowerCase(),
        dealerId: dealerId,
        aggregateType: 'PAYMENT_VOUCHER',
        aggregateId: childVoucherId,
        eventType: 'PAYMENT_MADE',
        payload: {
          'voucher_id': childVoucherId,
          'deal_id': missingDealId, // Missing parent deal!
          'party_id': supplierPartyId.value,
          'account_id': bankAccountId.value,
          'amount_paisa': 20000000,
        },
        createdAt: DateTime(2026, 10, 29, 12, 0),
        cursor: 'cursor-child-1',
        journalEntry: CloudJournalEntryDto(
          id: uuidService.generate(),
          operationId: childOpId.value.toLowerCase(),
          accountingDate: '2026-10-29',
          lines: [
            CloudJournalLineDto(
              id: 'c-jl-1',
              partyId: supplierPartyId.value,
              accountType: 'liability',
              debitPaisa: 20000000,
              creditPaisa: 0,
            ),
            CloudJournalLineDto(
              id: 'c-jl-2',
              accountId: bankAccountId.value,
              accountType: 'asset',
              debitPaisa: 0,
              creditPaisa: 20000000,
            ),
          ],
        ),
      );

      stubPullClient.stream.add(childEvent);

      // Step 1: Pull runs, encounters missing parent deal
      final pullResult = await pullService.pullAndReplay(dealerId: dealerId);

      expect(pullResult.eventsRequeued, equals(1));
      expect(pullResult.eventsApplied, equals(0));

      // Assert event is safely placed in sync_dependency_queue
      final queuedRows = await db.select(db.syncDependencyQueue).get();
      expect(queuedRows.length, equals(1));
      expect(queuedRows.first.missingAggregateType, equals('DEAL'));
      expect(queuedRows.first.missingAggregateId, equals(missingDealId));

      // Child voucher was NOT inserted into payment_vouchers yet
      final vouchers = await db.select(db.paymentVouchers).get();
      expect(vouchers, isEmpty);

      // Step 2: Parent deal arrives and is committed locally
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: missingDealId,
              dealerId: dealerId,
              dealNumber: 'D-DSK-000042',
              devicePrefix: 'DSK',
              localSequence: 42,
              status: 'pending_sale',
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      // Parent deal sync event arrives in stream
      stubPullClient.stream.clear();
      final parentEvent = CloudSyncEvent(
        id: 'parent-evt-1',
        operationId: uuidService.generateOperationId().value.toLowerCase(),
        dealerId: dealerId,
        aggregateType: 'DEAL',
        aggregateId: missingDealId,
        eventType: 'DEAL_CREATED',
        payload: {'deal_id': missingDealId},
        createdAt: DateTime(2026, 10, 29, 12, 5),
        cursor: 'cursor-parent-1',
      );
      stubPullClient.stream.add(parentEvent);

      // Step 3: Run pull on parent event
      final parentPullResult = await pullService.pullAndReplay(
        dealerId: dealerId,
      );
      expect(parentPullResult.isSuccess, isTrue);

      // Invariant: The queued child event was automatically unblocked and processed!
      final remainingQueue = await db.select(db.syncDependencyQueue).get();
      expect(remainingQueue, isEmpty);

      final unblockedVouchers = await db.select(db.paymentVouchers).get();
      expect(unblockedVouchers.length, equals(1));
      expect(unblockedVouchers.first.id, equals(childVoucherId));
      expect(unblockedVouchers.first.amountPaisa, equals(20000000));
    });

    test('field-level revision rule enforces monotonic updates for mutable metadata', () {
      // Local revision = 5
      expect(
        conflictPolicy.evaluateMetadataRevision(
          localRevision: 5,
          incomingRevision: 6,
        ),
        equals(MetadataRevisionResult.apply),
      );

      // Stale incoming revision <= local revision is ignored
      expect(
        conflictPolicy.evaluateMetadataRevision(
          localRevision: 5,
          incomingRevision: 5,
        ),
        equals(MetadataRevisionResult.ignoreStale),
      );
      expect(
        conflictPolicy.evaluateMetadataRevision(
          localRevision: 5,
          incomingRevision: 4,
        ),
        equals(MetadataRevisionResult.ignoreStale),
      );
    });
  });
}
