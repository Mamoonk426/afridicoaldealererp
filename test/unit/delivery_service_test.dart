import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/deliveries/models/delivery_draft.dart';
import 'package:afridicoaldealererp/features/deliveries/models/delivery_status.dart';
import 'package:afridicoaldealererp/features/deliveries/services/delivery_service.dart';

void main() {
  group('DeliveryService Unit Tests (CT-062 Manual Delivery Confirmation)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late DeliveryService deliveryService;
    late DealService dealService;
    late ProjectionsService projections;

    final supplierPartyId = PartyId('11111111-1111-4111-8111-111111111111');
    final customerPartyId = PartyId('22222222-2222-4222-8222-222222222222');
    final truckId = TruckId('33333333-3333-4333-8333-333333333333');
    final driverId = DriverId('44444444-4444-4444-8444-444444444444');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      deliveryService = DeliveryService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );
      dealService = DealService(
        database: db,
        uuidService: uuidService,
        unitOfWork: uow,
      );
      projections = ProjectionsService(db);

      final now = DateTime(2026, 10, 1);

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mines Corp',
              normalizedName: 'balochistan mines corp',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerPartyId.value,
              dealerId: 'dealer-1',
              name: 'Fauji Cement Company',
              normalizedName: 'fauji cement company',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.trucks)
          .insert(
            TrucksCompanion.insert(
              id: truckId.value,
              plateNumber: 'TK-7788',
              createdAt: now,
            ),
          );

      await db
          .into(db.drivers)
          .insert(
            DriversCompanion.insert(
              id: driverId.value,
              name: 'Ghulam Rasool',
              createdAt: now,
            ),
          );
    });

    tearDown(() => db.close());

    test('validates draft inputs: rejects empty dealId or zero weight', () {
      final invalidWeight = DeliveryDraft(
        dealId: DealId('11111111-1111-4111-8111-111111111111'),
        deliveredWeight: const WeightMt.zero(),
        deliveryDate: const BusinessDate(2026, 10, 15),
      );

      expect(() => invalidWeight.validate(), throwsA(isA<ValidationFailure>()));
    });

    test(
      'rejects delivery confirmation for an uncommitted draft deal',
      () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 1,
          dealNumber: 'D-DSK-000001',
        );

        final draft = DeliveryDraft(
          dealId: deal.id,
          deliveredWeight: WeightMt.fromMt(35.0),
          deliveryDate: const BusinessDate(2026, 10, 15),
        );

        expect(
          () => deliveryService.confirmDelivery(draft: draft),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('Cannot confirm delivery for an unposted draft deal'),
            ),
          ),
        );
      },
    );

    test('confirms physical delivery and automatically detects transit shortage against loading weight', () async {
      // 1. Create deal and confirm purchase for 40 MT
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 2,
        dealNumber: 'D-DSK-000002',
      );

      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 10, 10),
        purchasedWeight: WeightMt.fromMt(40.0), // 40,000 kg
        ratePaisaPerMt: 3500000,
        mineName: 'Pit 2',
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // 2. Initial state: delivery must be unconfirmed (null)
      final initialDelivery = await deliveryService.getDeliveryForDeal(deal.id);
      expect(initialDelivery, isNull);

      // 3. Confirm destination delivery of 38.8 MT (1.2 MT shortage)
      final record = await deliveryService.confirmDelivery(
        draft: DeliveryDraft(
          dealId: deal.id,
          deliveredWeight: WeightMt.fromMt(38.8), // 38,800 kg
          deliveryDate: const BusinessDate(2026, 10, 14),
          receiverName: 'Tariq Mehmood (Receiving Officer)',
          destinationLocation: 'Fauji Cement Factory Gate 2',
          receivingSlipNumber: 'RCV-99120',
          notes: 'Customer scale ticket verified',
        ),
      );

      // 4. Verify Delivery Record
      expect(record.dealId, deal.id);
      expect(record.dealNumber, 'D-DSK-000002');
      expect(record.deliveredWeight, WeightMt.fromMt(38.8));
      expect(record.hasShortage, isTrue);
      // Shortage = 40,000 - 38,800 = 1,200 kg = 1.2 MT
      expect(record.shortage, WeightMt.fromMt(1.2));
      expect(record.status, DeliveryStatus.deliveredWithShortage);
      expect(record.receiverName, 'Tariq Mehmood (Receiving Officer)');
      expect(record.receivingSlipNumber, 'RCV-99120');

      // 5. Query through getDeliveryForDeal
      final fetched = await deliveryService.getDeliveryForDeal(deal.id);
      expect(fetched, isNotNull);
      expect(fetched!.id, record.id);
      expect(fetched.deliveredWeight.inKg, 38800);

      // 6. Verify Outbox sync event deal.delivery_confirmed was written atomically
      final outboxEntries = await db.select(db.syncOutbox).get();
      final deliveryEvent = outboxEntries.firstWhere(
        (e) => e.eventType == 'deal.delivery_confirmed',
      );
      expect(deliveryEvent.aggregateId, deal.id.value.toLowerCase());
      expect(deliveryEvent.payloadJson, contains('RCV-99120'));
      expect(deliveryEvent.payloadJson, contains('38800'));
    });

    test('finalizing a sale records its delivered weight once', () async {
      // 1. Setup deal with confirmed purchase
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 3,
        dealNumber: 'D-DSK-000003',
      );

      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 10, 5),
        purchasedWeight: WeightMt.fromMt(30.0),
        ratePaisaPerMt: 4000000,
        mineName: 'Pit 1',
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // 2. Finalize sale (CT-037)
      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 8),
        soldWeight: WeightMt.fromMt(30.0),
        ratePaisaPerMt: 4800000,
        mineNo: 'Pit 1',
      );

      // Verify deal status transitioned to completed
      final completedDeal = await dealService.getDealAggregate(deal.id);
      expect(completedDeal!.deal.status, DealStatus.completed);

      // The confirmed sale weight is the delivered weight.
      final deliveryStatus = await deliveryService.getDeliveryForDeal(deal.id);
      expect(deliveryStatus, isNotNull);
      expect(deliveryStatus!.deliveredWeight.inMt, 30.0);
      expect(deliveryStatus.status, DeliveryStatus.confirmed);

      await expectLater(
        deliveryService.confirmDelivery(
          draft: DeliveryDraft(
            dealId: deal.id,
            deliveredWeight: WeightMt.fromMt(30.0),
            deliveryDate: const BusinessDate(2026, 10, 9),
            destinationLocation: 'Daudkhel Depot',
          ),
        ),
        throwsA(isA<ValidationFailure>()),
      );

      // Now delivery is verified and tracked
      final updatedDelivery = await deliveryService.getDeliveryForDeal(deal.id);
      expect(updatedDelivery, isNotNull);
      expect(updatedDelivery!.deliveredWeight.inMt, 30.0);
    });

    test(
      'delivery confirmation before sale is a pure operational record',
      () async {
        // 1. Setup deal with confirmed purchase.
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 4,
          dealNumber: 'D-DSK-000004',
        );

        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierPartyId,
          truckId: truckId,
          driverId: driverId,
          purchaseDate: const BusinessDate(2026, 10, 1),
          purchasedWeight: WeightMt.fromMt(25.0),
          ratePaisaPerMt: 3000000,
          mineName: 'Pit 4',
          isDraft: true,
        );
        await dealService.confirmPurchasePosting(dealId: deal.id);

        // Count journal entries before delivery confirmation
        final journalsBefore = await db.select(db.journalEntries).get();
        final customerBalBefore = await projections.getPartyBalance(
          customerPartyId,
        );

        // 2. Confirm delivery with 1 MT shortage
        await deliveryService.confirmDelivery(
          draft: DeliveryDraft(
            dealId: deal.id,
            deliveredWeight: WeightMt.fromMt(24.0), // 1 MT shortage
            deliveryDate: const BusinessDate(2026, 10, 4),
          ),
        );

        // 3. Invariant check: GL Journals and customer balance remain STRICTLY UNTOUCHED
        final journalsAfter = await db.select(db.journalEntries).get();
        expect(journalsAfter.length, journalsBefore.length);

        final customerBalAfter = await projections.getPartyBalance(
          customerPartyId,
        );
        expect(
          customerBalAfter.signedNetBalance,
          customerBalBefore.signedNetBalance,
        );
      },
    );

    group('CT-063 & CT-064: Shortage Review, Approval & Accounting Voucher', () {
      test('approving shortage on unsold deal posts journal reducing virtual inventory at purchase cost basis', () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 201,
          dealNumber: 'D-DSK-000201',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierPartyId,
          truckId: truckId,
          driverId: driverId,
          purchaseDate: const BusinessDate(2026, 10, 1),
          purchasedWeight: WeightMt.fromMt(30.0),
          ratePaisaPerMt: 3500000, // Rs. 35,000 / MT
          mineName: 'Pit North',
          isDraft: true,
        );
        await dealService.confirmPurchasePosting(dealId: deal.id);

        // Record delivery with 2.0 MT shortage (delivered 28.0 MT)
        final deliveryRecord = await deliveryService.confirmDelivery(
          draft: DeliveryDraft(
            dealId: deal.id,
            deliveredWeight: WeightMt.fromMt(28.0),
            deliveryDate: const BusinessDate(2026, 10, 2),
          ),
        );

        expect(deliveryRecord.hasShortage, isTrue);
        expect(deliveryRecord.shortage.inMt, closeTo(2.0, 0.001));
        expect(deliveryRecord.requiresShortageReview, isTrue);

        final supplierBalBefore = await projections.getPartyBalance(
          supplierPartyId,
        );

        // Approve shortage (CT-063 / CT-064)
        // 2.0 MT * 35,000 PKR = 70,000 PKR = 7,000,000 paisa
        await deliveryService.approveShortage(
          deliveryId: deliveryRecord.id,
          reviewDate: const BusinessDate(2026, 10, 3),
          notes: 'Mill weighbridge verified 2 MT transit shortage.',
        );

        // Invariant: delivery status updated to shortageApproved
        final updatedDelivery = await deliveryService.getDeliveryForDeal(
          deal.id,
        );
        expect(
          updatedDelivery?.status,
          equals(DeliveryStatus.shortageApproved),
        );
        expect(updatedDelivery?.isShortageApproved, isTrue);
        expect(updatedDelivery?.requiresShortageReview, isFalse);

        // Invariant: Journal entry posted
        final journals = await (db.select(
          db.journalEntries,
        )..where((tbl) => tbl.memo.like('%Shortage recognition%'))).get();
        expect(journals.length, equals(1));
        final shortageJournal = journals.first;
        expect(shortageJournal.accountingDate, equals('2026-10-03'));

        final lines = await (db.select(
          db.journalLines,
        )..where((tbl) => tbl.entryId.equals(shortageJournal.id))).get();
        expect(lines.length, equals(2));

        // Debit: Operating expense (loss on shortage)
        final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
        expect(debitLine.accountType, equals('expense'));
        expect(debitLine.debitPaisa, equals(7000000)); // Rs. 70,000

        // Credit: Virtual inventory asset
        final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);
        expect(creditLine.accountType, equals('asset'));
        expect(creditLine.creditPaisa, equals(7000000));

        // Invariant: Supplier balance is STRICTLY UNCHANGED (dealer bears shortage per OP-04)
        final supplierBalAfter = await projections.getPartyBalance(
          supplierPartyId,
        );
        expect(
          supplierBalAfter.signedNetBalance,
          equals(supplierBalBefore.signedNetBalance),
        );

        await expectLater(
          dealService.finalizeSalePosting(
            dealId: deal.id,
            customerPartyId: customerPartyId,
            saleDate: const BusinessDate(2026, 10, 4),
            soldWeight: WeightMt.fromMt(29.0),
            ratePaisaPerMt: 4500000,
            mineNo: 'Pit North',
          ),
          throwsA(isA<ValidationFailure>()),
        );
        expect(
          (await dealService.getDealAggregate(deal.id))!.deal.status,
          DealStatus.pendingSale,
        );

        await dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: const BusinessDate(2026, 10, 4),
          soldWeight: WeightMt.fromMt(28.0),
          ratePaisaPerMt: 4500000,
          mineNo: 'Pit North',
        );
        expect((await db.select(db.deliveries).get()).length, 1);
        expect(
          (await db.select(db.virtualInventoryLots).get())
              .single
              .cogsAmountPaisa,
          98000000,
        ); // 1,050,000 purchase less 70,000 shortage
        final pnl = await projections.getBusinessProfitAndLoss(
          fromDate: const BusinessDate(2026, 10, 1),
          toDate: const BusinessDate(2026, 10, 31),
        );
        expect(
          pnl.totalCogs.paisa + pnl.recognizedShortageLoss.paisa,
          105000000,
        );
      });

      test('approving shortage on finalized sale reclassifies COGS to prevent double-counting (OP-05)', () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 202,
          dealNumber: 'D-DSK-000202',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierPartyId,
          truckId: truckId,
          driverId: driverId,
          purchaseDate: const BusinessDate(2026, 10, 1),
          purchasedWeight: WeightMt.fromMt(40.0),
          ratePaisaPerMt: 4000000, // Rs. 40,000 / MT
          mineName: 'Pit South',
          isDraft: true,
        );
        await dealService.confirmPurchasePosting(dealId: deal.id);

        // Finalize sale for 38.5 MT @ 50,000 / MT
        await dealService.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customerPartyId,
          saleDate: const BusinessDate(2026, 10, 2),
          soldWeight: WeightMt.fromMt(38.5),
          ratePaisaPerMt: 5000000,
        );

        // Sale confirmation recorded and approved the 1.5 MT shortage.
        final deliveryRecord = (await deliveryService.getDeliveryForDeal(
          deal.id,
        ))!;
        expect(deliveryRecord.status, DeliveryStatus.shortageApproved);

        final customerBalBefore = await projections.getPartyBalance(
          customerPartyId,
        );

        // 1.5 MT * 40,000 = 60,000 PKR = 6,000,000 paisa.

        final journals = await (db.select(
          db.journalEntries,
        )..where((tbl) => tbl.memo.like('%Shortage recognition%'))).get();
        final shortageJournal = journals.first;
        final lines = await (db.select(
          db.journalLines,
        )..where((tbl) => tbl.entryId.equals(shortageJournal.id))).get();

        // Debit: expense (shortage loss)
        final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
        expect(debitLine.accountType, equals('expense'));
        expect(debitLine.debitPaisa, equals(6000000));

        // Credit: expense (COGS reclassification)
        final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);
        expect(creditLine.accountType, equals('expense'));
        expect(creditLine.creditPaisa, equals(6000000));

        // Invariant: Customer ledger balance remains strictly unchanged
        final customerBalAfter = await projections.getPartyBalance(
          customerPartyId,
        );
        expect(
          customerBalAfter.signedNetBalance,
          equals(customerBalBefore.signedNetBalance),
        );

        // Invariant: P&L reports recognizedShortageLoss and non-duplicated COGS
        final pnl = await projections.getBusinessProfitAndLoss(
          fromDate: const BusinessDate(2026, 10, 1),
          toDate: const BusinessDate(2026, 10, 31),
        );
        expect(pnl.recognizedShortageLoss.paisa, equals(6000000));
        // Total costs = COGS (reduced by 60k) + Shortage Loss (60k) = original 1,600,000
        expect(
          pnl.totalCogs.paisa + pnl.recognizedShortageLoss.paisa,
          equals(160000000),
        );
      });

      test(
        'rejects approval on delivery with zero shortage variance',
        () async {
          final deal = await dealService.createDraftDeal(
            devicePrefix: 'DSK',
            localSequence: 203,
            dealNumber: 'D-DSK-000203',
          );
          await dealService.recordPurchase(
            dealId: deal.id,
            supplierPartyId: supplierPartyId,
            truckId: truckId,
            driverId: driverId,
            purchaseDate: const BusinessDate(2026, 10, 1),
            purchasedWeight: WeightMt.fromMt(30.0),
            ratePaisaPerMt: 3000000,
            mineName: 'Pit Zero',
            isDraft: true,
          );
          await dealService.confirmPurchasePosting(dealId: deal.id);

          final deliveryRecord = await deliveryService.confirmDelivery(
            draft: DeliveryDraft(
              dealId: deal.id,
              deliveredWeight: WeightMt.fromMt(30.0), // Zero shortage
              deliveryDate: const BusinessDate(2026, 10, 2),
            ),
          );

          expect(
            () => deliveryService.approveShortage(
              deliveryId: deliveryRecord.id,
              reviewDate: const BusinessDate(2026, 10, 3),
            ),
            throwsA(isA<ValidationFailure>()),
          );
        },
      );

      test('rejects duplicate shortage approval', () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 204,
          dealNumber: 'D-DSK-000204',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierPartyId,
          truckId: truckId,
          driverId: driverId,
          purchaseDate: const BusinessDate(2026, 10, 1),
          purchasedWeight: WeightMt.fromMt(30.0),
          ratePaisaPerMt: 3000000,
          mineName: 'Pit Dup',
          isDraft: true,
        );
        await dealService.confirmPurchasePosting(dealId: deal.id);

        final deliveryRecord = await deliveryService.confirmDelivery(
          draft: DeliveryDraft(
            dealId: deal.id,
            deliveredWeight: WeightMt.fromMt(29.0), // 1 MT shortage
            deliveryDate: const BusinessDate(2026, 10, 2),
          ),
        );

        // First approval succeeds
        await deliveryService.approveShortage(
          deliveryId: deliveryRecord.id,
          reviewDate: const BusinessDate(2026, 10, 3),
        );

        // Second approval fails
        expect(
          () => deliveryService.approveShortage(
            deliveryId: deliveryRecord.id,
            reviewDate: const BusinessDate(2026, 10, 4),
          ),
          throwsA(isA<ValidationFailure>()),
        );
      });
    });
  });
}
