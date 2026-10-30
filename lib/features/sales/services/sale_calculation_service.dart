import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';

/// Immutable calculation result for sale finalization calculation (CT-036).
@immutable
class SaleCalculationResult {
  const SaleCalculationResult({
    required this.soldWeight,
    required this.rate,
    required this.totalAmount,
    this.purchasedWeight,
  });

  /// Validated sold weight in MT.
  final WeightMt soldWeight;

  /// Validated sale rate in PKR/MT.
  final RatePerMt rate;

  /// Exact deterministic financial total billable amount.
  final PkrAmount totalAmount;

  /// Optional purchased weight for shortage/variance calculation.
  final WeightMt? purchasedWeight;

  /// Difference in kg between sold and purchased weight (sold - purchased).
  /// Negative means a weighbridge shortage occurred.
  int? get weightVarianceKg =>
      purchasedWeight != null ? soldWeight.inKg - purchasedWeight!.inKg : null;

  /// Whether a shortage occurred on delivery/sale.
  bool get hasShortage => weightVarianceKg != null && weightVarianceKg! < 0;

  /// Absolute shortage amount in kg.
  int get shortageKg => hasShortage ? -weightVarianceKg! : 0;

  /// Absolute shortage amount in MT.
  double get shortageMt => shortageKg / 1000.0;

  String get formattedSoldWeight => soldWeight.format();
  String get formattedRate => rate.format();
  String get formattedTotal => totalAmount.format();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SaleCalculationResult &&
          runtimeType == other.runtimeType &&
          soldWeight == other.soldWeight &&
          rate == other.rate &&
          totalAmount == other.totalAmount &&
          purchasedWeight == other.purchasedWeight;

  @override
  int get hashCode =>
      Object.hash(soldWeight, rate, totalAmount, purchasedWeight);

  @override
  String toString() =>
      'SaleCalculationResult(soldWeight: $formattedSoldWeight, rate: $formattedRate, total: $formattedTotal)';
}

/// Domain service responsible for sale validation and calculation (CT-036).
///
/// Invariants:
/// - Exact deterministic totals: integer half-up arithmetic via [RatePerMt.calculateTotal].
/// - Purchased MT never automatically becomes sold MT (requires explicit sold input).
/// - Non-positive weights or rates are rejected.
/// - Customer and Mine No. are strictly required before finalization.
class SaleCalculationService {
  const SaleCalculationService();

  /// Validates and parses a raw sold weight string into a positive [WeightMt].
  WeightMt validateSoldWeight(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      throw const ValidationFailure(message: 'Sold weight is required.');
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
        message: 'Sold weight must be greater than zero.',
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

  /// Validates and parses a raw sale rate string into a positive [RatePerMt].
  RatePerMt validateSaleRate(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      throw const ValidationFailure(message: 'Sale rate is required.');
    }
    final cleaned = raw
        .replaceAll('Rs', '')
        .replaceAll('PKR', '')
        .replaceAll('MT', '')
        .replaceAll('mt', '')
        .replaceAll('/', '')
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .trim();
    final numVal = double.tryParse(cleaned);
    if (numVal != null && numVal <= 0) {
      throw const ValidationFailure(
        message: 'Sale rate must be greater than zero.',
      );
    }
    final rate = RatePerMt.tryParse(cleaned) ?? RatePerMt.tryParse(raw);
    if (rate == null || !rate.isPositive) {
      throw ValidationFailure(
        message:
            'Invalid rate format: "$raw". Must be a valid positive rate in PKR/MT.',
      );
    }
    return rate;
  }

  /// Validates Mine No.
  String validateMineNo(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      throw const ValidationFailure(message: 'Mine No. is required.');
    }
    return raw.trim();
  }

  /// Computes the exact billable sale total deterministically.
  SaleCalculationResult calculate({
    required WeightMt soldWeight,
    required RatePerMt rate,
    WeightMt? purchasedWeight,
  }) {
    if (!soldWeight.isPositive) {
      throw const ValidationFailure(
        message: 'Sold weight must be greater than zero.',
      );
    }
    if (!rate.isPositive) {
      throw const ValidationFailure(
        message: 'Sale rate must be greater than zero.',
      );
    }

    final total = rate.calculateTotal(soldWeight);
    return SaleCalculationResult(
      soldWeight: soldWeight,
      rate: rate,
      totalAmount: total,
      purchasedWeight: purchasedWeight,
    );
  }

  /// Safely attempts to compute calculation preview from raw text inputs.
  SaleCalculationResult? tryCalculate({
    required String? rawSoldWeight,
    required String? rawSaleRate,
    WeightMt? purchasedWeight,
  }) {
    try {
      if (rawSoldWeight == null || rawSaleRate == null) return null;
      final weight = validateSoldWeight(rawSoldWeight);
      final rate = validateSaleRate(rawSaleRate);
      return calculate(
        soldWeight: weight,
        rate: rate,
        purchasedWeight: purchasedWeight,
      );
    } catch (_) {
      return null;
    }
  }
}
