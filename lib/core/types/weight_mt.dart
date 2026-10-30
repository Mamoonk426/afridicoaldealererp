import 'package:flutter/foundation.dart';

/// An immutable, precision-safe representation of Coal Weight in Metric Tons (MT).
///
/// Avoids floating-point rounding errors by storing the weight in kilograms (kg),
/// where 1 MT = 1,000 kg (providing exactly 3 decimal places of precision).
///
/// Corresponds to NUMERIC(14,3) in PostgreSQL / SQLite.
@immutable
class WeightMt implements Comparable<WeightMt> {
  const WeightMt.fromKg(this.inKg)
    : assert(inKg >= 0, 'Coal weight must be non-negative.');

  const WeightMt.zero() : inKg = 0;

  /// Creates a [WeightMt] from a metric ton value with half-up rounding to nearest kg.
  factory WeightMt.fromMt(num mt) {
    if (mt < 0) {
      throw ArgumentError.value(mt, 'mt', 'Coal weight cannot be negative.');
    }
    final kg = (mt * 1000).round();
    return WeightMt.fromKg(kg);
  }

  /// Parses a string representation of weight in MT.
  /// Accepts formats like "24.5", "24.500", "24.500 MT".
  factory WeightMt.parse(String raw) {
    var cleaned = raw
        .replaceAll('MT', '')
        .replaceAll('mt', '')
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .trim();

    if (cleaned.isEmpty) {
      throw const FormatException('Weight string cannot be empty');
    }

    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed < 0) {
      throw FormatException('Invalid or negative coal weight format: "$raw"');
    }

    return WeightMt.fromMt(parsed);
  }

  /// Tries to parse a string, returning null if invalid.
  static WeightMt? tryParse(String? raw) {
    if (raw == null) return null;
    try {
      return WeightMt.parse(raw);
    } catch (_) {
      return null;
    }
  }

  /// Weight in integer kilograms (1 MT = 1,000 kg).
  final int inKg;

  /// Weight in decimal Metric Tons.
  double get inMt => inKg / 1000.0;

  bool get isZero => inKg == 0;
  bool get isPositive => inKg > 0;

  WeightMt operator +(WeightMt other) => WeightMt.fromKg(inKg + other.inKg);

  /// Subtracts another weight. Throws [ArgumentError] if result would be negative.
  WeightMt operator -(WeightMt other) {
    if (inKg < other.inKg) {
      throw ArgumentError(
        'Cannot subtract ${other.format()} from ${format()}: resulting weight would be negative.',
      );
    }
    return WeightMt.fromKg(inKg - other.inKg);
  }

  /// Returns the difference in kilograms between two weights (can be negative, e.g. for shortage analysis).
  int differenceInKg(WeightMt other) => inKg - other.inKg;

  /// Returns the difference in MT between two weights.
  double differenceInMt(WeightMt other) => differenceInKg(other) / 1000.0;

  @override
  int compareTo(WeightMt other) => inKg.compareTo(other.inKg);

  bool operator <(WeightMt other) => inKg < other.inKg;
  bool operator <=(WeightMt other) => inKg <= other.inKg;
  bool operator >(WeightMt other) => inKg > other.inKg;
  bool operator >=(WeightMt other) => inKg >= other.inKg;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is WeightMt && other.inKg == inKg);

  @override
  int get hashCode => inKg.hashCode;

  /// Formats the weight with 3 decimal places and optional 'MT' unit.
  /// Example: "24.500 MT" or "24.500"
  String format({bool includeUnit = true}) {
    final whole = inKg ~/ 1000;
    final fraction = inKg % 1000;

    final wholeStr = _formatWithCommas(whole);
    final fractionStr = fraction.toString().padLeft(3, '0');
    final formatted = '$wholeStr.$fractionStr';

    return includeUnit ? '$formatted MT' : formatted;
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

  /// Alias for [format].
  String formatMt({bool includeUnit = true}) =>
      format(includeUnit: includeUnit);

  @override
  String toString() => format();
}

/// Strongly-typed wrapper for purchased coal quantity.
/// Cannot be accidentally passed where [SoldWeight] or [DeliveredWeight] is expected.
@immutable
class PurchasedWeight {
  const PurchasedWeight(this.value);
  final WeightMt value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PurchasedWeight && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'PurchasedWeight(${value.format()})';
}

/// Strongly-typed wrapper for finalized sold coal quantity.
/// Cannot be accidentally passed where [PurchasedWeight] or [DeliveredWeight] is expected.
@immutable
class SoldWeight {
  const SoldWeight(this.value);
  final WeightMt value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is SoldWeight && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'SoldWeight(${value.format()})';
}

/// Strongly-typed wrapper for verified delivered/weighbridge coal quantity.
/// Cannot be accidentally passed where [PurchasedWeight] or [SoldWeight] is expected.
@immutable
class DeliveredWeight {
  const DeliveredWeight(this.value);
  final WeightMt value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeliveredWeight && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'DeliveredWeight(${value.format()})';
}
