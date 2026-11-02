import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/operation_dedup_service.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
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
  final truckId = TruckId('22222222-2222-4222-8222-222222222222');
  final driverId = DriverId('33333333-3333-4333-8333-333333333333');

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

    // Seed master data
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: supplierPartyId.value,
            dealerId: '00000000-0000-0000-0000-000000000001',
            name: 'Bolan Coal Mines',
            normalizedName: 'bolan coal mines',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
    await db
        .into(db.trucks)
        .insert(
          TrucksCompanion.insert(
            id: truckId.value,
            plateNumber: 'TK-7788',
            createdAt: DateTime.now(),
          ),
        );
    await db
        .into(db.drivers)
        .insert(
          DriversCompanion.insert(
            id: driverId.value,
            name: 'Gul Muhammad',
            createdAt: DateTime.now(),
          ),
        );
  });

  tearDown(() => db.close());

  group('Confirm Purchase Posting (CT-033)', () {
    test('confirms valid draft purchase, posts balanced double-entry journal, and creates virtual inventory lot', () async {
      // 1. Create a draft deal and draft purchase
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
        purchaseDate: BusinessDate(2026, 10, 27),
        purchasedWeight: WeightMt.fromMt(40.5), // 40,500 kg
        ratePaisaPerMt: 3500000, // Rs 35,000 / MT
        mineName: 'Duki Pit 1',
        isDraft: true,
      );

      // Verify zero postings before confirmation
      expect(await db.select(db.journalEntries).get(), isEmpty);
      expect(await db.select(db.journalLines).get(), isEmpty);
      expect(await db.select(db.virtualInventoryLots).get(), isEmpty);
      expect(
        (await db.select(db.syncOutbox).get())
            .where((event) => event.eventType == 'MUTABLE_RECORD_CHANGED')
            .length,
        2,
      );

      // 2. Confirm purchase posting
      final operationId = uuidService.generateOperationId();
      final aggregate = await dealService.confirmPurchasePosting(
        dealId: deal.id,
        operationId: operationId,
      );

      // 3. Verify deal state transition: Draft -> PendingSale
      expect(aggregate.deal.status, equals(DealStatus.pendingSale));
      expect(aggregate.deal.isPendingSale, isTrue);

      // 4. Verify purchase status: draft -> posted
      expect(aggregate.purchase!.isDraft, isFalse);
      expect(aggregate.purchase!.status, equals('posted'));

      // 5. Verify exactly one balanced journal entry
      final journalEntries = await db.select(db.journalEntries).get();
      expect(journalEntries.length, equals(1));
      expect(
        journalEntries.first.operationId,
        equals(operationId.value.toLowerCase()),
      );

      // 6. Verify exactly two journal lines with equal debit and credit (Acceptance: One purchase journal with equal debit/credit)
      final journalLines = await db.select(db.journalLines).get();
      expect(journalLines.length, equals(2));

      final debitLeg = journalLines.firstWhere((l) => l.debitPaisa > 0);
      final creditLeg = journalLines.firstWhere((l) => l.creditPaisa > 0);

      expect(debitLeg.accountType, equals('asset'));
      expect(debitLeg.debitPaisa, equals(141750000)); // Rs 1,417,500.00
      expect(debitLeg.creditPaisa, equals(0));

      expect(creditLeg.accountType, equals('liability'));
      expect(creditLeg.partyId, equals(supplierPartyId.value));
      expect(creditLeg.creditPaisa, equals(141750000)); // Rs 1,417,500.00
      expect(creditLeg.debitPaisa, equals(0));

      expect(debitLeg.debitPaisa, equals(creditLeg.creditPaisa)); // Balanced

      // 7. Verify virtual inventory lot created
      final inventoryLots = await db.select(db.virtualInventoryLots).get();
      expect(inventoryLots.length, equals(1));
      expect(inventoryLots.first.dealId, equals(deal.id.value));
      expect(inventoryLots.first.weightKg, equals(40500));
      expect(inventoryLots.first.costBasisPaisa, equals(141750000));
      expect(inventoryLots.first.isReleased, isFalse);

      // 8. Verify projections update accurately
      final inventoryPosition = await projectionsService
          .getVirtualInventoryPosition();
      expect(inventoryPosition.activeLotsCount, equals(1));
      expect(inventoryPosition.totalWeight.inMt, equals(40.5));
      expect(inventoryPosition.totalCostBasis.paisa, equals(141750000));

      final partyBalance = await projectionsService.getPartyBalance(
        supplierPartyId,
      );
      // Credit to liability = -1,417,500.00 (dealer owes supplier money)
      expect(partyBalance.signedNetBalance.paisa, equals(-141750000));
      expect(partyBalance.isPayable, isTrue);

      // 9. Verify sync outbox event written atomically
      final outboxRows = await db.select(db.syncOutbox).get();
      final postingRows = outboxRows
          .where((event) => event.eventType == 'PURCHASE_CONFIRMED')
          .toList();
      expect(postingRows.length, equals(1));
      expect(postingRows.first.aggregateType, equals('deal'));
      expect(postingRows.first.aggregateId, equals(deal.id.value));
    });

    test('acceptance: retry with same operationId never duplicates stock, payable, or journal (idempotency)', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 2,
        dealNumber: 'D-DSK-000002',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 27),
        purchasedWeight: WeightMt.fromMt(30.0),
        ratePaisaPerMt: 3000000,
        isDraft: true,
      );

      final fixedOpId = uuidService.generateOperationId();

      // First confirmation succeeds
      await dealService.confirmPurchasePosting(
        dealId: deal.id,
        operationId: fixedOpId,
      );

      // Retry with the same operationId must be rejected and never duplicate
      expect(
        () => dealService.confirmPurchasePosting(
          dealId: deal.id,
          operationId: fixedOpId,
        ),
        throwsA(isA<DuplicateOperationException>()),
      );

      // Invariants: Exactly 1 journal, 1 virtual lot, 1 outbox event
      final journals = await db.select(db.journalEntries).get();
      final lots = await db.select(db.virtualInventoryLots).get();
      final outbox = await db.select(db.syncOutbox).get();

      expect(journals.length, equals(1));
      expect(lots.length, equals(1));
      expect(
        outbox.where((event) => event.eventType == 'PURCHASE_CONFIRMED').length,
        equals(1),
      );

      // Virtual inventory position unchanged
      final position = await projectionsService.getVirtualInventoryPosition();
      expect(position.activeLotsCount, equals(1));
      expect(position.totalWeight.inMt, equals(30.0));
      expect(position.totalCostBasis.paisa, equals(90000000));
    });

    test('rejects confirming a deal that is not in draft state', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 3,
        dealNumber: 'D-DSK-000003',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        purchaseDate: BusinessDate(2026, 10, 27),
        purchasedWeight: WeightMt.fromMt(25.0),
        ratePaisaPerMt: 2500000,
        isDraft: true,
      );

      // First confirmation moves to pendingSale
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // Second attempt with fresh opId fails because state is already pendingSale
      expect(
        () => dealService.confirmPurchasePosting(dealId: deal.id),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('already in "pendingSale"'),
          ),
        ),
      );
    });

    test('rejects confirming a deal without an associated purchase', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 4,
        dealNumber: 'D-DSK-000004',
      );

      expect(
        () => dealService.confirmPurchasePosting(dealId: deal.id),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('No purchase record'),
          ),
        ),
      );
    });
  });
}
