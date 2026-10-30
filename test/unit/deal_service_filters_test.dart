import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';

void main() {
  group('DealService Filters & Joins (CT-034)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late DealService dealService;

    final supplier1 = PartyId('11111111-1111-4111-8111-111111111111');
    final supplier2 = PartyId('22222222-2222-4222-8222-222222222222');
    final customer1 = PartyId('33333333-3333-4333-8333-333333333333');

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      dealService = DealService(database: db, uuidService: uuidService);

      // Seed Parties
      final now = DateTime.now();
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplier1.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Coal Mining Co',
              normalizedName: 'balochistan coal mining co',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplier2.value,
              dealerId: 'dealer-1',
              name: 'Sindh Lignite Corp',
              normalizedName: 'sindh lignite corp',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customer1.value,
              dealerId: 'dealer-1',
              name: 'Alpha Steel Mills',
              normalizedName: 'alpha steel mills',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('watchDeals joins purchase and supplier data correctly', () async {
      // Create Deal 1: Draft with Purchase
      final deal1 = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );
      await dealService.recordPurchase(
        dealId: deal1.id,
        supplierPartyId: supplier1,
        purchaseDate: BusinessDate(2026, 10, 20),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000,
        isDraft: true,
      );

      // Create Deal 2: Draft with Purchase
      final deal2 = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 2,
        dealNumber: 'D-DSK-000002',
      );
      await dealService.recordPurchase(
        dealId: deal2.id,
        supplierPartyId: supplier2,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(50.0),
        ratePaisaPerMt: 3000000,
        isDraft: true,
      );

      final deals = await dealService.watchDeals().first;
      expect(deals.length, equals(2));

      final first = deals.firstWhere((d) => d.dealNumber == 'D-DSK-000001');
      expect(first.supplierName, equals('Balochistan Coal Mining Co'));
      expect(first.purchaseDate, equals(BusinessDate(2026, 10, 20)));
      expect(first.purchasedWeight?.inMt, equals(40.0));
      expect(first.purchaseTotal?.paisa, equals(140000000));
      expect(first.status, equals(DealStatus.draft));

      final second = deals.firstWhere((d) => d.dealNumber == 'D-DSK-000002');
      expect(second.supplierName, equals('Sindh Lignite Corp'));
      expect(second.purchaseDate, equals(BusinessDate(2026, 10, 25)));
      expect(second.purchasedWeight?.inMt, equals(50.0));
      expect(second.purchaseTotal?.paisa, equals(150000000));
    });

    test('watchDeals filters by DealStatus', () async {
      await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );
      final deal2 = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 2,
        dealNumber: 'D-DSK-000002',
      );
      await dealService.recordPurchase(
        dealId: deal2.id,
        supplierPartyId: supplier2,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(25.0),
        ratePaisaPerMt: 2000000,
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal2.id);

      // Filter: only draft
      final drafts = await dealService
          .watchDeals(filterStatus: DealStatus.draft)
          .first;
      expect(drafts.length, equals(1));
      expect(drafts.first.dealNumber, equals('D-DSK-000001'));

      // Filter: only pending sale
      final pending = await dealService
          .watchDeals(filterStatus: DealStatus.pendingSale)
          .first;
      expect(pending.length, equals(1));
      expect(pending.first.dealNumber, equals('D-DSK-000002'));

      // Filter: completed
      final completed = await dealService
          .watchDeals(filterStatus: DealStatus.completed)
          .first;
      expect(completed, isEmpty);
    });

    test(
      'watchDeals filters by search query on deal number or supplier name',
      () async {
        final deal1 = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 1,
          dealNumber: 'D-DSK-000001',
        );
        await dealService.recordPurchase(
          dealId: deal1.id,
          supplierPartyId: supplier1,
          purchaseDate: BusinessDate(2026, 10, 20),
          purchasedWeight: WeightMt.fromMt(40.0),
          ratePaisaPerMt: 3500000,
          isDraft: true,
        );

        final deal2 = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 2,
          dealNumber: 'D-DSK-000002',
        );
        await dealService.recordPurchase(
          dealId: deal2.id,
          supplierPartyId: supplier2,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(50.0),
          ratePaisaPerMt: 3000000,
          isDraft: true,
        );

        // Search by deal number
        final searchNum = await dealService
            .watchDeals(searchQuery: '000002')
            .first;
        expect(searchNum.length, equals(1));
        expect(searchNum.first.dealNumber, equals('D-DSK-000002'));

        // Search by supplier name substring
        final searchSup = await dealService
            .watchDeals(searchQuery: 'balochistan')
            .first;
        expect(searchSup.length, equals(1));
        expect(searchSup.first.dealNumber, equals('D-DSK-000001'));

        // Search non-existent
        final searchNone = await dealService
            .watchDeals(searchQuery: 'nonexistent')
            .first;
        expect(searchNone, isEmpty);
      },
    );

    test('watchDeals filters by purchase date range', () async {
      final deal1 = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );
      await dealService.recordPurchase(
        dealId: deal1.id,
        supplierPartyId: supplier1,
        purchaseDate: BusinessDate(2026, 10, 10),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000,
        isDraft: true,
      );

      final deal2 = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 2,
        dealNumber: 'D-DSK-000002',
      );
      await dealService.recordPurchase(
        dealId: deal2.id,
        supplierPartyId: supplier2,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(50.0),
        ratePaisaPerMt: 3000000,
        isDraft: true,
      );

      // Range strictly covering deal 2
      final dateFiltered = await dealService
          .watchDeals(
            fromDate: BusinessDate(2026, 10, 20),
            toDate: BusinessDate(2026, 10, 31),
          )
          .first;
      expect(dateFiltered.length, equals(1));
      expect(dateFiltered.first.dealNumber, equals('D-DSK-000002'));
    });
  });
}
