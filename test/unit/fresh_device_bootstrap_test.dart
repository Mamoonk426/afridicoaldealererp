import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_master_data_pull.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const dealer = '11111111-1111-4111-8111-111111111111';
const supplier = '22222222-2222-4222-8222-222222222222';
const customer = '33333333-3333-4333-8333-333333333333';
const account = '44444444-4444-4444-8444-444444444444';
const deal = '55555555-5555-4555-8555-555555555555';
const purchase = '66666666-6666-4666-8666-666666666666';
const sale = '77777777-7777-4777-8777-777777777777';
const delivery = '88888888-8888-4888-8888-888888888888';
const expense = '99999999-9999-4999-8999-999999999999';
const expenseLine = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

class _Masters implements CloudMasterDataPull {
  _Masters(this.db);
  final AppDatabase db;
  bool called = false;

  @override
  Future<void> pull({required String dealerId}) async {
    expect(dealerId, dealer);
    called = true;
    final now = DateTime.utc(2026, 10, 30);
    for (final id in [supplier, customer]) {
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: id,
              dealerId: dealer,
              name: id == supplier ? 'Supplier' : 'Customer',
              normalizedName: id == supplier ? 'supplier' : 'customer',
              createdAt: now,
              updatedAt: now,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: account,
            dealerId: dealer,
            accountType: 'CASH',
            accountLabel: 'Cash in Hand',
            isSystemCash: const Value(true),
            createdAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }
}

class _Events implements CloudPullClient {
  _Events(this.events);
  final List<CloudSyncEvent> events;

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async => afterCursor == null ? events : [];
}

CloudSyncEvent _event(
  int n,
  String type,
  Map<String, dynamic> payload, {
  String aggregateType = 'deal',
  String aggregateId = deal,
}) {
  return CloudSyncEvent(
    id: 'event-$n',
    operationId: '00000000-0000-4000-8000-${n.toString().padLeft(12, '0')}',
    dealerId: dealer,
    aggregateType: aggregateType,
    aggregateId: aggregateId,
    eventType: type,
    payload: payload,
    createdAt: DateTime.utc(2026, 10, 30, 10, n),
    cursor: 'cursor-$n',
  );
}

void main() {
  test(
    'fresh device promotes synced draft rows from posted deal events',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.utc(2026, 10, 30);
      final masters = _Masters(db);
      await masters.pull(dealerId: dealer);
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal,
              dealerId: dealer,
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'draft',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: purchase,
              dealId: deal,
              supplierPartyId: supplier,
              purchaseDate: '2026-10-30',
              purchasedWeightKg: 30000,
              ratePaisaPerMt: 900000,
              totalAmountPaisa: 27000000,
              status: 'draft',
              createdAt: now,
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: sale,
              dealId: deal,
              customerPartyId: customer,
              saleDate: '2026-10-30',
              soldWeightKg: 29000,
              ratePaisaPerMt: 1400000,
              totalAmountPaisa: 40600000,
              status: 'draft',
              paymentStatus: 'unpaid',
              createdAt: now,
            ),
          );

      final pull = CloudPullService(
        db: db,
        pullClient: _Events([
          _event(1, 'PURCHASE_CONFIRMED', {
            'deal_id': deal,
            'deal_number': 'D-DSK-000001',
            'purchase_id': purchase,
            'supplier_party_id': supplier,
            'purchase_date': '2026-10-30',
            'purchased_weight_kg': 30000,
            'rate_paisa_per_mt': 1000000,
            'total_amount_paisa': 30000000,
          }),
          _event(2, 'SALE_FINALIZED', {
            'deal_id': deal,
            'deal_number': 'D-DSK-000001',
            'sale_id': sale,
            'customer_party_id': customer,
            'sale_date': '2026-10-30',
            'sold_weight_kg': 29000,
            'rate_paisa_per_mt': 1500000,
            'total_amount_paisa': 43500000,
            'cogs_amount_paisa': 30000000,
            'payment_status': 'unpaid',
          }),
        ]),
        projectionsService: ProjectionsService(db),
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );
      final result = await pull.pullAndReplay(dealerId: dealer);
      expect(result.isSuccess, isTrue, reason: result.errorMessage);
      final aggregate = await DealService(
        database: db,
        dealerId: dealer,
        uuidService: const UuidService(),
      ).getDealAggregate(DealId(deal));
      expect(aggregate!.deal.status.dbValue, 'completed');
      expect(aggregate.purchase!.status, 'posted');
      expect(aggregate.purchase!.totalAmount.paisa, 30000000);
      expect(aggregate.sale!.status, 'finalized');
      expect(aggregate.sale!.totalAmount.paisa, 43500000);
      expect(await db.select(db.sales).get(), hasLength(1));
      expect(await db.select(db.purchases).get(), hasLength(1));
    },
  );

  test('old expense details are queued once without a new journal', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final masters = _Masters(db);
    await masters.pull(dealerId: dealer);
    const sourceOp = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
    await db
        .into(db.expenseVouchers)
        .insert(
          ExpenseVouchersCompanion.insert(
            id: expense,
            operationId: sourceOp,
            dealerId: dealer,
            accountId: const Value(account),
            totalAmountPaisa: 1000,
            expenseDate: '2026-10-30',
            createdAt: DateTime.utc(2026, 10, 30),
          ),
        );
    await db
        .into(db.expenseLines)
        .insert(
          ExpenseLinesCompanion.insert(
            id: expenseLine,
            expenseVoucherId: expense,
            category: 'freight',
            amountPaisa: 1000,
          ),
        );
    await db
        .into(db.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
            operationId: sourceOp,
            aggregateType: 'expense_voucher',
            aggregateId: expense,
            eventType: 'DIRECT_EXPENSE_POSTED',
            payloadJson: '{"voucher_id":"$expense","total_amount_paisa":1000}',
            createdAt: DateTime.utc(2026, 10, 30),
          ),
        );
    final service = CloudPullService(
      db: db,
      pullClient: _Events([]),
      projectionsService: ProjectionsService(db),
      connectivityService: ControllableNetworkConnectivityService(
        initialOnline: true,
      ),
    );
    expect((await service.pullAndReplay(dealerId: dealer)).isSuccess, isTrue);
    expect((await service.pullAndReplay(dealerId: dealer)).isSuccess, isTrue);
    final queued = await (db.select(
      db.syncOutbox,
    )..where((o) => o.eventType.equals('EXPENSE_LINES_SNAPSHOT'))).get();
    expect(queued, hasLength(1));
    expect(queued.single.payloadJson, contains(expenseLine));
    expect(await db.select(db.journalEntries).get(), isEmpty);
  });

  test(
    'fresh device replays actual purchase, sale and early delivery once',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final masters = _Masters(db);
      final events = _Events([
        _event(1, 'deal.delivery_confirmed', {
          'dealId': deal,
          'deliveryId': delivery,
          'deliveredWeightKg': 29000,
          'shortageKg': 1000,
          'deliveryDate': '2026-10-30',
          'status': 'delivered_with_shortage',
          'confirmedAt': '2026-10-30T10:01:00Z',
        }),
        _event(2, 'PURCHASE_CONFIRMED', {
          'deal_id': deal,
          'deal_number': 'D-DSK-000001',
          'purchase_id': purchase,
          'supplier_party_id': supplier,
          'purchase_date': '2026-10-30',
          'purchased_weight_kg': 30000,
          'rate_paisa_per_mt': 1000000,
          'total_amount_paisa': 30000000,
        }),
        _event(3, 'SALE_FINALIZED', {
          'deal_id': deal,
          'deal_number': 'D-DSK-000001',
          'sale_id': sale,
          'customer_party_id': customer,
          'sale_date': '2026-10-30',
          'sold_weight_kg': 29000,
          'rate_paisa_per_mt': 1500000,
          'total_amount_paisa': 43500000,
          'cogs_amount_paisa': 30000000,
          'payment_status': 'unpaid',
        }),
        _event(
          4,
          'DIRECT_EXPENSE_POSTED',
          {
            'voucher_id': expense,
            'deal_id': deal,
            'account_id': account,
            'total_amount_paisa': 1000,
            'expense_date': '2026-10-30',
            'lines_count': 1,
          },
          aggregateType: 'expense_voucher',
          aggregateId: expense,
        ),
        _event(
          5,
          'EXPENSE_LINES_SNAPSHOT',
          {
            'voucher_id': expense,
            'total_amount_paisa': 1000,
            'lines': [
              {
                'id': expenseLine,
                'category': 'freight',
                'deal_id': deal,
                'amount_paisa': 1000,
                'notes': null,
              },
            ],
          },
          aggregateType: 'expense_lines',
          aggregateId: expense,
        ),
        _event(6, 'deal.shortage_approved', {
          'dealId': deal,
          'deliveryId': delivery,
          'reviewDate': '2026-10-30',
          'notes': 'Dealer bears confirmed shortage',
        }),
      ]);
      final service = CloudPullService(
        db: db,
        pullClient: events,
        projectionsService: ProjectionsService(db),
        masterDataPull: masters,
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );

      final first = await service.pullAndReplay(dealerId: dealer);
      expect(first.isSuccess, isTrue, reason: first.errorMessage);
      expect(first.eventsApplied, 5);
      expect(first.eventsRequeued, 1);
      expect(masters.called, isTrue);
      expect((await db.select(db.deals).get()).single.status, 'completed');
      expect((await db.select(db.purchases).get()).single.id, purchase);
      expect((await db.select(db.sales).get()).single.id, sale);
      expect((await db.select(db.deliveries).get()).single.id, delivery);
      expect(
        (await db.select(db.deliveries).get()).single.status,
        'shortage_approved',
      );
      expect(
        (await db.select(db.virtualInventoryLots).get()).single.isReleased,
        isTrue,
      );
      expect((await db.select(db.expenseLines).get()).single.id, expenseLine);
      expect(await db.select(db.syncDependencyQueue).get(), isEmpty);

      final second = await service.pullAndReplay(dealerId: dealer);
      expect(second.isSuccess, isTrue);
      expect(await db.select(db.purchases).get(), hasLength(1));
      expect(await db.select(db.sales).get(), hasLength(1));
    },
  );

  test('opening inventory restores its purchase and go-live cutoff', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final service = CloudPullService(
      db: db,
      pullClient: _Events([
        _event(1, 'OPENING_BALANCE_INVENTORY', {
          'deal_id': deal,
          'deal_number': 'D-MIG-000001',
          'purchase_id': purchase,
          'inventory_lot_id': expenseLine,
          'supplier_party_id': supplier,
          'weight_kg': 30000,
          'rate_paisa_per_mt': 1000000,
          'cost_basis_paisa': 30000000,
          'go_live_date': '2026-10-01',
        }),
      ]),
      projectionsService: ProjectionsService(db),
      masterDataPull: _Masters(db),
      connectivityService: ControllableNetworkConnectivityService(
        initialOnline: true,
      ),
    );

    final result = await service.pullAndReplay(dealerId: dealer);
    expect(result.isSuccess, isTrue, reason: result.errorMessage);
    expect((await db.select(db.purchases).get()).single.id, purchase);
    expect(
      (await db.select(db.virtualInventoryLots).get()).single.id,
      expenseLine,
    );
    expect(
      (await db.select(db.systemSettings).get()).single.value,
      '2026-10-01',
    );
  });

  test(
    'matching posted purchase with a new operation does not post twice',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final payload = <String, dynamic>{
        'deal_id': deal,
        'deal_number': 'D-DSK-000001',
        'purchase_id': purchase,
        'supplier_party_id': supplier,
        'purchase_date': '2026-10-30',
        'purchased_weight_kg': 30000,
        'rate_paisa_per_mt': 1000000,
        'total_amount_paisa': 30000000,
      };
      final duplicate = CloudSyncEvent(
        id: 'duplicate-event',
        operationId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        dealerId: dealer,
        aggregateType: 'deal',
        aggregateId: deal,
        eventType: 'PURCHASE_CONFIRMED',
        payload: payload,
        createdAt: DateTime.utc(2026, 10, 30, 11),
        cursor: 'cursor-2',
        journalEntry: const CloudJournalEntryDto(
          id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
          operationId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          accountingDate: '2026-10-30',
          lines: [
            CloudJournalLineDto(
              id: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
              accountType: 'asset',
              debitPaisa: 30000000,
              creditPaisa: 0,
            ),
          ],
        ),
      );
      final service = CloudPullService(
        db: db,
        pullClient: _Events([
          _event(1, 'PURCHASE_CONFIRMED', payload),
          duplicate,
        ]),
        projectionsService: ProjectionsService(db),
        masterDataPull: _Masters(db),
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );
      final result = await service.pullAndReplay(dealerId: dealer);
      expect(result.isSuccess, isTrue, reason: result.errorMessage);
      expect(result.eventsSkippedDuplicate, 1);
      expect(await db.select(db.purchases).get(), hasLength(1));
      expect(await db.select(db.journalEntries).get(), isEmpty);
    },
  );
}
