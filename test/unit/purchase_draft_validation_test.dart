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
  late AppDatabase db;
  late DealService service;
  final supplierId = PartyId('11111111-1111-4111-8111-111111111111');
  final secondSupplierId = PartyId('22222222-2222-4222-8222-222222222222');

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = DealService(database: db, uuidService: const UuidService());
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: supplierId.value,
            dealerId: '00000000-0000-0000-0000-000000000001',
            name: 'Supplier 1',
            normalizedName: 'supplier 1',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: secondSupplierId.value,
            dealerId: '00000000-0000-0000-0000-000000000001',
            name: 'Supplier 2',
            normalizedName: 'supplier 2',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
  });

  tearDown(() => db.close());

  group('Purchase Draft Form & Lifecycle (CT-031)', () {
    test(
      'saves a deterministic unposted purchase draft with zero ledger impact',
      () async {
        final deal = await service.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 1,
        );
        final purchase = await service.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 27),
          purchasedWeight: WeightMt.fromMt(40.5),
          ratePaisaPerMt: 3500000,
          isDraft: true,
        );

        expect(purchase.totalAmount.paisa, 141750000);
        expect(purchase.isDraft, isTrue);
        expect(await db.select(db.journalEntries).get(), isEmpty);
        expect(await db.select(db.journalLines).get(), isEmpty);
      },
    );

    test(
      'updates an unposted draft purchase freely without ledger side effects',
      () async {
        final deal = await service.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 2,
        );
        final original = await service.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 27),
          purchasedWeight: WeightMt.fromMt(40.0),
          ratePaisaPerMt: 3000000,
          isDraft: true,
        );

        // Update the draft with revised weight, rate, and new supplier
        final updated = await service.updateDraftPurchase(
          dealId: deal.id,
          supplierPartyId: secondSupplierId,
          purchaseDate: BusinessDate(2026, 10, 28),
          purchasedWeight: WeightMt.fromMt(50.0),
          ratePaisaPerMt: 3200000,
          mineName: 'Revised Pit A',
        );

        expect(updated.id, equals(original.id)); // Identity preserved
        expect(updated.dealId, equals(deal.id));
        expect(updated.supplierPartyId, equals(secondSupplierId));
        expect(updated.purchasedWeight.inMt, equals(50.0));
        expect(updated.ratePaisaPerMt, equals(3200000));
        expect(updated.totalAmount.paisa, equals(160000000));
        expect(updated.mineName, equals('Revised Pit A'));
        expect(updated.isDraft, isTrue);

        // Still strictly zero journal entries
        expect(await db.select(db.journalEntries).get(), isEmpty);
        expect(await db.select(db.journalLines).get(), isEmpty);
      },
    );

    test('deletes an unposted draft deal and its purchase cleanly', () async {
      final deal = await service.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 3,
      );
      await service.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierId,
        purchaseDate: BusinessDate(2026, 10, 27),
        purchasedWeight: WeightMt.fromMt(35.0),
        ratePaisaPerMt: 2800000,
        isDraft: true,
      );

      // Verify records exist in SQLite
      expect(await service.getDealById(deal.id), isNotNull);
      final purchasesBefore = await (db.select(
        db.purchases,
      )..where((p) => p.dealId.equals(deal.id.value))).get();
      expect(purchasesBefore, isNotEmpty);

      // Delete the draft deal
      await service.deleteDraftDeal(deal.id);

      // Verify records removed cleanly
      expect(await service.getDealById(deal.id), isNull);
      final purchasesAfter = await (db.select(
        db.purchases,
      )..where((p) => p.dealId.equals(deal.id.value))).get();
      expect(purchasesAfter, isEmpty);

      // Ledger remains completely untouched
      expect(await db.select(db.journalEntries).get(), isEmpty);
      expect(await db.select(db.journalLines).get(), isEmpty);
    });

    test(
      'rejects deleting or directly updating a confirmed/posted deal',
      () async {
        final deal = await service.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 4,
        );
        await service.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 27),
          purchasedWeight: WeightMt.fromMt(40.0),
          ratePaisaPerMt: 3000000,
          isDraft: true,
        );

        // Transition deal to pendingSale (confirm purchase posting)
        await service.transitionDealStatus(deal.id, DealStatus.pendingSale);

        // Attempting to update or delete the confirmed deal must be rejected
        expect(
          () => service.updateDraftPurchase(
            dealId: deal.id,
            supplierPartyId: secondSupplierId,
            purchaseDate: BusinessDate(2026, 10, 28),
            purchasedWeight: WeightMt.fromMt(45.0),
            ratePaisaPerMt: 3100000,
          ),
          throwsA(isA<ValidationFailure>()),
        );

        expect(
          () => service.deleteDraftDeal(deal.id),
          throwsA(isA<ValidationFailure>()),
        );
      },
    );

    test('rejects zero weight and non-positive rate', () async {
      final deal = await service.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 5,
      );

      expect(
        () => service.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 27),
          purchasedWeight: WeightMt.zero(),
          ratePaisaPerMt: 3500000,
        ),
        throwsA(isA<ValidationFailure>()),
      );

      expect(
        () => service.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 27),
          purchasedWeight: WeightMt.fromMt(1),
          ratePaisaPerMt: 0,
        ),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });
}
