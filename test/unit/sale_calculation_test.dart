import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/rate_per_mt.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/sales/services/sale_calculation_service.dart';

void main() {
  group('SaleCalculationService Unit Tests (CT-036)', () {
    const service = SaleCalculationService();

    group('Sold Weight Validation (DL-06 / CT-036)', () {
      test('accepts valid decimal weights in metric tons', () {
        expect(service.validateSoldWeight('40.5').inKg, equals(40500));
        expect(service.validateSoldWeight('40.500').inKg, equals(40500));
        expect(service.validateSoldWeight('40.500 MT').inKg, equals(40500));
        expect(service.validateSoldWeight(' 25.123 ').inKg, equals(25123));
        expect(service.validateSoldWeight('100').inKg, equals(100000));
      });

      test('rejects empty, null, or whitespace weight strings', () {
        expect(
          () => service.validateSoldWeight(null),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('required'),
            ),
          ),
        );
        expect(
          () => service.validateSoldWeight(''),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('required'),
            ),
          ),
        );
        expect(
          () => service.validateSoldWeight('   '),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('required'),
            ),
          ),
        );
      });

      test('rejects non-positive and zero weights', () {
        expect(
          () => service.validateSoldWeight('0'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('greater than zero'),
            ),
          ),
        );
        expect(
          () => service.validateSoldWeight('0.000'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('greater than zero'),
            ),
          ),
        );
        expect(
          () => service.validateSoldWeight('-15.5'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('greater than zero'),
            ),
          ),
        );
      });

      test('rejects non-numeric weight strings', () {
        expect(
          () => service.validateSoldWeight('abc'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('Invalid weight format'),
            ),
          ),
        );
        expect(
          () => service.validateSoldWeight('40.5.5'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('Invalid weight format'),
            ),
          ),
        );
      });
    });

    group('Sale Rate Validation', () {
      test('accepts valid positive sale rates', () {
        expect(service.validateSaleRate('42000').paisaPerMt, equals(4200000));
        expect(
          service.validateSaleRate('42000.50').paisaPerMt,
          equals(4200050),
        );
        expect(
          service.validateSaleRate('Rs 42,000 / MT').paisaPerMt,
          equals(4200000),
        );
        expect(
          service.validateSaleRate('PKR 38,500.25').paisaPerMt,
          equals(3850025),
        );
      });

      test('rejects empty or whitespace rate strings', () {
        expect(
          () => service.validateSaleRate(null),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('required'),
            ),
          ),
        );
        expect(
          () => service.validateSaleRate(''),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('required'),
            ),
          ),
        );
      });

      test('rejects zero and negative sale rates', () {
        expect(
          () => service.validateSaleRate('0'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('greater than zero'),
            ),
          ),
        );
        expect(
          () => service.validateSaleRate('-5000'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('greater than zero'),
            ),
          ),
        );
      });
    });

    group('Mine No Validation', () {
      test('accepts non-empty mine reference', () {
        expect(service.validateMineNo('Pit 4'), equals('Pit 4'));
        expect(
          service.validateMineNo('  Mine No. 12  '),
          equals('Mine No. 12'),
        );
      });

      test('rejects empty or whitespace mine reference', () {
        expect(
          () => service.validateMineNo(null),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('required'),
            ),
          ),
        );
        expect(
          () => service.validateMineNo('   '),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('required'),
            ),
          ),
        );
      });
    });

    group('Calculation & Shortage Invariants (DL-06 / CT-036)', () {
      test(
        'computes exact billable sale total without floating point drift',
        () {
          final soldWeight = WeightMt.fromMt(40.250);
          final rate = RatePerMt.fromRupees(42000);
          final purchasedWeight = WeightMt.fromMt(40.500);

          final result = service.calculate(
            soldWeight: soldWeight,
            rate: rate,
            purchasedWeight: purchasedWeight,
          );

          // 40.250 MT * 42,000 = 1,690,500.00 PKR = 169050000 paisa
          expect(result.totalAmount.paisa, equals(169050000));
          expect(result.formattedTotal, equals('Rs 1,690,500.00'));

          // Shortage detection: 40.250 - 40.500 = -0.250 MT (-250 kg)
          expect(result.hasShortage, isTrue);
          expect(result.weightVarianceKg, equals(-250));
          expect(result.shortageKg, equals(250));
          expect(result.shortageMt, equals(0.250));
        },
      );

      test(
        'detects surplus or zero variance when sold weight >= purchased weight',
        () {
          final soldWeight = WeightMt.fromMt(50.000);
          final rate = RatePerMt.fromRupees(35000);
          final purchasedWeight = WeightMt.fromMt(49.800);

          final result = service.calculate(
            soldWeight: soldWeight,
            rate: rate,
            purchasedWeight: purchasedWeight,
          );

          expect(result.hasShortage, isFalse);
          expect(result.weightVarianceKg, equals(200));
          expect(result.shortageKg, equals(0));
        },
      );

      test('tryCalculate handles invalid or null inputs gracefully without crashing', () {
        expect(
          service.tryCalculate(rawSoldWeight: null, rawSaleRate: '40000'),
          isNull,
        );
        expect(
          service.tryCalculate(rawSoldWeight: '40.5', rawSaleRate: null),
          isNull,
        );
        expect(
          service.tryCalculate(rawSoldWeight: '-10', rawSaleRate: '40000'),
          isNull,
        );
        expect(
          service.tryCalculate(rawSoldWeight: '40.5', rawSaleRate: 'invalid'),
          isNull,
        );

        final valid = service.tryCalculate(
          rawSoldWeight: '40.0',
          rawSaleRate: '35000',
        );
        expect(valid, isNotNull);
        expect(valid!.totalAmount, equals(PkrAmount.fromRupees(1400000)));
      });
    });
  });
}
