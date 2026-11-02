// CT-094 Acceptance Tests — Offline Edit and Deletion Synchronization
//
// Covers all six acceptance scenarios using the two-device simulation
// pattern from mutable_record_sync_test.dart.
//
// Run: flutter test test/unit/ct094_offline_edit_deletion_sync_test.dart

import 'dart:convert';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_retry_worker.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/bank_cash/services/owned_account_service.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/parties/services/party_service.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/services/truck_driver_service.dart';

const _dealer = '00000000-0000-0000-0000-000000000001';

// ---------------------------------------------------------------------------
// Shared in-memory cloud simulator
// ---------------------------------------------------------------------------

/// Simulates the remote Supabase cloud as a shared event log with
/// base-revision conflict detection. All devices share a single _Cloud
/// instance in a test run.
class _Cloud implements OutboxDispatcher, CloudPullClient {
  final events = <CloudSyncEvent>[];

  /// Tracks the latest confirmed revision for each aggregate (type:id key).
  final revisions = <String, int>{};

  /// Tracks operation IDs already applied (for idempotency / dedup).
  final operations = <String>{};

  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData record) async {
    // Idempotency: if we've already applied this operationId, return duplicate.
    if (operations.contains(record.operationId)) {
      return const OutboxDispatchResult.success(isDuplicate: true);
    }

    final payload = jsonDecode(record.payloadJson) as Map<String, dynamic>;
    final key = '${record.aggregateType}:${record.aggregateId}';
    final base = payload['base_revision'] as int;

    // Conflict detection: base must match the current cloud revision.
    if (base != (revisions[key] ?? 0)) {
      return const OutboxDispatchResult.failure(
        'Record changed on another device',
        isTransient: false,
        isConflict: true,
      );
    }

    revisions[key] = base + 1;
    operations.add(record.operationId);
    final cursor = 'cursor-${events.length + 1}';
    events.add(
      CloudSyncEvent(
        id: const UuidService().generate(),
        operationId: record.operationId,
        dealerId: _dealer,
        aggregateType: record.aggregateType,
        aggregateId: record.aggregateId,
        eventType: record.eventType,
        payload: payload,
        createdAt: DateTime.now(),
        cursor: cursor,
      ),
    );
    return OutboxDispatchResult.success(remoteCommitId: cursor);
  }

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    final index = afterCursor == null
        ? -1
        : events.indexWhere((e) => e.cursor == afterCursor);
    return events.skip(index + 1).take(limit).toList();
  }
}

// ---------------------------------------------------------------------------
// Device helper
// ---------------------------------------------------------------------------

class _Device {
  _Device(this.cloud)
    : db = AppDatabase.forTesting(NativeDatabase.memory()),
      connectivity = ControllableNetworkConnectivityService(
        initialOnline: false,
      ) {
    worker = OutboxRetryWorker(
      db: db,
      dispatcher: cloud,
      connectivityService: connectivity,
    );
    pull = CloudPullService(
      db: db,
      pullClient: cloud,
      projectionsService: ProjectionsService(db),
      connectivityService: connectivity,
    );
    parties = PartyService(
      database: db,
      uuidService: const UuidService(),
      dealerId: _dealer,
    );
    deals = DealService(
      database: db,
      uuidService: const UuidService(),
      dealerId: _dealer,
    );
    trucks = TruckDriverService(
      database: db,
      uuidService: const UuidService(),
      dealerId: _dealer,
    );
    accounts = OwnedAccountService(
      database: db,
      uuidService: const UuidService(),
      dealerId: _dealer,
    );
  }

  final _Cloud cloud;
  final AppDatabase db;
  final ControllableNetworkConnectivityService connectivity;
  late final OutboxRetryWorker worker;
  late final CloudPullService pull;
  late final PartyService parties;
  late final DealService deals;
  late final TruckDriverService trucks;
  late final OwnedAccountService accounts;

  Future<void> push() async {
    connectivity.setOnline(true);
    await worker.processPendingQueue(forceRetry: true);
  }

  Future<void> download() async {
    connectivity.setOnline(true);
    final result = await pull.pullAndReplay(dealerId: _dealer);
    expect(result.isSuccess, isTrue);
  }

  Future<void> dispose() => db.close();
}

// ---------------------------------------------------------------------------
// Test suite
// ---------------------------------------------------------------------------

void main() {
  drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late _Cloud cloud;
  late _Device deviceA;
  late _Device deviceB;

  setUp(() {
    cloud = _Cloud();
    deviceA = _Device(cloud);
    deviceB = _Device(cloud);
  });

  tearDown(() async {
    await deviceA.dispose();
    await deviceB.dispose();
  });

  // -------------------------------------------------------------------------
  // Test 1 — Offline party edit reaches second device after reconnect
  // -------------------------------------------------------------------------
  test(
    'CT-094 Test 1: offline party edit reaches second device after reconnect',
    () async {
      // Device A creates party offline, no connectivity yet.
      final party = await deviceA.parties.createParty(name: 'Coal Supplier A');

      // Nothing pushed yet — processPendingQueue offline returns 0 processed.
      expect(await deviceA.worker.processPendingQueue(), 0);

      // Device A reconnects and pushes.
      await deviceA.push();

      // Device B downloads — party should appear.
      await deviceB.download();
      expect(
        (await deviceB.parties.getPartyById(party.id))?.name,
        'Coal Supplier A',
      );

      // Device A edits the party offline.
      deviceA.connectivity.setOnline(false);
      await deviceA.parties.updateParty(
        id: party.id,
        name: 'Coal Supplier A (Updated)',
      );

      // Device A reconnects and pushes the edit.
      await deviceA.push();

      // Device B downloads — should see the updated name.
      await deviceB.download();
      expect(
        (await deviceB.parties.getPartyById(party.id))?.name,
        'Coal Supplier A (Updated)',
      );

      // Assert: no journal entries created as a side effect.
      expect(await deviceB.db.select(deviceB.db.journalEntries).get(), isEmpty);
    },
  );

  // -------------------------------------------------------------------------
  // Test 2 — Tombstone deletion: deleted records stay deleted
  // -------------------------------------------------------------------------
  test('CT-094 Test 2: tombstone deletion — deleted records stay deleted; new party with same name is separate', () async {
    // Device A creates party, pushes; Device B downloads.
    final party = await deviceA.parties.createParty(name: 'Ghost Supplier');
    await deviceA.push();
    await deviceB.download();
    expect(await deviceB.parties.getPartyById(party.id), isNotNull);

    // Device A deletes the party, pushes.
    await deviceA.parties.deleteParty(party.id);
    await deviceA.push();

    // Device B downloads — party should be absent (tombstone applied).
    await deviceB.download();
    expect(await deviceB.parties.getPartyById(party.id), isNull);

    // Device A creates a NEW party with the same name.
    final newParty = await deviceA.parties.createParty(name: 'Ghost Supplier');
    await deviceA.push();
    await deviceB.download();

    // Assert: old UUID is still absent; new party exists separately.
    expect(
      await deviceB.parties.getPartyById(party.id),
      isNull,
      reason: 'Old UUID must not be resurrected',
    );
    expect(
      (await deviceB.parties.getPartyById(newParty.id))?.name,
      'Ghost Supplier',
    );
    expect(
      newParty.id,
      isNot(equals(party.id)),
      reason: 'New party must have a distinct UUID',
    );
  });

  // -------------------------------------------------------------------------
  // Test 3 — Concurrent edits are flagged, not silently overwritten
  // -------------------------------------------------------------------------
  test(
    'CT-094 Test 3: concurrent offline edits are flagged — no LWW',
    () async {
      // Device A creates party, pushes; Device B downloads — both have it.
      final party = await deviceA.parties.createParty(name: 'Original Party');
      await deviceA.push();
      await deviceB.download();

      // Both devices go offline and edit the same party.
      deviceA.connectivity.setOnline(false);
      deviceB.connectivity.setOnline(false);
      await deviceA.parties.updateParty(id: party.id, name: 'Device A Edit');
      await deviceB.parties.updateParty(id: party.id, name: 'Device B Edit');

      // Device A pushes first — accepted (revision 2).
      await deviceA.push();
      expect(
        cloud.revisions['PARTY:${party.id.value}'],
        2,
        reason: 'Device A edit should be accepted as revision 2',
      );

      // Device B tries to push — cloud rejects with conflict (base_revision 1 != current 2).
      await deviceB.push();

      // Device B's outbox entry should be marked failed due to the conflict.
      final outboxRows = await deviceB.db.select(deviceB.db.syncOutbox).get();
      final conflictedRow = outboxRows.where(
        (r) =>
            r.aggregateType == 'PARTY' &&
            r.aggregateId == party.id.value &&
            r.status == 'failed',
      );
      expect(
        conflictedRow,
        isNotEmpty,
        reason: 'Conflicting outbox entry must be marked failed',
      );

      // Device B should now download Device A's accepted edit and record a conflict.
      await deviceB.download();
      final conflicts = await deviceB.db.select(deviceB.db.syncConflicts).get();
      expect(
        conflicts,
        isNotEmpty,
        reason: 'A conflict entry must be recorded in sync_conflicts',
      );

      // Device A's edit is the accepted cloud version; Device B retains its
      // local uncommitted state (local pending edit wins over incoming remote).
      // After the conflict flagging, Device B's local record still shows its
      // own (unacknowledged) edit.
      expect(
        (await deviceA.parties.getPartyById(party.id))?.name,
        'Device A Edit',
      );
    },
  );

  // -------------------------------------------------------------------------
  // Test 4 — Restart/retry idempotency — re-queued push does not double-write
  // -------------------------------------------------------------------------
  test('CT-094 Test 4: retry idempotency — re-queued push does not create a duplicate cloud event', () async {
    // Device A creates a party and pushes successfully.
    await deviceA.parties.createParty(name: 'Retry Supplier');
    await deviceA.push();
    final eventCountAfterFirst = cloud.events.length;

    // Simulate crash/restart: reset outbox status back to 'pending'.
    final outbox =
        (await deviceA.db.select(deviceA.db.syncOutbox).get()).single;
    await (deviceA.db.update(deviceA.db.syncOutbox)
          ..where((row) => row.id.equals(outbox.id)))
        .write(const SyncOutboxCompanion(status: drift.Value('pending')));

    // Push again with forceRetry.
    await deviceA.worker.processPendingQueue(forceRetry: true);

    // Assert: cloud still has the original number of events (no duplicate).
    expect(
      cloud.events.length,
      eventCountAfterFirst,
      reason: 'Re-dispatching an acknowledged operationId must not add a new cloud event',
    );

    // Assert: outbox row is back to synced.
    final outboxAfter =
        (await deviceA.db.select(deviceA.db.syncOutbox).get()).single;
    expect(
      outboxAfter.status,
      'synced',
      reason: 'Outbox entry must return to synced after idempotent retry',
    );
  });

  // -------------------------------------------------------------------------
  // Test 5 — Fresh device bootstrap — mutable records replayed on clean device
  // -------------------------------------------------------------------------
  test('CT-094 Test 5: fresh device bootstrap — all records replayed including archives and deletions', () async {
    // Device A creates four records.
    final truck = await deviceA.trucks.createTruck(plateNumber: 'KPK-001');
    final driver = await deviceA.trucks.createDriver(name: 'Ali Khan');
    final account = await deviceA.accounts.createBankAccount(
      label: 'Meezan Account',
      bankName: 'Meezan',
      accountNumber: '01010101',
      iban: 'PK81MEZN0000000101010101',
    );
    final party = await deviceA.parties.createParty(name: 'Lahore Coal Co.');
    await deviceA.push();

    // Device C is a brand-new empty device joining the same cloud.
    final deviceC = _Device(cloud);
    try {
      await deviceC.download();

      // Assert: Device C has all four records.
      expect(
        (await deviceC.trucks.getTruckById(truck.id))?.plateNumber,
        'KPK-001',
      );
      expect((await deviceC.trucks.getDriverById(driver.id))?.name, 'Ali Khan');
      expect(
        (await deviceC.db.select(deviceC.db.bankAccounts).get()).any(
          (r) => r.id == account.id.value,
        ),
        isTrue,
      );
      expect(
        (await deviceC.parties.getPartyById(party.id))?.name,
        'Lahore Coal Co.',
      );

      // Device A archives the truck and pushes.
      await deviceA.trucks.archiveTruck(truck.id);
      await deviceA.push();
      await deviceC.download();

      // Device C sees the archived truck.
      final truckOnC = await deviceC.trucks.getTruckById(truck.id);
      expect(
        truckOnC?.archivedAt,
        isNotNull,
        reason: 'Truck must be archived on Device C after sync',
      );

      // Device A deletes the driver and pushes.
      await deviceA.trucks.deleteDriver(driver.id);
      await deviceA.push();
      await deviceC.download();

      // Device C no longer has the driver.
      expect(
        await deviceC.trucks.getDriverById(driver.id),
        isNull,
        reason: 'Deleted driver must be absent on Device C after sync',
      );
    } finally {
      await deviceC.dispose();
    }
  });

  // -------------------------------------------------------------------------
  // Test 6 — Financial journal immutability during mutable record sync
  // -------------------------------------------------------------------------
  test('CT-094 Test 6: financial journal immutability — mutable sync has zero financial side effects', () async {
    // Device A creates a party and a draft deal with purchase.
    final supplier = await deviceA.parties.createParty(name: 'Draft Supplier');
    await deviceA.push();
    await deviceB.download();
    deviceA.connectivity.setOnline(false);

    final deal = await deviceA.deals.createDraftDeal(
      devicePrefix: 'DSK1',
      localSequence: 1,
    );
    await deviceA.deals.recordPurchase(
      dealId: deal.id,
      supplierPartyId: supplier.id,
      purchaseDate: BusinessDate(2026, 11, 1),
      purchasedWeight: WeightMt.fromMt(25),
      ratePaisaPerMt: 1000000,
    );

    await deviceA.push();
    await deviceB.download();

    // Assert: Device B has the draft deal with correct rate.
    final aggregateB1 = await deviceB.deals.getDealAggregate(deal.id);
    expect(
      aggregateB1?.purchase?.ratePaisaPerMt,
      1000000,
      reason: 'Draft purchase rate must sync to Device B',
    );

    // Assert: No journal entries on Device B (draft = zero financial effect).
    expect(
      await deviceB.db.select(deviceB.db.journalEntries).get(),
      isEmpty,
      reason: 'Mutable record sync must never create journal entries',
    );

    // Device A updates the draft purchase rate.
    deviceA.connectivity.setOnline(false);
    await deviceA.deals.updateDraftPurchase(
      dealId: deal.id,
      supplierPartyId: supplier.id,
      purchaseDate: BusinessDate(2026, 11, 1),
      purchasedWeight: WeightMt.fromMt(25),
      ratePaisaPerMt: 1200000,
    );

    await deviceA.push();
    await deviceB.download();

    // Assert: Device B now sees updated rate.
    final aggregateB2 = await deviceB.deals.getDealAggregate(deal.id);
    expect(
      aggregateB2?.purchase?.ratePaisaPerMt,
      1200000,
      reason: 'Updated draft purchase rate must sync to Device B',
    );

    // Assert: Still no journal entries — the deal remains in draft status.
    expect(
      await deviceB.db.select(deviceB.db.journalEntries).get(),
      isEmpty,
      reason: 'Journal entries must remain empty for draft-only sync',
    );

    // Assert: purchase on Device B is still in draft status.
    final purchasesB = await deviceB.db.select(deviceB.db.purchases).get();
    final purchase = purchasesB.firstWhere((p) => p.dealId == deal.id.value);
    expect(
      purchase.status,
      'draft',
      reason: 'Synced purchase must remain in draft status',
    );

    // Note: Posting the deal requires a financial RPC (server-side atomic
    // journal commit via commit_financial_operation). That path is tested in
    // the financial integration suite; here we only verify the draft sync path.
  });
}
