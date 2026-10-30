import 'package:flutter/foundation.dart';

import 'pkr_amount.dart';
import 'weight_mt.dart';

/// An immutable, precision-safe representation of Coal Price Rate per Metric Ton (PKR/MT).
///
/// Avoids floating-point drift by storing the rate in paisa per MT.
/// Corresponds to NUMERIC(18,2) in PostgreSQL / SQLite.
@immutable
class RatePerMt implements Comparable<RatePerMt> {
  const RatePerMt.fromPaisa(this.paisaPerMt)
    : assert(paisaPerMt >= 0, 'Coal rate per MT must be non-negative.');

  const RatePerMt.zero() : paisaPerMt = 0;

  /// Creates a [RatePerMt] from a rupee value, rounding once half-up to nearest paisa.
  factory RatePerMt.fromRupees(num rupees) {
    if (rupees < 0) {
      throw ArgumentError.value(
        rupees,
        'rupees',
        'Coal rate per MT cannot be negative.',
      );
    }
    final paisa = (rupees * 100).round();
    return RatePerMt.fromPaisa(paisa);
  }

  /// Parses a string representation of rate per MT.
  /// Accepts formats like "35000", "35000.00", "Rs 35,000 / MT".
  factory RatePerMt.parse(String raw) {
    var cleaned = raw
        .replaceAll('Rs', '')
        .replaceAll('PKR', '')
        .replaceAll('MT', '')
        .replaceAll('mt', '')
        .replaceAll('/', '')
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .trim();

    if (cleaned.isEmpty) {
      throw const FormatException('Rate string cannot be empty');
    }

    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed < 0) {
      throw FormatException('Invalid or negative rate format: "$raw"');
    }

    return RatePerMt.fromRupees(parsed);
  }

  /// Tries to parse a string, returning null if invalid.
  static RatePerMt? tryParse(String? raw) {
    if (raw == null) return null;
    try {
      return RatePerMt.parse(raw);
    } catch (_) {
      return null;
    }
  }

  /// Rate in paisa per Metric Ton.
  final int paisaPerMt;

  /// Rate expressed in rupees per MT as a double.
  double get inRupees => paisaPerMt / 100.0;

  bool get isZero => paisaPerMt == 0;
  bool get isPositive => paisaPerMt > 0;

  /// Calculates the exact financial total amount for a given [WeightMt].
  ///
  /// Uses pure integer arithmetic with half-up rounding:
  /// `totalPaisa = roundOnce((weightInKg * paisaPerMt) / 1000)`
  ///
  /// Guarantees 100% deterministic results across client and PostgreSQL RPC without
  /// IEEE 754 binary floating-point drift.
  PkrAmount calculateTotal(WeightMt weight) {
    if (weight.isZero || isZero) {
      return const PkrAmount.zero();
    }

    // Multiply kg by paisaPerMt, then divide by 1000 kg/MT with half-up rounding
    final numerator = BigInt.from(weight.inKg) * BigInt.from(paisaPerMt);
    final divisor = BigInt.from(1000);
    final half = BigInt.from(500);

    final totalPaisa = ((numerator + half) ~/ divisor).toInt();
    return PkrAmount.fromPaisa(totalPaisa);
  }

  @override
  int compareTo(RatePerMt other) => paisaPerMt.compareTo(other.paisaPerMt);

  bool operator <(RatePerMt other) => paisaPerMt < other.paisaPerMt;
  bool operator <=(RatePerMt other) => paisaPerMt <= other.paisaPerMt;
  bool operator >(RatePerMt other) => paisaPerMt > other.paisaPerMt;
  bool operator >=(RatePerMt other) => paisaPerMt >= other.paisaPerMt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RatePerMt && other.paisaPerMt == paisaPerMt);

  @override
  int get hashCode => paisaPerMt.hashCode;

  /// Formats the rate per MT with optional 'Rs' prefix and '/MT' suffix.
  /// Example: "Rs 35,000.00 / MT"
  String format({bool includeSymbol = true, bool includeUnit = true}) {
    final whole = paisaPerMt ~/ 100;
    final fraction = paisaPerMt % 100;

    final wholeStr = _formatWithCommas(whole);
    final fractionStr = fraction.toString().padLeft(2, '0');
    final formatted = '$wholeStr.$fractionStr';

    final symbol = includeSymbol ? 'Rs ' : '';
    final unit = includeUnit ? ' / MT' : '';

    return '$symbol$formatted$unit';
  }

  static String _formatWithCommas(int number) {
    final str = number.toString();
    final buffer = StringBuffer();
    final length = str.length;

    for (var i = 0; i < length; i++) {
      if (i > 0 && (length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  @override
  String toString() => format();
}
