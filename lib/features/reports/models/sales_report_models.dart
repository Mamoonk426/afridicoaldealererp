import '../../../core/accounting/projections_models.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';

/// Filter criteria for the Sales Report (CT-069 / Screen 33).
///
/// Invariants (PRD-REP-01, DT-02, CT-069 Acceptance):
/// - Scoped strictly by `sale_date` (never purchase date or voucher creation date).
/// - Includes ONLY completed deals with finalized sales (strictly NO pending sales).
/// - Filters by customer party, collection status, profitability, or text search.
/// - Value equality implemented for safe Riverpod family provider reactivity.
class SalesReportFilter {
  const SalesReportFilter({
    this.fromDate,
    this.toDate,
    this.customerPartyId,
    this.collectionStatus,
    this.profitableOnly = false,
    this.searchQuery,
  });

  final BusinessDate? fromDate;
  final BusinessDate? toDate;
  final PartyId? customerPartyId;
  final DealPaymentStatus? collectionStatus;
  final bool profitableOnly;
  final String? searchQuery;

  SalesReportFilter copyWith({
    BusinessDate? fromDate,
    BusinessDate? toDate,
    bool clearDates = false,
    PartyId? customerPartyId,
    bool clearCustomer = false,
    DealPaymentStatus? collectionStatus,
    bool clearCollectionStatus = false,
    bool? profitableOnly,
    String? searchQuery,
  }) {
    return SalesReportFilter(
      fromDate: clearDates ? null : (fromDate ?? this.fromDate),
      toDate: clearDates ? null : (toDate ?? this.toDate),
      customerPartyId: clearCustomer
          ? null
          : (customerPartyId ?? this.customerPartyId),
      collectionStatus: clearCollectionStatus
          ? null
          : (collectionStatus ?? this.collectionStatus),
      profitableOnly: profitableOnly ?? this.profitableOnly,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SalesReportFilter &&
          runtimeType == other.runtimeType &&
          fromDate == other.fromDate &&
          toDate == other.toDate &&
          customerPartyId == other.customerPartyId &&
          collectionStatus == other.collectionStatus &&
          profitableOnly == other.profitableOnly &&
          searchQuery == other.searchQuery;

  @override
  int get hashCode => Object.hash(
    fromDate,
    toDate,
    customerPartyId,
    collectionStatus,
    profitableOnly,
    searchQuery,
  );
}

/// Itemized record of a single finalized coal sale (CT-069).
///
/// Invariants:
/// - Represents one completed finalized sale with one customer (DL-06 / CT-037).
/// - Scoped by actual `sale_date`.
/// - Strictly NO fabricated sold weight (actual confirmed billable sold weight).
/// - Landed COGS includes purchase cost plus direct landed costs (CT-051 / CT-065).
/// - Customer collection status is derived SOLELY from explicitly linked unreversed vouchers (CT-046 / FN-05).
class SalesReportItem {
  const SalesReportItem({
    required this.dealId,
    required this.dealNumber,
    required this.saleDate,
    required this.purchaseDate,
    required this.customerPartyId,
    required this.customerName,
    required this.supplierName,
    required this.soldWeight,
    required this.purchasedWeight,
    required this.saleRate,
    required this.revenue,
    required this.purchaseCost,
    this.directExpenses = const PkrAmount.zero(),
    this.truckPlate,
    this.driverName,
    this.driverPhone,
    this.mineNo,
    this.customerCollectedAmount = const PkrAmount.zero(),
    this.customerCollectionStatus = DealPaymentStatus.unpaid,
  });

  final DealId dealId;
  final String dealNumber;
  final BusinessDate saleDate;
  final BusinessDate purchaseDate;
  final PartyId customerPartyId;
  final String customerName;
  final String supplierName;

  final WeightMt soldWeight;
  final WeightMt purchasedWeight;
  final RatePerMt saleRate;
  final PkrAmount revenue;

  // Landed Cost Basis (Purchase Cost + Direct Expenses)
  final PkrAmount purchaseCost;
  final PkrAmount directExpenses;

  final String? truckPlate;
  final String? driverName;
  final String? driverPhone;
  final String? mineNo;

  // Customer Collection (CT-046 / FN-05) - strictly from linked unreversed receipts
  final PkrAmount customerCollectedAmount;
  final DealPaymentStatus customerCollectionStatus;

  /// Landed COGS = purchase cost + direct expenses capitalized to deal.
  PkrAmount get landedCogs => purchaseCost + directExpenses;

  /// Gross Profit = Revenue - Landed COGS.
  PkrAmount get grossProfit =>
      DealProfitabilityProjection.calculateTradingProfit(
        revenue: revenue,
        purchaseCost: purchaseCost,
        directExpenses: directExpenses,
      );

  /// Gross Margin Percentage = Gross Profit / Revenue * 100.
  double get grossMarginPercent {
    if (revenue.isZero || revenue.paisa <= 0) return 0.0;
    return (grossProfit.paisa / revenue.paisa) * 100.0;
  }

  /// Whether the sale is profitable (Revenue >= Landed COGS).
  bool get isProfitable => !grossProfit.isNegative;

  /// Remaining unpaid receivable from customer on this specific deal.
  PkrAmount get customerRemainingReceivable =>
      (revenue - customerCollectedAmount).isNegative
      ? const PkrAmount.zero()
      : (revenue - customerCollectedAmount);

  /// Weight variance between initial purchased loading weight and billable sold weight.
  int get weightVarianceKg => soldWeight.inKg - purchasedWeight.inKg;
}

/// Aggregate KPI summary metrics for the filtered Sales Report (CT-069).
class SalesReportSummary {
  const SalesReportSummary({
    required this.totalSalesCount,
    required this.totalSoldWeight,
    required this.totalRevenue,
    required this.totalLandedCogs,
    required this.totalGrossProfit,
    required this.totalCustomerCollected,
    required this.totalCustomerReceivable,
    required this.paidCount,
    required this.partialCount,
    required this.unpaidCount,
    required this.profitableDealsCount,
    required this.lossDealsCount,
  });

  final int totalSalesCount;
  final WeightMt totalSoldWeight;
  final PkrAmount totalRevenue;
  final PkrAmount totalLandedCogs;
  final PkrAmount totalGrossProfit;
  final PkrAmount totalCustomerCollected;
  final PkrAmount totalCustomerReceivable;

  final int paidCount;
  final int partialCount;
  final int unpaidCount;
  final int profitableDealsCount;
  final int lossDealsCount;

  /// Overall gross margin percentage across all filtered sales.
  double get overallGrossMarginPercent {
    if (totalRevenue.isZero || totalRevenue.paisa <= 0) return 0.0;
    return (totalGrossProfit.paisa / totalRevenue.paisa) * 100.0;
  }

  /// Weighted average selling rate per MT across all filtered sales.
  RatePerMt get averageSellingRate {
    if (totalSoldWeight.inKg <= 0 || totalRevenue.paisa <= 0) {
      return const RatePerMt.zero();
    }
    // rate = total revenue in paisa * 1000 / weight in kg
    final ratePaisa = (totalRevenue.paisa * 1000 / totalSoldWeight.inKg)
        .round();
    return RatePerMt.fromPaisa(ratePaisa);
  }

  factory SalesReportSummary.fromItems(List<SalesReportItem> items) {
    int totalCount = items.length;
    int paidCount = 0;
    int partialCount = 0;
    int unpaidCount = 0;
    int profitableCount = 0;
    int lossCount = 0;

    int totalWeightKg = 0;
    int totalRevenuePaisa = 0;
    int totalLandedCogsPaisa = 0;
    int totalGrossProfitPaisa = 0;
    int totalCollectedPaisa = 0;
    int totalReceivablePaisa = 0;

    for (final item in items) {
      if (item.isProfitable) {
        profitableCount++;
      } else {
        lossCount++;
      }

      switch (item.customerCollectionStatus) {
        case DealPaymentStatus.paid:
          paidCount++;
          break;
        case DealPaymentStatus.partial:
          partialCount++;
          break;
        case DealPaymentStatus.unpaid:
          unpaidCount++;
          break;
      }

      totalWeightKg += item.soldWeight.inKg;
      totalRevenuePaisa += item.revenue.paisa;
      totalLandedCogsPaisa += item.landedCogs.paisa;
      totalGrossProfitPaisa += item.grossProfit.paisa;
      totalCollectedPaisa += item.customerCollectedAmount.paisa;
      totalReceivablePaisa += item.customerRemainingReceivable.paisa;
    }

    return SalesReportSummary(
      totalSalesCount: totalCount,
      totalSoldWeight: WeightMt.fromKg(totalWeightKg),
      totalRevenue: PkrAmount.fromPaisa(totalRevenuePaisa),
      totalLandedCogs: PkrAmount.fromPaisa(totalLandedCogsPaisa),
      totalGrossProfit: PkrAmount.fromPaisa(totalGrossProfitPaisa),
      totalCustomerCollected: PkrAmount.fromPaisa(totalCollectedPaisa),
      totalCustomerReceivable: PkrAmount.fromPaisa(totalReceivablePaisa),
      paidCount: paidCount,
      partialCount: partialCount,
      unpaidCount: unpaidCount,
      profitableDealsCount: profitableCount,
      lossDealsCount: lossCount,
    );
  }
}
