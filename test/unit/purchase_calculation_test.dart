import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/rate_per_mt.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/purchases/services/purchase_calculation_service.dart';

void main() {
  const calc = PurchaseCalculationService();

  group('Purchase Calculation and Validation Service (CT-032)', () {
    test('computes exact deterministic totals for standard trade values', () {
      // 40.5 MT @ 35,000 PKR/MT = 1,417,500.00 PKR
      final result1 = calc.calculate(
        weight: WeightMt.fromMt(40.5),
        rate: RatePerMt.fromRupees(35000),
      );
      expect(result1.totalAmount.paisa, equals(141750000));
      expect(result1.totalAmount.inRupees, equals(1417500.0));
      expect(result1.formattedTotal, equals('Rs 1,417,500.00'));

      // 55.25 MT @ 28,400 PKR/MT = 1,569,100.00 PKR
      final result2 = calc.calculate(
        weight: WeightMt.fromMt(55.25),
        rate: RatePerMt.fromRupees(28400),
      );
      expect(result2.totalAmount.paisa, equals(156910000));
      expect(result2.formattedTotal, equals('Rs 1,569,100.00'));
    });

    test('computes exact deterministic totals with fractional MT and half-up rounding', () {
      // 33.333 MT (33,333 kg) @ 33,333.33 PKR/MT (3,333,333 paisa/MT)
      // (33333 * 3333333 + 500) ~/ 1000 = 111109989 paisa = Rs 1,111,099.89
      final result = calc.calculate(
        weight: WeightMt.fromKg(33333),
        rate: const RatePerMt.fromPaisa(3333333),
      );
      expect(result.totalAmount.paisa, equals(111109989));
      expect(result.totalAmount.inRupees, equals(1111099.89));
    });

    test(
      'calculateFromStrings parses valid numeric strings deterministically',
      () {
        final result = calc.calculateFromStrings(
          weightInput: '42.5',
          rateInput: '32000',
        );
        expect(result.weight.inMt, equals(42.5));
        expect(result.rate.inRupees, equals(32000.0));
        expect(result.totalAmount.inRupees, equals(1360000.0));
        expect(result.formattedTotal, equals('Rs 1,360,000.00'));
      },
    );

    test('tryCalculate returns valid result or null on invalid/incomplete input without throwing', () {
      expect(
        calc.tryCalculate(weightInput: '40', rateInput: '30000'),
        isNotNull,
      );
      expect(calc.tryCalculate(weightInput: '', rateInput: '30000'), isNull);
      expect(calc.tryCalculate(weightInput: null, rateInput: '30000'), isNull);
      expect(calc.tryCalculate(weightInput: '40', rateInput: null), isNull);
      expect(calc.tryCalculate(weightInput: '0', rateInput: '30000'), isNull);
      expect(calc.tryCalculate(weightInput: '-5', rateInput: '30000'), isNull);
      expect(calc.tryCalculate(weightInput: '40', rateInput: '0'), isNull);
      expect(calc.tryCalculate(weightInput: '40', rateInput: '-100'), isNull);
      expect(calc.tryCalculate(weightInput: 'abc', rateInput: '30000'), isNull);
    });

    test(
      'rejects zero and negative weights with descriptive validation errors',
      () {
        expect(
          () => calc.validateWeight('0'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('greater than zero'),
            ),
          ),
        );
        expect(
          () => calc.validateWeight('0.00'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('greater than zero'),
            ),
          ),
        );
        expect(
          () => calc.validateWeight('-10.5'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('greater than zero'),
            ),
          ),
        );
      },
    );

    test(
      'rejects zero and negative rates with descriptive validation errors',
      () {
        expect(
          () => calc.validateRate('0'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('greater than zero'),
            ),
          ),
        );
        expect(
          () => calc.validateRate('-500'),
          throwsA(isA<ValidationFailure>()),
        );
      },
    );

    test('rejects empty, non-numeric, or malformed strings', () {
      expect(() => calc.validateWeight(''), throwsA(isA<ValidationFailure>()));
      expect(
        () => calc.validateWeight('   '),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        () => calc.validateWeight('fourty'),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        () => calc.validateWeight('40.5.5'),
        throwsA(isA<ValidationFailure>()),
      );

      expect(() => calc.validateRate(''), throwsA(isA<ValidationFailure>()));
      expect(() => calc.validateRate('   '), throwsA(isA<ValidationFailure>()));
      expect(() => calc.validateRate('N/A'), throwsA(isA<ValidationFailure>()));
      expect(
        () => calc.validateRate('35000.25.50'),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });

  group('DealService Master Data Invariant Validation (CT-032)', () {
    late AppDatabase db;
    late DealService service;
    final validSupplierId = PartyId('11111111-1111-4111-8111-111111111111');
    final validTruckId = TruckId('22222222-2222-4222-8222-222222222222');
    final validDriverId = DriverId('33333333-3333-4333-8333-333333333333');

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = DealService(database: db, uuidService: const UuidService());

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: validSupplierId.value,
              dealerId: '00000000-0000-0000-0000-000000000001',
              name: 'Valid Supplier',
              normalizedName: 'valid supplier',
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );
      await db
          .into(db.trucks)
          .insert(
            TrucksCompanion.insert(
              id: validTruckId.value,
              plateNumber: 'TK-1234',
              createdAt: DateTime.now(),
            ),
          );
      await db
          .into(db.drivers)
          .insert(
            DriversCompanion.insert(
              id: validDriverId.value,
              name: 'Valid Driver',
              createdAt: DateTime.now(),
            ),
          );
    });

    tearDown(() => db.close());

    test(
      'rejects recording purchase with non-existent supplier party',
      () async {
        final deal = await service.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 1,
        );
        final bogusSupplier = PartyId('99999999-9999-4999-8999-999999999999');

        expect(
          () => service.recordPurchase(
            dealId: deal.id,
            supplierPartyId: bogusSupplier,
            purchaseDate: BusinessDate(2026, 10, 27),
            purchasedWeight: WeightMt.fromMt(40),
            ratePaisaPerMt: 3000000,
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

    test(
      'rejects recording purchase with non-existent truck or driver',
      () async {
        final deal = await service.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 2,
        );
        final bogusTruck = TruckId('99999999-9999-4999-8999-999999999999');
        final bogusDriver = DriverId('88888888-8888-4888-8888-888888888888');

        expect(
          () => service.recordPurchase(
            dealId: deal.id,
            supplierPartyId: validSupplierId,
            truckId: bogusTruck,
            purchaseDate: BusinessDate(2026, 10, 27),
            purchasedWeight: WeightMt.fromMt(40),
            ratePaisaPerMt: 3000000,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('Truck'),
            ),
          ),
        );

        expect(
          () => service.recordPurchase(
            dealId: deal.id,
            supplierPartyId: validSupplierId,
            driverId: bogusDriver,
            purchaseDate: BusinessDate(2026, 10, 27),
            purchasedWeight: WeightMt.fromMt(40),
            ratePaisaPerMt: 3000000,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('Driver'),
            ),
          ),
        );
      },
    );

    test('records purchase with valid master data references and deterministic total', () async {
      final deal = await service.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 3,
      );
      final purchase = await service.recordPurchase(
        dealId: deal.id,
        supplierPartyId: validSupplierId,
        truckId: validTruckId,
        driverId: validDriverId,
        purchaseDate: BusinessDate(2026, 10, 27),
        purchasedWeight: WeightMt.fromMt(45.5),
        ratePaisaPerMt: 3200000,
        isDraft: true,
      );

      expect(purchase.totalAmount.paisa, equals(145600000));
      expect(purchase.totalAmount.inRupees, equals(1456000.0));
      expect(purchase.truckId, equals(validTruckId));
      expect(purchase.driverId, equals(validDriverId));
    });
  });
}
