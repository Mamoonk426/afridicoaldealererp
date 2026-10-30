import 'package:flutter_test/flutter_test.dart';
import 'package:afridicoaldealererp/core/types/types.dart';

void main() {
  group('PkrAmount', () {
    test('creates zero amount', () {
      const zero = PkrAmount.zero();
      expect(zero.paisa, equals(0));
      expect(zero.inRupees, equals(0.0));
      expect(zero.isZero, isTrue);
      expect(zero.isPositive, isFalse);
      expect(zero.isNegative, isFalse);
    });

    test('creates from rupees and rounds half-up to nearest paisa', () {
      final amount = PkrAmount.fromRupees(125000.505);
      expect(amount.paisa, equals(12500051));
      expect(amount.inRupees, equals(125000.51));
    });

    test('parses various formatted PKR strings', () {
      expect(PkrAmount.parse('125000').paisa, equals(12500000));
      expect(PkrAmount.parse('125,000.50').paisa, equals(12500050));
      expect(PkrAmount.parse('Rs 125,000.00').paisa, equals(12500000));
      expect(PkrAmount.parse('PKR 50.25').paisa, equals(5025));
      expect(PkrAmount.parse('-500.50').paisa, equals(-50050));
      expect(PkrAmount.parse('(500.50)').paisa, equals(-50050));
    });

    test('rejects invalid or non-numeric strings', () {
      expect(() => PkrAmount.parse(''), throwsFormatException);
      expect(() => PkrAmount.parse('abc'), throwsFormatException);
      expect(() => PkrAmount.parse('Rs ABC'), throwsFormatException);
      expect(PkrAmount.tryParse('invalid'), isNull);
    });

    test('arithmetic operations preserve exact precision', () {
      final a = PkrAmount.fromRupees(100.25);
      final b = PkrAmount.fromRupees(50.80);

      expect((a + b).inRupees, equals(151.05));
      expect((a - b).inRupees, equals(49.45));
      expect((-a).inRupees, equals(-100.25));
      expect((a * 2).inRupees, equals(200.50));
    });

    test('comparisons work accurately', () {
      final a = PkrAmount.fromRupees(100);
      final b = PkrAmount.fromRupees(200);

      expect(a < b, isTrue);
      expect(b > a, isTrue);
      expect(a == PkrAmount.fromRupees(100), isTrue);
    });

    test('formats correctly with commas and currency symbol', () {
      final amount = PkrAmount.fromRupees(1250000.50);
      expect(amount.format(), equals('Rs 1,250,000.50'));
      expect(amount.format(includeSymbol: false), equals('1,250,000.50'));

      final negative = PkrAmount.fromRupees(-5000);
      expect(negative.format(), equals('-Rs 5,000.00'));
      expect(
        negative.format(useParenthesesForNegative: true),
        equals('(Rs 5,000.00)'),
      );
    });
  });

  group('WeightMt', () {
    test('creates from kg and MT', () {
      final w = WeightMt.fromMt(24.500);
      expect(w.inKg, equals(24500));
      expect(w.inMt, equals(24.5));
      expect(w.format(), equals('24.500 MT'));
    });

    test('parses weight strings with unit or comma', () {
      expect(WeightMt.parse('24.500 MT').inKg, equals(24500));
      expect(WeightMt.parse('1,200.50').inKg, equals(1200500));
      expect(WeightMt.parse('0.005').inKg, equals(5));
    });

    test('rejects negative weight values', () {
      expect(() => WeightMt.fromMt(-5), throwsArgumentError);
      expect(() => WeightMt.parse('-10 MT'), throwsFormatException);
    });

    test('subtraction throws if result is negative', () {
      final a = WeightMt.fromMt(10);
      final b = WeightMt.fromMt(15);

      expect(() => a - b, throwsArgumentError);
      expect((b - a).inMt, equals(5.0));
    });

    test('differenceInKg calculates shortages correctly', () {
      final purchased = WeightMt.fromMt(30.000);
      final delivered = WeightMt.fromMt(29.800);

      // Shortage is 200 kg = 0.2 MT
      expect(purchased.differenceInKg(delivered), equals(200));
      expect(purchased.differenceInMt(delivered), equals(0.2));
    });

    test('distinct weight types cannot be conflated', () {
      const pw = PurchasedWeight(WeightMt.fromKg(25000));
      const sw = SoldWeight(WeightMt.fromKg(25000));
      const dw = DeliveredWeight(WeightMt.fromKg(24800));

      // Type system verifies distinct types
      expect(pw.runtimeType, isNot(equals(sw.runtimeType)));
      expect(sw.runtimeType, isNot(equals(dw.runtimeType)));
      expect(pw.value.inMt, equals(25.0));
      expect(dw.value.inMt, equals(24.8));
    });
  });

  group('RatePerMt and Rate × MT deterministic calculation', () {
    test('rate cannot be negative', () {
      expect(() => RatePerMt.fromRupees(-100), throwsArgumentError);
      expect(() => RatePerMt.parse('-500 / MT'), throwsFormatException);
    });

    test('calculates exact total with zero floating-point drift', () {
      // 25.500 MT at Rs 35,000.00 per MT = Rs 892,500.00
      final weight = WeightMt.fromMt(25.500);
      final rate = RatePerMt.fromRupees(35000.00);

      final total = rate.calculateTotal(weight);
      expect(total.inRupees, equals(892500.00));
      expect(total.paisa, equals(89250000));
    });

    test('rate calculation performs half-up rounding accurately', () {
      // 12.345 MT at Rs 17,891.23 per MT
      // 12345 kg * 1789123 paisa / 1000 = 22,086,723.435 paisa -> rounds to 22,086,723 paisa
      final weight = WeightMt.fromMt(12.345);
      final rate = RatePerMt.fromRupees(17891.23);

      final total = rate.calculateTotal(weight);
      expect(total.paisa, equals(22086723));
      expect(total.inRupees, equals(220867.23));
    });

    test('zero weight or zero rate returns zero amount', () {
      final rate = RatePerMt.fromRupees(35000);
      expect(
        rate.calculateTotal(const WeightMt.zero()),
        equals(const PkrAmount.zero()),
      );
      expect(
        const RatePerMt.zero().calculateTotal(WeightMt.fromMt(10)),
        equals(const PkrAmount.zero()),
      );
    });
  });

  group('BusinessDate and distinct dates', () {
    test('creates and parses ISO dates YYYY-MM-DD', () {
      final date = BusinessDate.parse('2026-10-27');
      expect(date.year, equals(2026));
      expect(date.month, equals(10));
      expect(date.day, equals(27));
      expect(date.toIsoDate(), equals('2026-10-27'));
      expect(date.formatHuman(), equals('27 Oct 2026'));
    });

    test('date comparison works accurately', () {
      final d1 = BusinessDate.parse('2026-10-20');
      final d2 = BusinessDate.parse('2026-10-27');

      expect(d1 < d2, isTrue);
      expect(d1.isBefore(d2), isTrue);
      expect(d2.isAfter(d1), isTrue);
      expect(d1 == BusinessDate(2026, 10, 20), isTrue);
    });

    test('distinct date types cannot be conflated', () {
      final purchaseDate = PurchaseDate(BusinessDate.parse('2026-10-25'));
      final saleDate = SaleDate(BusinessDate.parse('2026-10-27'));
      final deliveryDate = DeliveryDate(BusinessDate.parse('2026-10-28'));

      expect(purchaseDate.runtimeType, isNot(equals(saleDate.runtimeType)));
      expect(saleDate.runtimeType, isNot(equals(deliveryDate.runtimeType)));
      expect(purchaseDate.value.toIsoDate(), equals('2026-10-25'));
      expect(saleDate.value.toIsoDate(), equals('2026-10-27'));
    });
  });
}
