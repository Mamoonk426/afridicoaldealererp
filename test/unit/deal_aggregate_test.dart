import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Deal Aggregate & State Machine Tests (CT-029 / DL-02 / DL-04 / DL-07)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late DealService dealService;

    final supplierId = PartyId('11111111-1111-4111-8111-111111111111');
    final customerId = PartyId('22222222-2222-4222-8222-222222222222');
    final secondCustomerId = PartyId('33333333-3333-4333-8333-333333333333');

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      dealService = DealService(
        database: db,
        uuidService: uuidService,
        dealerId: 'dealer-0001',
      );

      // Seed parties
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierId.value,
              dealerId: 'dealer-0001',
              name: 'Balochistan Coal Mining Co',
              normalizedName: 'balochistan coal mining co',
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerId.value,
              dealerId: 'dealer-0001',
              name: 'Lucky Cement Industries',
              normalizedName: 'lucky cement industries',
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: secondCustomerId.value,
              dealerId: 'dealer-0001',
              name: 'Bestway Cement',
              normalizedName: 'bestway cement',
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('creates deal in Draft status with proper display format', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
      );

      expect(deal.status, equals(DealStatus.draft));
      expect(deal.dealNumber, equals('D-DSK-000001'));
      expect(deal.devicePrefix, equals('DSK'));
      expect(deal.localSequence, equals(1));
      expect(deal.isReversed, isFalse);
    });

    test(
      'CT-029 Acceptance: draft deal and draft purchase post ZERO ledger rows',
      () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 2,
        );

        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 27),
          purchasedWeight: WeightMt.fromMt(40.5),
          ratePaisaPerMt: 3500000, // PKR 35,000 / MT
          isDraft: true,
        );

        // Verify zero rows in journal_entries and journal_lines
        final journalEntries = await db.select(db.journalEntries).get();
        final journalLines = await db.select(db.journalLines).get();

        expect(journalEntries, isEmpty);
        expect(journalLines, isEmpty);
      },
    );

    test(
      'one recorded purchase per deal: duplicate purchase is rejected',
      () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 3,
        );

        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 27),
          purchasedWeight: WeightMt.fromMt(30.0),
          ratePaisaPerMt: 3000000,
        );

        // Attempt second purchase on same deal
        expect(
          () => dealService.recordPurchase(
            dealId: deal.id,
            supplierPartyId: supplierId,
            purchaseDate: BusinessDate(2026, 10, 27),
            purchasedWeight: WeightMt.fromMt(15.0),
            ratePaisaPerMt: 3000000,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('Multiple purchases per deal are strictly prohibited'),
            ),
          ),
        );
      },
    );

    test('CT-029 Acceptance: DL-07 no multi-customer split: second sale is rejected', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 4,
      );

      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierId,
        purchaseDate: BusinessDate(2026, 10, 27),
        purchasedWeight: WeightMt.fromMt(42.0),
        ratePaisaPerMt: 3200000,
        isDraft: false,
      );

      // Transition to PendingSale
      await dealService.transitionDealStatus(deal.id, DealStatus.pendingSale);

      // Record first sale with Customer 1
      await dealService.recordSale(
        dealId: deal.id,
        customerPartyId: customerId,
        saleDate: BusinessDate(2026, 10, 28),
        soldWeight: WeightMt.fromMt(42.0),
        ratePaisaPerMt: 4000000,
        isFinalized: true,
      );

      // Attempt to link a second customer to split the deal
      expect(
        () => dealService.recordSale(
          dealId: deal.id,
          customerPartyId: secondCustomerId,
          saleDate: BusinessDate(2026, 10, 28),
          soldWeight: WeightMt.fromMt(10.0),
          ratePaisaPerMt: 4000000,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains(
              'Splitting a deal across multiple customers is strictly prohibited',
            ),
          ),
        ),
      );
    });

    test(
      'cannot record sale against Draft deal before purchase is committed',
      () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 5,
        );

        expect(
          () => dealService.recordSale(
            dealId: deal.id,
            customerPartyId: customerId,
            saleDate: BusinessDate(2026, 10, 28),
            soldWeight: WeightMt.fromMt(25.0),
            ratePaisaPerMt: 3800000,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('Cannot record a sale against a Draft deal'),
            ),
          ),
        );
      },
    );

    test(
      'valid lifecycle transitions: Draft -> PendingSale -> Completed',
      () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 6,
        );
        expect(deal.status, equals(DealStatus.draft));

        // 1. Record purchase
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 27),
          purchasedWeight: WeightMt.fromMt(35.0),
          ratePaisaPerMt: 3100000,
          isDraft: false,
        );

        // 2. Transition to PendingSale
        final pendingDeal = await dealService.transitionDealStatus(
          deal.id,
          DealStatus.pendingSale,
        );
        expect(pendingDeal.status, equals(DealStatus.pendingSale));

        // 3. Record finalized sale
        await dealService.recordSale(
          dealId: deal.id,
          customerPartyId: customerId,
          saleDate: BusinessDate(2026, 10, 28),
          soldWeight: WeightMt.fromMt(35.0),
          ratePaisaPerMt: 4200000,
          isFinalized: true,
        );

        // 4. Transition to Completed
        final completedDeal = await dealService.transitionDealStatus(
          deal.id,
          DealStatus.completed,
        );
        expect(completedDeal.status, equals(DealStatus.completed));
        expect(completedDeal.closedAt, isNotNull);

        // 5. Aggregate validation passes
        final aggregate = await dealService.getDealAggregate(deal.id);
        expect(aggregate, isNotNull);
        expect(aggregate!.deal.status, equals(DealStatus.completed));
        expect(aggregate.purchase, isNotNull);
        expect(aggregate.sale, isNotNull);
      },
    );

    group('CT-029 Acceptance: Invalid State Transitions Rejected', () {
      test(
        'Draft -> Completed is rejected (cannot skip PendingSale)',
        () async {
          final deal = await dealService.createDraftDeal(
            devicePrefix: 'DSK',
            localSequence: 7,
          );

          expect(
            () =>
                dealService.transitionDealStatus(deal.id, DealStatus.completed),
            throwsA(
              isA<ValidationFailure>().having(
                (e) => e.message,
                'message',
                contains('Draft deals cannot skip to Completed'),
              ),
            ),
          );
        },
      );

      test(
        'PendingSale -> Draft is rejected (committed purchase cannot revert)',
        () async {
          final deal = await dealService.createDraftDeal(
            devicePrefix: 'DSK',
            localSequence: 8,
          );
          await dealService.recordPurchase(
            dealId: deal.id,
            supplierPartyId: supplierId,
            purchaseDate: BusinessDate(2026, 10, 27),
            purchasedWeight: WeightMt.fromMt(20.0),
            ratePaisaPerMt: 3000000,
          );
          await dealService.transitionDealStatus(
            deal.id,
            DealStatus.pendingSale,
          );

          expect(
            () => dealService.transitionDealStatus(deal.id, DealStatus.draft),
            throwsA(
              isA<ValidationFailure>().having(
                (e) => e.message,
                'message',
                contains('committed deals cannot revert to Draft'),
              ),
            ),
          );
        },
      );

      test('Completed -> Draft is rejected', () async {
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 9,
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 27),
          purchasedWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 3000000,
        );
        await dealService.transitionDealStatus(deal.id, DealStatus.pendingSale);
        await dealService.recordSale(
          dealId: deal.id,
          customerPartyId: customerId,
          saleDate: BusinessDate(2026, 10, 28),
          soldWeight: WeightMt.fromMt(20.0),
          ratePaisaPerMt: 4000000,
          isFinalized: true,
        );
        await dealService.transitionDealStatus(deal.id, DealStatus.completed);

        expect(
          () => dealService.transitionDealStatus(deal.id, DealStatus.draft),
          throwsA(isA<ValidationFailure>()),
        );
      });

      test(
        'Reversed is terminal: cannot transition to any other state',
        () async {
          final deal = await dealService.createDraftDeal(
            devicePrefix: 'DSK',
            localSequence: 10,
          );
          await dealService.transitionDealStatus(deal.id, DealStatus.reversed);

          expect(
            () => dealService.transitionDealStatus(deal.id, DealStatus.draft),
            throwsA(isA<ValidationFailure>()),
          );
          expect(
            () => dealService.transitionDealStatus(
              deal.id,
              DealStatus.pendingSale,
            ),
            throwsA(isA<ValidationFailure>()),
          );
          expect(
            () =>
                dealService.transitionDealStatus(deal.id, DealStatus.completed),
            throwsA(isA<ValidationFailure>()),
          );
        },
      );
    });
  });
}
