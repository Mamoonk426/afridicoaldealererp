import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:afridicoaldealererp/core/identity/device_installation.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_master_data_pull.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/fresh_install_recovery_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_export_service.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

const owner = '11111111-1111-4111-8111-111111111111';
const supplier = '22222222-2222-4222-8222-222222222222';
const bankAccount = 'abababab-abab-4bab-8bab-abababababab';
const firstDeal = '33333333-3333-4333-8333-333333333333';
const secondDeal = '44444444-4444-4444-8444-444444444444';

class _Cloud implements RecoveryCloudSource, CloudPullClient {
  _Cloud(this.events, {this.hasProfile = true});
  final List<CloudSyncEvent> events;
  final bool hasProfile;
  bool failNextPull = false;

  @override
  Future<bool> hasDealerProfile(String dealerId) async {
    expect(dealerId, owner);
    return hasProfile;
  }

  @override
  Future<int> eventCount(String dealerId) async {
    expect(dealerId, owner);
    return events.length;
  }

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    if (failNextPull) {
      failNextPull = false;
      throw StateError('Temporary network failure');
    }
    final start = afterCursor == null
        ? 0
        : events.indexWhere((event) => event.cursor == afterCursor) + 1;
    return events.skip(start).take(limit).toList();
  }
}

class _Masters implements CloudMasterDataPull {
  const _Masters(this.db);
  final AppDatabase db;

  @override
  Future<void> pull({required String dealerId}) async {
    final now = DateTime.utc(2026, 9, 1);
    await db
        .into(db.dealerProfiles)
        .insert(
          DealerProfilesCompanion.insert(
            id: owner,
            businessName: 'Dealer',
            createdAt: now,
            updatedAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: supplier,
            dealerId: owner,
            name: 'Supplier',
            normalizedName: 'supplier',
            createdAt: now,
            updatedAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: bankAccount,
            dealerId: owner,
            accountType: 'BANK',
            accountLabel: 'Bank',
            createdAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }
}

CloudSyncEvent _purchase(int month, String dealId, String dealNumber) {
  final op = '55555555-5555-4555-8555-55555555555$month';
  final monthText = month.toString().padLeft(2, '0');
  return CloudSyncEvent(
    id: 'event-$month',
    operationId: op,
    dealerId: owner,
    aggregateType: 'deal',
    aggregateId: dealId,
    eventType: 'PURCHASE_CONFIRMED',
    payload: {
      'deal_id': dealId,
      'deal_number': dealNumber,
      'purchase_id': '66666666-6666-4666-8666-66666666666$month',
      'supplier_party_id': supplier,
      'purchase_date': '2026-$monthText-01',
      'purchased_weight_kg': 30000,
      'rate_paisa_per_mt': 1000000,
      'total_amount_paisa': 30000000,
    },
    createdAt: DateTime.utc(2026, month, 1),
    cursor: 'cursor-$month',
    journalEntry: CloudJournalEntryDto(
      id: '77777777-7777-4777-8777-77777777777$month',
      operationId: op,
      accountingDate: '2026-$monthText-01',
      lines: [
        CloudJournalLineDto(
          id: '88888888-8888-4888-8888-88888888888$month',
          accountType: 'asset',
          debitPaisa: 30000000,
          creditPaisa: 0,
        ),
        CloudJournalLineDto(
          id: '99999999-9999-4999-8999-99999999999$month',
          partyId: supplier,
          accountType: 'liability',
          debitPaisa: 0,
          creditPaisa: 30000000,
        ),
      ],
    ),
  );
}

CloudSyncEvent _payment() {
  const op = 'bbbbbbbb-1111-4111-8111-bbbbbbbbbbbb';
  const voucher = 'bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb';
  return CloudSyncEvent(
    id: 'event-payment',
    operationId: op,
    dealerId: owner,
    aggregateType: 'payment_voucher',
    aggregateId: voucher,
    eventType: 'PAYMENT_MADE',
    payload: {
      'voucher_id': voucher,
      'dealer_id': owner,
      'voucher_type': 'party_payment_made',
      'account_id': bankAccount,
      'party_id': supplier,
      'amount_paisa': 50000,
      'payment_date': '2026-09-02',
    },
    createdAt: DateTime.utc(2026, 9, 2),
    cursor: 'cursor-payment',
    journalEntry: const CloudJournalEntryDto(
      id: 'bbbbbbbb-3333-4333-8333-bbbbbbbbbbbb',
      operationId: op,
      accountingDate: '2026-09-02',
      lines: [
        CloudJournalLineDto(
          id: 'payment-debit',
          partyId: supplier,
          accountType: 'liability',
          debitPaisa: 50000,
          creditPaisa: 0,
        ),
        CloudJournalLineDto(
          id: 'payment-credit',
          accountId: bankAccount,
          accountType: 'asset',
          debitPaisa: 0,
          creditPaisa: 50000,
        ),
      ],
    ),
  );
}

CloudSyncEvent _sale() {
  const op = 'cccccccc-1111-4111-8111-cccccccccccc';
  return CloudSyncEvent(
    id: 'event-sale-legacy',
    operationId: op,
    dealerId: owner,
    aggregateType: 'deal',
    aggregateId: firstDeal,
    eventType: 'SALE_FINALIZED',
    payload: {
      'deal_id': firstDeal,
      'deal_number': 'D-DSK-000001',
      'sale_id': 'cccccccc-2222-4222-8222-cccccccccccc',
      'customer_party_id': supplier,
      'sale_date': '2026-09-02',
      'sold_weight_kg': 29000,
      'rate_paisa_per_mt': 1500000,
      'total_amount_paisa': 43500000,
      'cogs_amount_paisa': 30000000,
      'payment_status': 'unpaid',
    },
    createdAt: DateTime.utc(2026, 9, 2),
    cursor: 'cursor-sale-legacy',
    journalEntry: const CloudJournalEntryDto(
      id: 'cccccccc-3333-4333-8333-cccccccccccc',
      operationId: op,
      accountingDate: '2026-09-02',
      lines: [
        CloudJournalLineDto(
          id: 'sale-receivable',
          partyId: supplier,
          accountType: 'asset',
          debitPaisa: 43500000,
          creditPaisa: 0,
        ),
        CloudJournalLineDto(
          id: 'sale-revenue',
          accountType: 'revenue',
          debitPaisa: 0,
          creditPaisa: 43500000,
        ),
        CloudJournalLineDto(
          id: 'sale-cogs',
          accountType: 'expense',
          debitPaisa: 30000000,
          creditPaisa: 0,
        ),
        CloudJournalLineDto(
          id: 'sale-inventory',
          accountType: 'asset',
          debitPaisa: 0,
          creditPaisa: 30000000,
        ),
      ],
    ),
  );
}

CloudSyncEvent _legacyReversal(
  CloudSyncEvent original, {
  required bool hasCloudLink,
  bool mismatch = false,
}) {
  final journal = original.journalEntry!;
  const op = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
  return CloudSyncEvent(
    id: 'legacy-reversal',
    operationId: op,
    dealerId: owner,
    aggregateType: 'journal_entry',
    aggregateId: hasCloudLink ? journal.id : 'legacy-device-journal',
    eventType: 'FINANCIAL_REVERSAL_POSTED',
    payload: {
      'original_entry_id': hasCloudLink ? journal.id : 'legacy-device-journal',
      if (hasCloudLink) 'original_operation_id': original.operationId,
      'original_accounting_date': journal.accountingDate,
      'reason': 'Historical correction',
      'has_replacement': false,
    },
    createdAt: original.createdAt.add(const Duration(days: 1)),
    cursor: 'legacy-reversal-cursor',
    journalEntry: CloudJournalEntryDto(
      id: 'aaaaaaaa-cccc-4ddd-8eee-ffffffffffff',
      operationId: op,
      accountingDate: journal.accountingDate,
      reversalOfEntryId: hasCloudLink ? journal.id : null,
      lines: [
        for (final line in journal.lines)
          CloudJournalLineDto(
            id: 'reversal-${line.id}',
            accountId: line.accountId,
            partyId: line.partyId,
            accountType: line.accountType,
            debitPaisa: line.creditPaisa * (mismatch ? 2 : 1),
            creditPaisa: line.debitPaisa * (mismatch ? 2 : 1),
          ),
      ],
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    FlutterSecureStorage.setMockInitialValues({});
  });
  tearDown(() => db.close());

  FreshInstallRecoveryService service(_Cloud cloud) {
    return FreshInstallRecoveryService(
      db: db,
      cloudSource: cloud,
      pullClient: cloud,
      pullService: CloudPullService(
        db: db,
        pullClient: cloud,
        projectionsService: ProjectionsService(db),
        masterDataPull: _Masters(db),
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      ),
      enrollmentService: DeviceEnrollmentService(
        database: db,
        uuidService: const UuidService(),
        secureStorage: const FlutterSecureStorage(),
        remotePrefixFetcher: (_) async => {'DSK'},
        defaultPlatform: DevicePlatform.desktop,
      ),
    );
  }

  for (final hasCloudLink in [true, false]) {
    test(
      'legacy reversal recovers purchase with cloud link=$hasCloudLink',
      () async {
        final purchase = _purchase(9, firstDeal, 'D-DSK-000001');
        final reversal = _legacyReversal(purchase, hasCloudLink: hasCloudLink);
        final recovery = service(_Cloud([purchase, reversal]));
        final result = await recovery.recover(dealerId: owner);
        expect(result.disposition, RecoveryDisposition.recovered);
        expect((await db.select(db.purchases).get()).single.status, 'reversed');
        expect((await db.select(db.deals).get()).single.isReversed, isTrue);
        final entries = await db.select(db.journalEntries).get();
        expect(entries, hasLength(2));
        final reversalHeader = entries.singleWhere(
          (e) => e.operationId == reversal.operationId,
        );
        expect(reversalHeader.reversalOfEntryId, purchase.journalEntry!.id);
        // The original header stays immutable. The reversal's foreign
        // reference, not a mutation to the posted header, records correction.
        final originalHeader = entries.singleWhere(
          (e) => e.id == purchase.journalEntry!.id,
        );
        expect(originalHeader.isReversed, isFalse);
        expect(originalHeader.reversalOfEntryId, isNull);
        expect(await db.select(db.journalLines).get(), hasLength(4));
        await recovery.recover(dealerId: owner);
        expect(await db.select(db.journalEntries).get(), hasLength(2));
        expect(await db.select(db.journalLines).get(), hasLength(4));
      },
    );
  }

  test(
    'legacy reversal with non-inverse legs rolls back and blocks recovery',
    () async {
      final purchase = _purchase(9, firstDeal, 'D-DSK-000001');
      final reversal = _legacyReversal(
        purchase,
        hasCloudLink: true,
        mismatch: true,
      );
      final recovery = service(_Cloud([purchase, reversal]));
      await expectLater(recovery.recover(dealerId: owner), throwsStateError);
      expect(await db.select(db.journalEntries).get(), hasLength(1));
      expect(await db.select(db.journalLines).get(), hasLength(2));
      expect((await db.select(db.purchases).get()).single.status, 'posted');
      expect((await db.select(db.deals).get()).single.isReversed, isFalse);
    },
  );

  test('fresh recovery restores a linked historical sale reversal', () async {
    final purchase = _purchase(9, firstDeal, 'D-DSK-000001');
    final sale = _sale();
    final reversal = _legacyReversal(sale, hasCloudLink: true);
    final recovery = service(_Cloud([purchase, sale, reversal]));
    final result = await recovery.recover(dealerId: owner);
    expect(result.disposition, RecoveryDisposition.recovered);
    expect((await db.select(db.sales).get()).single.status, 'reversed');
    expect((await db.select(db.deals).get()).single.isReversed, isTrue);
    final entries = await db.select(db.journalEntries).get();
    final linked = entries.singleWhere(
      (e) => e.operationId == reversal.operationId,
    );
    expect(linked.reversalOfEntryId, sale.journalEntry!.id);
    expect(entries, hasLength(3));
    expect(await db.select(db.journalLines).get(), hasLength(10));
    await recovery.recover(dealerId: owner);
    expect(await db.select(db.journalEntries).get(), hasLength(3));
  });

  test('fresh recovery resolves an unlinked historical payment', () async {
    final payment = _payment();
    final reversal = _legacyReversal(payment, hasCloudLink: false);
    final recovery = service(_Cloud([payment, reversal]));
    final result = await recovery.recover(dealerId: owner);
    expect(result.disposition, RecoveryDisposition.recovered);
    final voucher = (await db.select(db.paymentVouchers).get()).single;
    expect(voucher.isReversed, isTrue);
    final entries = await db.select(db.journalEntries).get();
    final linked = entries.singleWhere(
      (e) => e.operationId == reversal.operationId,
    );
    expect(linked.reversalOfEntryId, payment.journalEntry!.id);
    expect(entries, hasLength(2));
    expect(await db.select(db.journalLines).get(), hasLength(4));

    // Verify the actual SQLite protection was not weakened to fix recovery.
    await expectLater(
      db.customStatement(
        "UPDATE journal_entries SET memo = 'invalid edit' WHERE id = ?",
        [payment.journalEntry!.id],
      ),
      throwsA(anything),
    );
    await recovery.recover(dealerId: owner);
    expect(await db.select(db.journalEntries).get(), hasLength(2));
  });

  test(
    'fresh reinstall replays two months and does not double post on retry',
    () async {
      final cloud = _Cloud([
        _purchase(9, firstDeal, 'D-DSK-000001'),
        _purchase(10, secondDeal, 'D-DSK-000002'),
      ]);
      final recovery = service(cloud);

      final first = await recovery.recover(dealerId: owner);
      expect(first.disposition, RecoveryDisposition.recovered);
      expect(first.eventsApplied, 2);
      expect(await db.select(db.deals).get(), hasLength(2));
      expect(await db.select(db.purchases).get(), hasLength(2));
      expect(await db.select(db.journalEntries).get(), hasLength(2));
      expect(await db.select(db.journalLines).get(), hasLength(4));
      expect((await db.select(db.devices).get()).single.devicePrefix, 'DSK2');

      final second = await recovery.recover(dealerId: owner);
      expect(second.disposition, RecoveryDisposition.existingLocalData);
      expect(await db.select(db.journalEntries).get(), hasLength(2));
    },
  );

  test(
    'completed deal with old draft rows is repaired without reposting',
    () async {
      final purchaseEvent = _purchase(9, firstDeal, 'D-DSK-000001');
      const saleId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
      const saleOp = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
      final saleEvent = CloudSyncEvent(
        id: 'event-sale',
        operationId: saleOp,
        dealerId: owner,
        aggregateType: 'deal',
        aggregateId: firstDeal,
        eventType: 'SALE_FINALIZED',
        payload: {
          'deal_id': firstDeal,
          'deal_number': 'D-DSK-000001',
          'sale_id': saleId,
          'customer_party_id': supplier,
          'sale_date': '2026-09-02',
          'sold_weight_kg': 29000,
          'rate_paisa_per_mt': 1500000,
          'total_amount_paisa': 43500000,
          'cogs_amount_paisa': 30000000,
          'payment_status': 'unpaid',
        },
        createdAt: DateTime.utc(2026, 9, 2),
        cursor: 'cursor-sale',
      );
      await _Masters(db).pull(dealerId: owner);
      final now = DateTime.utc(2026, 9, 2);
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: firstDeal,
              dealerId: owner,
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: purchaseEvent.payload['purchase_id'] as String,
              dealId: firstDeal,
              supplierPartyId: supplier,
              purchaseDate: '2026-09-01',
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
              id: saleId,
              dealId: firstDeal,
              customerPartyId: supplier,
              saleDate: '2026-09-02',
              soldWeightKg: 29000,
              ratePaisaPerMt: 1400000,
              totalAmountPaisa: 40600000,
              status: 'draft',
              paymentStatus: 'unpaid',
              createdAt: now,
            ),
          );
      for (final event in [purchaseEvent, saleEvent]) {
        await db
            .into(db.journalEntries)
            .insert(
              JournalEntriesCompanion.insert(
                id:
                    event.journalEntry?.id ??
                    'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
                operationId: event.operationId,
                accountingDate: '2026-09-02',
                createdAt: now,
              ),
            );
      }
      await db
          .into(db.systemSettings)
          .insert(
            SystemSettingsCompanion.insert(
              key: 'FRESH_RECOVERY:$owner',
              value: 'complete',
              updatedAt: now,
            ),
          );

      final result = await service(_Cloud([purchaseEvent, saleEvent]))
          .recover(dealerId: owner);
      expect(result.disposition, RecoveryDisposition.existingLocalData);
      final aggregate = await DealService(
        database: db,
        dealerId: owner,
        uuidService: const UuidService(),
      ).getDealAggregate(DealId(firstDeal));
      expect(aggregate!.purchase!.status, 'posted');
      expect(aggregate.purchase!.totalAmount.paisa, 30000000);
      expect(aggregate.sale!.status, 'finalized');
      expect(aggregate.sale!.totalAmount.paisa, 43500000);
      expect(await db.select(db.journalEntries).get(), hasLength(2));
      expect(await db.select(db.purchases).get(), hasLength(1));
      expect(await db.select(db.sales).get(), hasLength(1));
    },
  );

  test('interrupted recovery resumes from its durable cursor', () async {
    final cloud = _Cloud([_purchase(9, firstDeal, 'D-DSK-000001')]);
    cloud.failNextPull = true;
    final recovery = service(cloud);
    await expectLater(recovery.recover(dealerId: owner), throwsStateError);
    expect((await db.select(db.systemSettings).get()).single.value, 'pending');

    final completed = await recovery.recover(dealerId: owner);
    expect(completed.disposition, RecoveryDisposition.recovered);
    expect(await db.select(db.journalEntries).get(), hasLength(1));
  });

  test(
    'backup reconciliation replays from cloud start without duplicate journals',
    () async {
      final cloud = _Cloud([_purchase(9, firstDeal, 'D-DSK-000001')]);
      final recovery = service(cloud);
      await recovery.recover(dealerId: owner);
      await recovery.requireReconciliation(owner);
      expect(
        (await db.select(db.systemSettings).get()).single.value,
        'pending',
      );
      expect(await db.select(db.syncWatermarks).get(), isEmpty);

      final result = await recovery.recover(dealerId: owner);
      expect(result.disposition, RecoveryDisposition.recovered);
      expect(await db.select(db.journalEntries).get(), hasLength(1));
      expect(await db.select(db.inboxDedup).get(), hasLength(1));
    },
  );

  test(
    'brand new cloud account opens setup without inventing records',
    () async {
      final result = await service(_Cloud([], hasProfile: false))
          .recover(dealerId: owner);
      expect(result.disposition, RecoveryDisposition.newAccount);
      expect(await db.select(db.dealerProfiles).get(), isEmpty);
      expect(await db.select(db.devices).get(), isEmpty);
    },
  );

  test('unbalanced cloud journal keeps recovery pending', () async {
    final event = _purchase(9, firstDeal, 'D-DSK-000001');
    final bad = CloudSyncEvent(
      id: event.id,
      operationId: event.operationId,
      dealerId: event.dealerId,
      aggregateType: event.aggregateType,
      aggregateId: event.aggregateId,
      eventType: event.eventType,
      payload: event.payload,
      createdAt: event.createdAt,
      cursor: event.cursor,
      journalEntry: CloudJournalEntryDto(
        id: event.journalEntry!.id,
        operationId: event.operationId,
        accountingDate: '2026-09-01',
        lines: event.journalEntry!.lines.take(1).toList(),
      ),
    );
    await expectLater(
      service(_Cloud([bad])).recover(dealerId: owner),
      throwsStateError,
    );
    expect((await db.select(db.systemSettings).get()).single.value, 'pending');
  });

  test('cloud count and cursor audit rejects an event skipped by a stale watermark', () async {
    final now = DateTime.utc(2026, 10, 1);
    await db
        .into(db.systemSettings)
        .insert(
          SystemSettingsCompanion.insert(
            key: 'FRESH_RECOVERY:$owner',
            value: 'pending',
            updatedAt: now,
          ),
        );
    await db
        .into(db.syncWatermarks)
        .insert(
          SyncWatermarksCompanion.insert(
            streamName: 'cloud_pull',
            lastCursor: const Value('cursor-9'),
            updatedAt: now,
          ),
        );
    final cloud = _Cloud([_purchase(9, firstDeal, 'D-DSK-000001')]);
    await expectLater(
      service(cloud).recover(dealerId: owner),
      throwsStateError,
    );
    expect(await db.select(db.journalEntries).get(), isEmpty);
    expect((await db.select(db.systemSettings).get()).single.value, 'pending');
  });

  test(
    'bounded pull reports incomplete history until all pages are drained',
    () async {
      final cloud = _Cloud([
        _purchase(9, firstDeal, 'D-DSK-000001'),
        _purchase(10, secondDeal, 'D-DSK-000002'),
      ]);
      final pull = CloudPullService(
        db: db,
        pullClient: cloud,
        projectionsService: ProjectionsService(db),
        masterDataPull: _Masters(db),
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );
      final first = await pull.pullAndReplay(
        dealerId: owner,
        limit: 1,
        maxPages: 1,
      );
      expect(first.isComplete, isFalse);
      expect(first.eventsApplied, 1);
      final second = await pull.pullAndReplay(
        dealerId: owner,
        limit: 1,
        maxPages: 1,
      );
      expect(second.isComplete, isFalse);
      expect(second.eventsApplied, 1);
      final last = await pull.pullAndReplay(
        dealerId: owner,
        limit: 1,
        maxPages: 1,
      );
      expect(last.isComplete, isTrue);
      expect(await db.select(db.deals).get(), hasLength(2));
    },
  );

  test(
    'empty-device safety export does not enroll or fabricate a device',
    () async {
      final export = BackupExportService(
        database: db,
        uuidService: const UuidService(),
        deviceEnrollmentService: DeviceEnrollmentService(
          database: db,
          uuidService: const UuidService(),
          secureStorage: const FlutterSecureStorage(),
        ),
      );
      final package = await export.createBackupPackage();
      expect(package.manifest.deviceId, isEmpty);
      expect(package.manifest.devicePrefix, isEmpty);
      expect(await db.select(db.devices).get(), isEmpty);
    },
  );
}
