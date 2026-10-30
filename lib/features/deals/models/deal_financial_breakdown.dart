import 'package:flutter/foundation.dart';

import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';
import 'deal_aggregate.dart';
import 'deal_status.dart';

/// Financial breakdown analysis for a coal deal (CT-039).
///
/// Invariants:
/// - strictly NO fabricated revenue or profit for unsold/pending deals (DL-06 / CT-035).
/// - Exact half-up integer math via [PkrAmount].
/// - Delivery shortage derived strictly from actual recorded sold MT vs purchased MT.
@immutable
class DealFinancialBreakdown {
  const DealFinancialBreakdown({
    required this.status,
    required this.purchaseCost,
    required this.purchasedWeight,
    required this.purchaseRate,
    this.saleRevenue,
    this.soldWeight,
    this.saleRate,
    this.grossProfit,
    this.grossProfitMarginPercent,
    this.weightVarianceKg,
    this.hasShortage = false,
    this.shortageMt = 0.0,
  });

  final DealStatus status;

  // Purchase side
  final PkrAmount purchaseCost;
  final WeightMt purchasedWeight;
  final RatePerMt purchaseRate;

  // Sale side (null if pending or draft)
  final PkrAmount? saleRevenue;
  final WeightMt? soldWeight;
  final RatePerMt? saleRate;

  // Profitability (null if pending or draft)
  final PkrAmount? grossProfit;
  final double? grossProfitMarginPercent;

  // Delivery shortage
  final int? weightVarianceKg;
  final bool hasShortage;
  final double shortageMt;

  bool get hasFinalizedSale => saleRevenue != null && soldWeight != null;

  factory DealFinancialBreakdown.fromAggregate(DealAggregate aggregate) {
    final purchase = aggregate.purchase;
    final sale = aggregate.sale;

    final purchasedWeight = purchase?.purchasedWeight ?? WeightMt.fromKg(0);
    final purchaseCost = purchase?.totalAmount ?? const PkrAmount.zero();
    final purchaseRate = purchase != null
        ? RatePerMt.fromPaisa(purchase.ratePaisaPerMt)
        : RatePerMt.fromPaisa(0);

    // If sale is unfinalized or absent, return purchase-only breakdown (no fabricated profit)
    if (sale == null || !sale.isFinalized) {
      return DealFinancialBreakdown(
        status: aggregate.deal.status,
        purchaseCost: purchaseCost,
        purchasedWeight: purchasedWeight,
        purchaseRate: purchaseRate,
        saleRevenue: null,
        soldWeight: null,
        saleRate: null,
        grossProfit: null,
        grossProfitMarginPercent: null,
        weightVarianceKg: null,
        hasShortage: false,
        shortageMt: 0.0,
      );
    }

    final soldWeight = sale.soldWeight;
    final saleRevenue = sale.totalAmount;
    final saleRate = RatePerMt.fromPaisa(sale.ratePaisaPerMt);

    final profitPaisa = saleRevenue.paisa - purchaseCost.paisa;
    final grossProfit = PkrAmount.fromPaisa(profitPaisa);
    final marginPercent = saleRevenue.paisa > 0
        ? (profitPaisa / saleRevenue.paisa) * 100.0
        : 0.0;

    final varianceKg = soldWeight.inKg - purchasedWeight.inKg;
    final hasShortage = varianceKg < 0;
    final shortageMt = hasShortage ? (-varianceKg / 1000.0) : 0.0;

    return DealFinancialBreakdown(
      status: aggregate.deal.status,
      purchaseCost: purchaseCost,
      purchasedWeight: purchasedWeight,
      purchaseRate: purchaseRate,
      saleRevenue: saleRevenue,
      soldWeight: soldWeight,
      saleRate: saleRate,
      grossProfit: grossProfit,
      grossProfitMarginPercent: marginPercent,
      weightVarianceKg: varianceKg,
      hasShortage: hasShortage,
      shortageMt: shortageMt,
    );
  }
}
