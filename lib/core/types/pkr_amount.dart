import 'package:flutter/foundation.dart';

/// An immutable, precision-safe representation of Pakistani Rupees (PKR).
///
/// Avoids IEEE 754 floating-point inaccuracies by storing the amount in minor
/// units (paisa), where 1 PKR = 100 paisa.
///
/// Corresponds to NUMERIC(18,2) in PostgreSQL / SQLite.
@immutable
class PkrAmount implements Comparable<PkrAmount> {
  const PkrAmount.fromPaisa(this.paisa);

  const PkrAmount.zero() : paisa = 0;

  /// Creates a [PkrAmount] from a rupee value, rounding once half-up to the nearest paisa.
  factory PkrAmount.fromRupees(num rupees) {
    final paisa = (rupees * 100).round();
    return PkrAmount.fromPaisa(paisa);
  }

  /// Parses a string representation of an amount in PKR.
  /// Accepts formats like "125000", "125000.50", "Rs 125,000.00", "-500.25".
  factory PkrAmount.parse(String raw) {
    var cleaned = raw
        .replaceAll('Rs', '')
        .replaceAll('PKR', '')
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .trim();

    if (cleaned.isEmpty) {
      throw const FormatException('Amount string cannot be empty');
    }

    // Support accounting parenthesis for negative numbers: "(100.50)" -> "-100.50"
    if (cleaned.startsWith('(') && cleaned.endsWith(')')) {
      cleaned = '-${cleaned.substring(1, cleaned.length - 1)}';
    }

    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) {
      throw FormatException('Invalid monetary format: "$raw"');
    }

    return PkrAmount.fromRupees(parsed);
  }

  /// Tries to parse a string, returning null if invalid.
  static PkrAmount? tryParse(String? raw) {
    if (raw == null) return null;
    try {
      return PkrAmount.parse(raw);
    } catch (_) {
      return null;
    }
  }

  /// Amount in integer minor units (1 PKR = 100 paisa).
  final int paisa;

  /// Amount expressed in whole rupees as a double.
  double get inRupees => paisa / 100.0;

  bool get isZero => paisa == 0;
  bool get isPositive => paisa > 0;
  bool get isNegative => paisa < 0;

  PkrAmount operator +(PkrAmount other) =>
      PkrAmount.fromPaisa(paisa + other.paisa);
  PkrAmount operator -(PkrAmount other) =>
      PkrAmount.fromPaisa(paisa - other.paisa);
  PkrAmount operator -() => PkrAmount.fromPaisa(-paisa);

  /// Scales amount by a numeric factor with half-up rounding.
  PkrAmount operator *(num factor) {
    final scaled = (paisa * factor).round();
    return PkrAmount.fromPaisa(scaled);
  }

  PkrAmount abs() => isNegative ? -this : this;

  @override
  int compareTo(PkrAmount other) => paisa.compareTo(other.paisa);

  bool operator <(PkrAmount other) => paisa < other.paisa;
  bool operator <=(PkrAmount other) => paisa <= other.paisa;
  bool operator >(PkrAmount other) => paisa > other.paisa;
  bool operator >=(PkrAmount other) => paisa >= other.paisa;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is PkrAmount && other.paisa == paisa);

  @override
  int get hashCode => paisa.hashCode;

  /// Formats the amount with optional 'Rs' prefix, commas, and 2 decimal places.
  /// Example: "Rs 1,250,000.00" or "-Rs 500.50"
  String format({
    bool includeSymbol = true,
    bool useParenthesesForNegative = false,
  }) {
    final isNeg = isNegative;
    final absPaisa = paisa.abs();
    final whole = absPaisa ~/ 100;
    final fraction = absPaisa % 100;

    final wholeStr = _formatWithCommas(whole);
    final fractionStr = fraction.toString().padLeft(2, '0');
    final formattedValue = '$wholeStr.$fractionStr';

    final symbol = includeSymbol ? 'Rs ' : '';

    if (isNeg) {
      if (useParenthesesForNegative) {
        return '($symbol$formattedValue)';
      }
      return '-$symbol$formattedValue';
    }

    return '$symbol$formattedValue';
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

  /// Alias for [format] with default settings.
  String formatPkr() => format();

  /// Subtracts [other] amount, returning the difference.
  PkrAmount subtract(PkrAmount other) => this - other;

  @override
  String toString() => format();
}
