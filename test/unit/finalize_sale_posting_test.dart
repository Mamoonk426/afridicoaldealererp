import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';

import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/operation_dedup_service.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';

void main() {
  late AppDatabase db;
  late UuidService uuidService;
  late UnitOfWork unitOfWork;
  late DealService dealService;
  late ProjectionsService projectionsService;

  final supplierPartyId = PartyId('11111111-1111-4111-8111-111111111111');
  final customerPartyId = PartyId('22222222-2222-4222-8222-222222222222');
  final truckId = TruckId('33333333-3333-4333-8333-333333333333');
  final driverId = DriverId('44444444-4444-4444-8444-444444444444');
  final accountId = AccountId('55555555-5555-4555-8555-555555555555');

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    uuidService = const UuidService();
    unitOfWork = UnitOfWork(db: db, uuidService: uuidService);
    dealService = DealService(
      database: db,
      uuidService: uuidService,
      unitOfWork: unitOfWork,
    );
    projectionsService = ProjectionsService(db);

    // Seed master parties
    final now = DateTime.now();
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: supplierPartyId.value,
            dealerId: '00000000-0000-0000-0000-000000000001',
            name: 'Balochistan Mines Corp',
            normalizedName: 'balochistan mines corp',
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: customerPartyId.value,
            dealerId: '00000000-0000-0000-0000-000000000001',
            name: 'Lucky Cement Industries',
            normalizedName: 'lucky cement industries',
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.trucks)
        .insert(
          TrucksCompanion.insert(
            id: truckId.value,
            plateNumber: 'TK-9922',
            createdAt: now,
          ),
        );
    await db
        .into(db.drivers)
        .insert(
          DriversCompanion.insert(
            id: driverId.value,
            name: 'Sher Muhammad',
            createdAt: now,
          ),
        );
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: accountId.value,
            dealerId: '00000000-0000-0000-0000-000000000001',
            accountType: 'BANK',
            accountLabel: 'Meezan Bank - Main Operations',
            bankName: const Value('Meezan Bank'),
            createdAt: now,
          ),
        );
  });

  tearDown(() => db.close());

  group('Finalize Sale Revenue and COGS Posting (CT-037)', () {
    test(
      'cancel and resell preserves original sale and restores inventory once',
      () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 1,
          dealNumber: 'D-DSK-000001',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierPartyId,
          truckId: truckId,
          driverId: driverId,
          purchaseDate: const BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(20),
          ratePaisaPerMt: 3500000,
        );
        await dealService.confirmPurchasePosting(dealId: deal.id);
        final first = await dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: const BusinessDate(2026, 10, 27),
          soldWeight: WeightMt.fromMt(20),
          ratePaisaPerMt: 4000000,
        );
        final firstId = first.sale!.id.value;
        final originalSale = await (db.select(
          db.sales,
        )..where((row) => row.id.equals(firstId))).getSingle();
        final journal =
            await (db.select(db.journalEntries)..where(
                  (row) => row.operationId.equals(originalSale.operationId!),
                ))
                .getSingle();
        final reversalService = FinancialReversalService(db: db);
        await reversalService.reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: JournalEntryId(journal.id),
            reason: 'Sale entered in error',
          ),
        );
        expect(
          (await dealService.getDealById(deal.id))!.status,
          DealStatus.pendingSale,
        );
        expect((await dealService.getDealAggregate(deal.id))!.sale, isNull);
        expect(
          (await projectionsService.getVirtualInventoryPosition())
              .totalWeight
              .inMt,
          20,
        );
        expect(
          (await projectionsService.getPartyBalance(customerPartyId))
              .signedNetBalance
              .paisa,
          0,
        );
        expect(
          (await projectionsService.getPartyBalance(supplierPartyId))
              .signedNetBalance
              .paisa,
          -70000000,
        );
        final next = await dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: const BusinessDate(2026, 10, 28),
          soldWeight: WeightMt.fromMt(20),
          ratePaisaPerMt: 4500000,
        );
        expect(next.sale!.id.value, isNot(firstId));
        final rows = await db.select(db.sales).get();
        expect(rows.length, 2);
        expect(rows.singleWhere((row) => row.id == firstId).status, 'reversed');
        expect(
          rows.singleWhere((row) => row.id == firstId).totalAmountPaisa,
          80000000,
        );
        expect(
          rows.singleWhere((row) => row.status == 'finalized').totalAmountPaisa,
          90000000,
        );
        expect((await db.select(db.purchases).get()).length, 1);
        expect(
          (await projectionsService.getVirtualInventoryPosition())
              .totalWeight
              .inMt,
          0,
        );
        expect(
          (await projectionsService.getPartyBalance(customerPartyId))
              .signedNetBalance
              .paisa,
          90000000,
        );
      },
    );

    test('rejects the supplier as customer before any sale or financial writes, including retry', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(30),
        ratePaisaPerMt: 3000000,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);
      final journalsBefore = await db.select(db.journalEntries).get();
      final linesBefore = await db.select(db.journalLines).get();
      final outboxBefore = await db.select(db.syncOutbox).get();
      final balanceBefore = await projectionsService.getPartyBalance(
        supplierPartyId,
      );
      final inventoryBefore = await db.select(db.virtualInventoryLots).get();
      final operationId = uuidService.generateOperationId();
      final rejection = throwsA(
        isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          'Customer and supplier must be different parties for this deal.',
        ),
      );

      for (final finalized in [false, true]) {
        await expectLater(
          dealService.recordSale(
            dealId: deal.id,
            customerPartyId: supplierPartyId,
            saleDate: BusinessDate(2026, 10, 26),
            soldWeight: WeightMt.fromMt(30),
            ratePaisaPerMt: 4000000,
            isFinalized: finalized,
          ),
          rejection,
        );
      }
      for (var attempt = 0; attempt < 2; attempt++) {
        await expectLater(
          dealService.finalizeSalePosting(
            dealId: deal.id,
            customerPartyId: supplierPartyId,
            saleDate: BusinessDate(2026, 10, 26),
            soldWeight: WeightMt.fromMt(30),
            ratePaisaPerMt: 4000000,
            operationId: operationId,
            immediateReceiptAccountId: accountId,
            immediateReceiptAmount: PkrAmount.fromPaisa(100000),
          ),
          rejection,
        );
      }
      expect(await db.select(db.sales).get(), isEmpty);
      expect(await db.select(db.paymentVouchers).get(), isEmpty);
      expect(await db.select(db.journalEntries).get(), journalsBefore);
      expect(await db.select(db.journalLines).get(), linesBefore);
      expect(await db.select(db.syncOutbox).get(), outboxBefore);
      expect(await db.select(db.virtualInventoryLots).get(), inventoryBefore);
      expect(
        (await projectionsService.getPartyBalance(supplierPartyId))
            .signedNetBalance,
        balanceBefore.signedNetBalance,
      );
      expect(
        (await dealService.getDealById(deal.id))!.status,
        DealStatus.pendingSale,
      );
    });

    test('posts balanced double-entry journal with receivable, revenue, and COGS release', () async {
      // 1. Setup a deal with confirmed purchase and virtual inventory lot
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(40.5), // 40,500 kg
        ratePaisaPerMt: 3500000, // Rs 35,000 / MT -> Rs 1,417,500
        mineName: 'Pit 7 Chamalang',
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // Verify pendingSale state and unreleased virtual lot before sale finalization
      var preInventory = await projectionsService.getVirtualInventoryPosition();
      expect(preInventory.activeLotsCount, equals(1));
      expect(preInventory.totalWeight.inMt, equals(40.5));
      expect(preInventory.totalCostBasis.paisa, equals(141750000));

      var preCustomerBal = await projectionsService.getPartyBalance(
        customerPartyId,
      );
      expect(preCustomerBal.signedNetBalance.paisa, equals(0));

      // 2. Finalize sale with customer receivable and COGS recognition
      final operationId = uuidService.generateOperationId();
      final aggregate = await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(
          40.2,
        ), // 40,200 kg (delivery shortage of 300 kg)
        ratePaisaPerMt: 4200000, // Rs 42,000 / MT -> total Rs 1,688,400
        mineNo: 'Pit 4 Chamalang',
        operationId: operationId,
      );

      // 3. Verify deal state transition: pendingSale -> completed with closedAt set
      expect(aggregate.deal.status, equals(DealStatus.completed));
      expect(aggregate.deal.closedAt, isNotNull);

      // 4. Verify sale status: finalized with exact details
      expect(aggregate.sale, isNotNull);
      expect(aggregate.sale!.isFinalized, isTrue);
      expect(aggregate.sale!.customerPartyId, equals(customerPartyId));
      expect(aggregate.sale!.soldWeight.inKg, equals(40200));
      expect(aggregate.sale!.ratePaisaPerMt, equals(4200000));
      expect(
        aggregate.sale!.totalAmount.paisa,
        equals(168840000),
      ); // Rs 1,688,400.00
      expect(aggregate.sale!.mineNo, equals('Pit 4 Chamalang'));

      // Purchase, sale, and dealer-borne shortage reclassification post once.
      final journalEntries = await db.select(db.journalEntries).get();
      expect(journalEntries.length, equals(3));
      final delivery = (await db.select(db.deliveries).get()).single;
      expect(delivery.deliveredWeightKg, 40200);
      expect(delivery.shortageKg, 300);
      expect(delivery.status, 'shortage_approved');

      final saleJournal = journalEntries.firstWhere(
        (j) => j.operationId == operationId.value.toLowerCase(),
      );
      expect(saleJournal.memo, contains('D-DSK-000001'));

      // 6. Verify 4-line balanced journal for sale finalization
      final saleLines = await (db.select(
        db.journalLines,
      )..where((l) => l.entryId.equals(saleJournal.id))).get();
      expect(saleLines.length, equals(4));

      // Leg 1: Customer Receivable (Debit, Asset)
      final customerReceivableLine = saleLines.firstWhere(
        (l) => l.accountType == 'asset' && l.partyId == customerPartyId.value,
      );
      expect(customerReceivableLine.debitPaisa, equals(168840000));
      expect(customerReceivableLine.creditPaisa, equals(0));

      // Leg 2: Sales Revenue (Credit, Revenue)
      final revenueLine = saleLines.firstWhere(
        (l) => l.accountType == 'revenue',
      );
      expect(revenueLine.creditPaisa, equals(168840000));
      expect(revenueLine.debitPaisa, equals(0));
      expect(revenueLine.partyId, isNull);

      // Leg 3: Cost of Goods Sold (Debit, Expense)
      final cogsLine = saleLines.firstWhere((l) => l.accountType == 'expense');
      expect(cogsLine.debitPaisa, equals(141750000)); // Lot cost basis
      expect(cogsLine.creditPaisa, equals(0));
      expect(cogsLine.partyId, isNull);

      // Leg 4: Virtual Coal Inventory Relief (Credit, Asset)
      final inventoryCreditLine = saleLines.firstWhere(
        (l) => l.accountType == 'asset' && l.partyId == null,
      );
      expect(
        inventoryCreditLine.creditPaisa,
        equals(141750000),
      ); // Lot cost basis
      expect(inventoryCreditLine.debitPaisa, equals(0));

      // Balanced check: Total Debits == Total Credits (Rs 3,105,900.00)
      final totalDebits = saleLines.fold<int>(
        0,
        (sum, l) => sum + l.debitPaisa,
      );
      final totalCredits = saleLines.fold<int>(
        0,
        (sum, l) => sum + l.creditPaisa,
      );
      expect(totalDebits, equals(168840000 + 141750000));
      expect(totalDebits, equals(totalCredits));

      // 7. Verify virtual inventory lot is released
      final lots = await db.select(db.virtualInventoryLots).get();
      expect(lots.length, equals(1));
      expect(lots.first.isReleased, isTrue);
      expect(lots.first.releasedAt, isNotNull);
      expect(lots.first.cogsAmountPaisa, equals(141750000));

      // 8. Verify projections reflect accurate state
      // Customer has receivable owed to dealer (+1,688,400.00)
      final customerBal = await projectionsService.getPartyBalance(
        customerPartyId,
      );
      expect(customerBal.signedNetBalance.paisa, equals(168840000));
      expect(customerBal.isReceivable, isTrue);

      // Supplier still has payable owed by dealer (-1,417,500.00)
      final supplierBal = await projectionsService.getPartyBalance(
        supplierPartyId,
      );
      expect(supplierBal.signedNetBalance.paisa, equals(-141750000));
      expect(supplierBal.isPayable, isTrue);

      // Virtual inventory position is relieved (0 active lots, 0 kg, 0 cost basis)
      final postInventory = await projectionsService
          .getVirtualInventoryPosition();
      expect(postInventory.activeLotsCount, equals(0));
      expect(postInventory.totalWeight.inKg, equals(0));
      expect(postInventory.totalCostBasis.paisa, equals(0));

      // 9. Verify sync outbox event written atomically
      final outboxRows = await db.select(db.syncOutbox).get();
      final saleEvent = outboxRows.firstWhere(
        (o) => o.eventType == 'SALE_FINALIZED',
      );
      expect(saleEvent.aggregateType, equals('deal'));
      expect(saleEvent.aggregateId, equals(deal.id.value));
      expect(saleEvent.status, equals('pending'));
    });

    test('acceptance: retry with same operationId never duplicates revenue, receivable, or COGS (idempotency)', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 2,
        dealNumber: 'D-DSK-000002',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(30.0),
        ratePaisaPerMt: 3000000, // Rs 900,000 cost basis
        mineName: 'Pit 2',
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      final fixedOpId = uuidService.generateOperationId();

      // First finalization succeeds
      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(30.0),
        ratePaisaPerMt: 3800000,
        operationId: fixedOpId,
      );

      // Second attempt with the same OperationId must throw DuplicateOperationException
      expect(
        () => dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: BusinessDate(2026, 10, 27),
          soldWeight: WeightMt.fromMt(30.0),
          ratePaisaPerMt: 3800000,
          operationId: fixedOpId,
        ),
        throwsA(isA<DuplicateOperationException>()),
      );

      // Invariants: Exactly 2 journal entries total (1 purchase + 1 sale), exactly 1 sale row
      final journals = await db.select(db.journalEntries).get();
      expect(journals.length, equals(2));

      final sales = await db.select(db.sales).get();
      expect(sales.length, equals(1));

      // Customer balance remains strictly unchanged (Rs 1,140,000.00)
      final customerBal = await projectionsService.getPartyBalance(
        customerPartyId,
      );
      expect(customerBal.signedNetBalance.paisa, equals(114000000));
    });

    test('hard invariant: strictly rejects sale finalization without an unreleased virtual lot (no COGS for unsold inventory)', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 3,
        dealNumber: 'D-DSK-000003',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(20.0),
        ratePaisaPerMt: 2000000,
        isDraft: false,
      );
      // Manually transition deal without virtual lot creation
      await dealService.transitionDealStatus(deal.id, DealStatus.pendingSale);

      expect(
        () => dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: BusinessDate(2026, 10, 27),
          soldWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 2500000,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('No active virtual inventory lot found'),
          ),
        ),
      );
    });

    test('rejects finalizing sale on a deal in draft state', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 4,
        dealNumber: 'D-DSK-000004',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(20.0),
        ratePaisaPerMt: 2000000,
        isDraft: true,
      );

      expect(
        () => dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: BusinessDate(2026, 10, 27),
          soldWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 2500000,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('Cannot finalize sale on a Draft deal'),
          ),
        ),
      );
    });

    test('rejects finalizing sale on an already completed deal', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 5,
        dealNumber: 'D-DSK-000005',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(20.0),
        ratePaisaPerMt: 2000000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // First finalization completes the deal
      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(20.0),
        ratePaisaPerMt: 2500000,
      );

      // Second attempt on completed deal
      expect(
        () => dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: BusinessDate(2026, 10, 27),
          soldWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 2500000,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('Deal is in "completed" state'),
          ),
        ),
      );
    });

    test(
      'rejects finalizing sale with non-existent customer master party',
      () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 6,
          dealNumber: 'D-DSK-000006',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierPartyId,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 2000000,
          isDraft: true,
        );
        await dealService.confirmPurchasePosting(dealId: deal.id);

        final nonExistentPartyId = PartyId(uuidService.generate());

        expect(
          () => dealService.finalizeSalePosting(
            dealId: deal.id,
            customerPartyId: nonExistentPartyId,
            saleDate: BusinessDate(2026, 10, 27),
            soldWeight: WeightMt.fromMt(20.0),
            ratePaisaPerMt: 2500000,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('does not exist in master records'),
            ),
          ),
        );
      },
    );

    test('rejects invalid non-positive sold weights and rates', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 7,
        dealNumber: 'D-DSK-000007',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(20.0),
        ratePaisaPerMt: 2000000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // Non-positive sold weight
      expect(
        () => dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: BusinessDate(2026, 10, 27),
          soldWeight: WeightMt.fromMt(0),
          ratePaisaPerMt: 2500000,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('Sold weight must be greater than zero'),
          ),
        ),
      );

      // Non-positive rate
      expect(
        () => dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: BusinessDate(2026, 10, 27),
          soldWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 0,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('Sale rate must be greater than zero'),
          ),
        ),
      );
    });

    test('updates existing unfinalized draft sale to finalized instead of creating duplicates', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 8,
        dealNumber: 'D-DSK-000008',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(35.0),
        ratePaisaPerMt: 3000000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // Pre-record an unfinalized draft sale
      await dealService.recordSale(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: BusinessDate(2026, 10, 26),
        soldWeight: WeightMt.fromMt(34.8),
        ratePaisaPerMt: 3900000,
        isFinalized: false,
      );

      expect((await db.select(db.sales).get()).length, equals(1));

      // Finalize the sale
      final aggregate = await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(35.0),
        ratePaisaPerMt: 4000000,
      );

      expect(aggregate.deal.status, equals(DealStatus.completed));
      expect(aggregate.sale!.isFinalized, isTrue);

      // Still exactly 1 row in sales table (updated in place)
      final sales = await db.select(db.sales).get();
      expect(sales.length, equals(1));
      expect(sales.first.status, equals('finalized'));
      expect(sales.first.soldWeightKg, equals(35000));
      expect(sales.first.ratePaisaPerMt, equals(4000000));
    });
  });

  group('Immediate Receipt During Sale Posting (CT-038 / FN-06)', () {
    test('posts atomic sale finalization with full immediate receipt (status = paid)', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 20,
        dealNumber: 'D-DSK-000020',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 2500000, // Rs 1,000,000 purchase
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // Finalize sale: 40 MT @ Rs 35,000 = Rs 1,400,000. Full immediate receipt = Rs 1,400,000
      final fullAmount = PkrAmount.fromRupees(1400000);
      final aggregate = await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000,
        mineNo: 'Pit 9 Chamalang',
        immediateReceiptAccountId: accountId,
        immediateReceiptAmount: fullAmount,
        immediateReceiptNotes: 'Full payment received via Meezan Bank',
      );

      // 1. Deal is completed and sale is finalized with paymentStatus 'paid'
      expect(aggregate.deal.status, equals(DealStatus.completed));
      expect(aggregate.sale!.isFinalized, isTrue);
      expect(aggregate.sale!.paymentStatus, equals('paid'));

      // 2. Virtual inventory lot is released
      final lots = await db.select(db.virtualInventoryLots).get();
      final lot = lots.firstWhere((l) => l.dealId == deal.id.value);
      expect(lot.isReleased, isTrue);

      // 3. Payment voucher record exists and is explicitly linked to deal and account
      final vouchers = await (db.select(
        db.paymentVouchers,
      )..where((v) => v.dealId.equals(deal.id.value))).get();
      expect(vouchers.length, equals(1));
      final voucher = vouchers.first;
      expect(voucher.voucherType, equals('party_receipt_received'));
      expect(voucher.accountId, equals(accountId.value));
      expect(voucher.partyId, equals(customerPartyId.value));
      expect(voucher.amountPaisa, equals(fullAmount.paisa));
      expect(voucher.isReversed, isFalse);

      // 4. Two balanced double-entry journals created: Sale Journal (4 lines) and Receipt Journal (2 lines)
      final journals = await db.select(db.journalEntries).get();
      expect(
        journals.length,
        equals(3),
      ); // 1 for purchase, 1 for sale, 1 for receipt

      // 5. Customer party signed balance is net 0 (receivable debited Rs 1.4M, payment credited Rs 1.4M)
      final customerBal = await projectionsService.getPartyBalance(
        customerPartyId,
      );
      expect(customerBal.isSettled, isTrue);
      expect(customerBal.signedNetBalance.paisa, equals(0));

      // 6. Receiving account balance is debited by Rs 1,400,000
      final accBal = await projectionsService.getAccountBalance(accountId);
      expect(accBal.currentBalance.paisa, equals(fullAmount.paisa));

      // 7. Sync outbox contains distinct SALE_FINALIZED and PAYMENT_RECEIVED events
      final outbox = await db.select(db.syncOutbox).get();
      expect(
        outbox.any(
          (e) =>
              e.eventType == 'SALE_FINALIZED' && e.aggregateId == deal.id.value,
        ),
        isTrue,
      );
      expect(
        outbox.any(
          (e) =>
              e.eventType == 'PAYMENT_RECEIVED' && e.aggregateId == voucher.id,
        ),
        isTrue,
      );

      // 8. Deal settlement projection reflects Paid in full
      final settlement = await projectionsService.getDealSettlement(deal.id);
      expect(settlement.saleReceivable.paisa, equals(fullAmount.paisa));
      expect(
        settlement.customerCollectedAmount.paisa,
        equals(fullAmount.paisa),
      );
      expect(settlement.customerRemainingBalance.paisa, equals(0));
      expect(
        settlement.customerCollectionStatus,
        equals(DealPaymentStatus.paid),
      );
    });

    test('posts atomic sale finalization with partial immediate receipt (status = partial)', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 21,
        dealNumber: 'D-DSK-000021',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 2500000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // Total sale: 40 MT @ Rs 35,000 = Rs 1,400,000. Partial immediate receipt = Rs 500,000
      final partialAmount = PkrAmount.fromRupees(500000);
      final aggregate = await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000,
        immediateReceiptAccountId: accountId,
        immediateReceiptAmount: partialAmount,
      );

      expect(aggregate.deal.status, equals(DealStatus.completed));
      expect(aggregate.sale!.paymentStatus, equals('partial'));

      // Customer party balance owes Rs 900,000
      final customerBal = await projectionsService.getPartyBalance(
        customerPartyId,
      );
      expect(customerBal.isReceivable, isTrue);
      expect(
        customerBal.signedNetBalance.paisa,
        equals(90000000),
      ); // Rs 900,000

      // Bank account increased by Rs 500,000
      final accBal = await projectionsService.getAccountBalance(accountId);
      expect(accBal.currentBalance.paisa, equals(partialAmount.paisa));

      // Deal settlement projection reflects Partial
      final settlement = await projectionsService.getDealSettlement(deal.id);
      expect(settlement.saleReceivable.paisa, equals(140000000));
      expect(settlement.customerCollectedAmount.paisa, equals(50000000));
      expect(settlement.customerRemainingBalance.paisa, equals(90000000));
      expect(
        settlement.customerCollectionStatus,
        equals(DealPaymentStatus.partial),
      );
    });

    test('posts atomic sale finalization with overpayment receipt (status = paid with customer advance)', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 22,
        dealNumber: 'D-DSK-000022',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 2500000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // Total sale: 40 MT @ Rs 25,000 = Rs 1,000,000. Overpayment receipt = Rs 1,200,000
      final overpayment = PkrAmount.fromRupees(1200000);
      final aggregate = await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 2500000,
        immediateReceiptAccountId: accountId,
        immediateReceiptAmount: overpayment,
      );

      expect(aggregate.deal.status, equals(DealStatus.completed));
      expect(aggregate.sale!.paymentStatus, equals('paid'));

      // Customer party balance has negative signed balance (-Rs 200,000 / advance owed back to customer)
      final customerBal = await projectionsService.getPartyBalance(
        customerPartyId,
      );
      expect(customerBal.isPayable, isTrue);
      expect(
        customerBal.signedNetBalance.paisa,
        equals(-20000000),
      ); // -Rs 200,000

      // Deal settlement projection remaining is clamped to 0
      final settlement = await projectionsService.getDealSettlement(deal.id);
      expect(settlement.customerRemainingBalance.paisa, equals(0));
      expect(
        settlement.customerCollectionStatus,
        equals(DealPaymentStatus.paid),
      );
    });

    test(
      'rejects immediate receipt if receiving account is omitted or invalid',
      () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 23,
          dealNumber: 'D-DSK-000023',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierPartyId,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 2000000,
          isDraft: true,
        );
        await dealService.confirmPurchasePosting(dealId: deal.id);

        // Missing receiving account
        expect(
          () => dealService.finalizeSalePosting(
            dealId: deal.id,
            customerPartyId: customerPartyId,
            saleDate: BusinessDate(2026, 10, 27),
            soldWeight: WeightMt.fromMt(20.0),
            ratePaisaPerMt: 3000000,
            immediateReceiptAccountId: null,
            immediateReceiptAmount: PkrAmount.fromRupees(500000),
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('Receiving bank or cash account must be selected'),
            ),
          ),
        );

        // Non-existent receiving account
        expect(
          () => dealService.finalizeSalePosting(
            dealId: deal.id,
            customerPartyId: customerPartyId,
            saleDate: BusinessDate(2026, 10, 27),
            soldWeight: WeightMt.fromMt(20.0),
            ratePaisaPerMt: 3000000,
            immediateReceiptAccountId: AccountId(
              '99999999-9999-4999-8999-999999999999',
            ),
            immediateReceiptAmount: PkrAmount.fromRupees(500000),
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('does not exist in master records'),
            ),
          ),
        );
      },
    );
  });
}
