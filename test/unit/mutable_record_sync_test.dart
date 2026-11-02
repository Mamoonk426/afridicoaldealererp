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
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/bank_cash/services/owned_account_service.dart';
import 'package:afridicoaldealererp/features/parties/services/party_service.dart';
import 'package:afridicoaldealererp/features/settings/services/dealer_profile_service.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/services/truck_driver_service.dart';

const _dealer = '00000000-0000-0000-0000-000000000001';

class _Cloud implements OutboxDispatcher, CloudPullClient {
  final events = <CloudSyncEvent>[];
  final revisions = <String, int>{};
  final operations = <String>{};

  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData record) async {
    if (operations.contains(record.operationId)) {
      return const OutboxDispatchResult.success(isDuplicate: true);
    }
    final payload = jsonDecode(record.payloadJson) as Map<String, dynamic>;
    final key = '${record.aggregateType}:${record.aggregateId}';
    final base = payload['base_revision'] as int;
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
        : events.indexWhere((event) => event.cursor == afterCursor);
    return events.skip(index + 1).take(limit).toList();
  }
}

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
  }

  final _Cloud cloud;
  final AppDatabase db;
  final ControllableNetworkConnectivityService connectivity;
  late final OutboxRetryWorker worker;
  late final CloudPullService pull;
  late final PartyService parties;
  late final DealService deals;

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

void main() {
  drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late _Cloud cloud;
  late _Device first;
  late _Device second;

  setUp(() {
    cloud = _Cloud();
    first = _Device(cloud);
    second = _Device(cloud);
  });
  tearDown(() async {
    await first.dispose();
    await second.dispose();
  });

  test('offline party edits and deletion reach the second device', () async {
    final party = await first.parties.createParty(name: 'Coal Supplier');
    await first.parties.updateParty(id: party.id, name: 'Updated Supplier');
    expect(await first.worker.processPendingQueue(), 0);
    await first.push();
    await second.download();
    expect(
      (await second.parties.getPartyById(party.id))?.name,
      'Updated Supplier',
    );

    await first.parties.deleteParty(party.id);
    await first.push();
    await second.download();
    expect(await second.parties.getPartyById(party.id), isNull);
    expect(await second.db.select(second.db.journalEntries).get(), isEmpty);

    final fresh = _Device(cloud);
    try {
      await fresh.download();
      expect(await fresh.parties.getPartyById(party.id), isNull);
    } finally {
      await fresh.dispose();
    }
  });

  test('concurrent offline edits are flagged instead of overwritten', () async {
    final party = await first.parties.createParty(name: 'Original');
    await first.push();
    await second.download();
    first.connectivity.setOnline(false);
    second.connectivity.setOnline(false);

    await first.parties.updateParty(id: party.id, name: 'First edit');
    await second.parties.updateParty(id: party.id, name: 'Second edit');
    await first.push();
    await second.push();
    final conflicts = await second.db.select(second.db.syncConflicts).get();
    expect(conflicts, isNotEmpty);
    expect((await second.parties.getPartyById(party.id))?.name, 'Second edit');
  });

  test(
    'retrying an acknowledged edit does not create another cloud event',
    () async {
      await first.parties.createParty(name: 'Retry Supplier');
      await first.push();
      final eventCount = cloud.events.length;
      final outbox = (await first.db.select(first.db.syncOutbox).get()).single;
      await (first.db.update(first.db.syncOutbox)
            ..where((row) => row.id.equals(outbox.id)))
          .write(const SyncOutboxCompanion(status: drift.Value('pending')));
      await first.worker.processPendingQueue(forceRetry: true);
      expect(cloud.events.length, eventCount);
      expect(
        (await first.db.select(first.db.syncOutbox).get()).single.status,
        'synced',
      );
    },
  );

  test(
    'unposted draft and purchase edits replay without financial effect',
    () async {
      final supplier = await first.parties.createParty(name: 'Supplier');
      await first.push();
      await second.download();
      first.connectivity.setOnline(false);

      final deal = await first.deals.createDraftDeal(
        devicePrefix: 'DSK1',
        localSequence: 1,
      );
      await first.deals.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplier.id,
        purchaseDate: BusinessDate(2026, 11, 1),
        purchasedWeight: WeightMt.fromMt(25),
        ratePaisaPerMt: 1000000,
      );
      await first.push();
      await second.download();
      expect(
        (await second.deals.getDealAggregate(deal.id))
            ?.purchase
            ?.ratePaisaPerMt,
        1000000,
      );
      expect(await second.db.select(second.db.journalEntries).get(), isEmpty);

      await first.deals.updateDraftPurchase(
        dealId: deal.id,
        supplierPartyId: supplier.id,
        purchaseDate: BusinessDate(2026, 11, 1),
        purchasedWeight: WeightMt.fromMt(25),
        ratePaisaPerMt: 1200000,
      );
      await first.push();
      await second.download();
      expect(
        (await second.deals.getDealAggregate(deal.id))
            ?.purchase
            ?.ratePaisaPerMt,
        1200000,
      );

      await first.deals.deleteDraftDeal(deal.id);
      await first.push();
      await second.download();
      expect(await second.deals.getDealById(deal.id), isNull);
      expect(await second.db.select(second.db.journalEntries).get(), isEmpty);
    },
  );

  test(
    'truck, driver, account and profile edits replay on another device',
    () async {
      final trucksA = TruckDriverService(
        database: first.db,
        uuidService: const UuidService(),
        dealerId: _dealer,
      );
      final trucksB = TruckDriverService(
        database: second.db,
        uuidService: const UuidService(),
        dealerId: _dealer,
      );
      final accountsA = OwnedAccountService(
        database: first.db,
        uuidService: const UuidService(),
        dealerId: _dealer,
      );
      final profilesA = DealerProfileService(
        database: first.db,
        uuidService: const UuidService(),
      );
      final profilesB = DealerProfileService(
        database: second.db,
        uuidService: const UuidService(),
      );
      final truck = await trucksA.createTruck(plateNumber: 'KPK-123');
      final driver = await trucksA.createDriver(name: 'Driver One');
      final bank = await accountsA.createBankAccount(
        label: 'Business Bank',
        bankName: 'Meezan',
        accountNumber: '01010101',
        iban: 'PK81MEZN0000000101010101',
      );
      await profilesA.getProfile();
      await profilesA.updateProfile(businessName: 'Updated Coal Business');
      await first.push();
      await second.download();
      expect((await trucksB.getTruckById(truck.id))?.plateNumber, 'KPK-123');
      expect((await trucksB.getDriverById(driver.id))?.name, 'Driver One');
      expect(
        (await second.db.select(second.db.bankAccounts).getSingle()).id,
        bank.id.value,
      );
      expect(
        (await profilesB.getProfile()).businessName,
        'Updated Coal Business',
      );

      await trucksA.updateTruck(id: truck.id, plateNumber: 'KPK-456');
      await trucksA.updateDriver(id: driver.id, name: 'Driver Two');
      await accountsA.archiveAccount(bank.id);
      await first.push();
      await second.download();
      expect((await trucksB.getTruckById(truck.id))?.plateNumber, 'KPK-456');
      expect((await trucksB.getDriverById(driver.id))?.name, 'Driver Two');
      expect(
        (await second.db.select(second.db.bankAccounts).getSingle()).archivedAt,
        isNotNull,
      );
    },
  );
}
