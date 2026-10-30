import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';

/// Immutable calculation result for purchase draft calculation (CT-032).
@immutable
class PurchaseCalculationResult {
  const PurchaseCalculationResult({
    required this.weight,
    required this.rate,
    required this.totalAmount,
  });

  /// Validated purchased weight in MT.
  final WeightMt weight;

  /// Validated purchase rate in PKR/MT.
  final RatePerMt rate;

  /// Exact deterministic financial total amount.
  final PkrAmount totalAmount;

  String get formattedWeight => weight.format();
  String get formattedRate => rate.format();
  String get formattedTotal => totalAmount.formatPkr();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PurchaseCalculationResult &&
          runtimeType == other.runtimeType &&
          weight == other.weight &&
          rate == other.rate &&
          totalAmount == other.totalAmount;

  @override
  int get hashCode => Object.hash(weight, rate, totalAmount);

  @override
  String toString() =>
      'PurchaseCalculationResult(weight: $formattedWeight, rate: $formattedRate, total: $formattedTotal)';
}

/// Domain service responsible for purchase validation and deterministic total calculation (CT-032).
///
/// Invariants:
/// - Exact deterministic totals: `totalPaisa = roundOnce((weightKg * paisaPerMt) / 1000)`.
/// - Non-positive (zero or negative) weights rejected.
/// - Non-positive (zero or negative) rates rejected.
/// - Non-numeric or malformed strings rejected with clear descriptive errors.
class PurchaseCalculationService {
  const PurchaseCalculationService();

  /// Validates and parses a raw weight string into a positive [WeightMt].
  WeightMt validateWeight(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      throw const ValidationFailure(message: 'Purchased weight is required.');
    }
    final cleaned = raw
        .replaceAll('MT', '')
        .replaceAll('mt', '')
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .trim();
    final numVal = double.tryParse(cleaned);
    if (numVal != null && numVal <= 0) {
      throw const ValidationFailure(
        message: 'Purchased weight must be greater than zero.',
      );
    }
    final weight = WeightMt.tryParse(raw);
    if (weight == null || !weight.isPositive) {
      throw ValidationFailure(
        message:
            'Invalid weight format: "$raw". Must be a valid numeric quantity in Metric Tons.',
      );
    }
    return weight;
  }

  /// Validates and parses a raw rate string into a positive [RatePerMt].
  RatePerMt validateRate(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      throw const ValidationFailure(message: 'Purchase rate is required.');
    }
    final cleaned = raw
        .replaceAll('Rs', '')
        .replaceAll('PKR', '')
        .replaceAll('/MT', '')
        .replaceAll('/mt', '')
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .trim();
    final numVal = double.tryParse(cleaned);
    if (numVal != null && numVal <= 0) {
      throw const ValidationFailure(
        message: 'Purchase rate must be greater than zero.',
      );
    }
    final rate = RatePerMt.tryParse(raw);
    if (rate == null || !rate.isPositive) {
      throw ValidationFailure(
        message:
            'Invalid rate format: "$raw". Must be a valid numeric rate in PKR per MT.',
      );
    }
    return rate;
  }

  /// Computes the exact deterministic purchase total from raw input strings.
  PurchaseCalculationResult calculateFromStrings({
    required String? weightInput,
    required String? rateInput,
  }) {
    final weight = validateWeight(weightInput);
    final rate = validateRate(rateInput);
    return calculate(weight: weight, rate: rate);
  }

  /// Tries to compute total from raw input strings, returning null if invalid or incomplete.
  PurchaseCalculationResult? tryCalculate({
    required String? weightInput,
    required String? rateInput,
  }) {
    try {
      if (weightInput == null || rateInput == null) return null;
      final weight = WeightMt.tryParse(weightInput);
      final rate = RatePerMt.tryParse(rateInput);
      if (weight == null ||
          rate == null ||
          !weight.isPositive ||
          !rate.isPositive) {
        return null;
      }
      return calculate(weight: weight, rate: rate);
    } catch (_) {
      return null;
    }
  }

  /// Computes exact deterministic purchase total from typed objects using [RatePerMt.calculateTotal].
  PurchaseCalculationResult calculate({
    required WeightMt weight,
    required RatePerMt rate,
  }) {
    if (!weight.isPositive) {
      throw const ValidationFailure(
        message: 'Purchased weight must be greater than zero.',
      );
    }
    if (!rate.isPositive) {
      throw const ValidationFailure(
        message: 'Purchase rate must be greater than zero.',
      );
    }

    final totalAmount = rate.calculateTotal(weight);
    return PurchaseCalculationResult(
      weight: weight,
      rate: rate,
      totalAmount: totalAmount,
    );
  }
}
