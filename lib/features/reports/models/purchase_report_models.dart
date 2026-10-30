import '../../../core/accounting/projections_models.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';

/// Filter criteria for the Purchase Report (CT-068 / Screen 32).
///
/// Invariants (PRD-REP-01, DT-02, CT-068 Acceptance):
/// - Scoped strictly by `purchase_date` (never sale date or voucher creation date).
/// - Filters by supplier party, deal status, supplier payment status, or text search.
/// - Value equality implemented for safe Riverpod family provider reactivity.
class PurchaseReportFilter {
  const PurchaseReportFilter({
    this.fromDate,
    this.toDate,
    this.supplierPartyId,
    this.dealStatus,
    this.paymentStatus,
    this.searchQuery,
  });

  final BusinessDate? fromDate;
  final BusinessDate? toDate;
  final PartyId? supplierPartyId;
  final String? dealStatus; // null/'all', 'pending_sale', 'completed'
  final DealPaymentStatus? paymentStatus;
  final String? searchQuery;

  PurchaseReportFilter copyWith({
    BusinessDate? fromDate,
    BusinessDate? toDate,
    bool clearDates = false,
    PartyId? supplierPartyId,
    bool clearSupplier = false,
    String? dealStatus,
    DealPaymentStatus? paymentStatus,
    bool clearPaymentStatus = false,
    String? searchQuery,
  }) {
    return PurchaseReportFilter(
      fromDate: clearDates ? null : (fromDate ?? this.fromDate),
      toDate: clearDates ? null : (toDate ?? this.toDate),
      supplierPartyId: clearSupplier
          ? null
          : (supplierPartyId ?? this.supplierPartyId),
      dealStatus: dealStatus ?? this.dealStatus,
      paymentStatus: clearPaymentStatus
          ? null
          : (paymentStatus ?? this.paymentStatus),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PurchaseReportFilter &&
          runtimeType == other.runtimeType &&
          fromDate == other.fromDate &&
          toDate == other.toDate &&
          supplierPartyId == other.supplierPartyId &&
          dealStatus == other.dealStatus &&
          paymentStatus == other.paymentStatus &&
          searchQuery == other.searchQuery;

  @override
  int get hashCode => Object.hash(
    fromDate,
    toDate,
    supplierPartyId,
    dealStatus,
    paymentStatus,
    searchQuery,
  );
}

/// Itemized record of a single committed coal purchase (CT-068).
///
/// Invariants:
/// - Represents one recorded purchase per deal (committed purchases only).
/// - Scoped by actual `purchase_date`.
/// - Supplier settlement status is derived SOLELY from explicitly linked unreversed vouchers (CT-046 / FN-04).
/// - No supplier payment inferred: unlinked vouchers leave the purchase Unpaid.
class PurchaseReportItem {
  const PurchaseReportItem({
    required this.dealId,
    required this.dealNumber,
    required this.dealStatus,
    required this.purchaseDate,
    required this.supplierPartyId,
    required this.supplierName,
    required this.loadingWeight,
    required this.purchaseRate,
    required this.purchaseCost,
    this.truckPlate,
    this.driverName,
    this.driverPhone,
    this.mineName,
    this.directExpenses = const PkrAmount.zero(),
    this.supplierPaidAmount = const PkrAmount.zero(),
    this.supplierPaymentStatus = DealPaymentStatus.unpaid,
    this.customerName,
    this.saleDate,
  });

  final DealId dealId;
  final String dealNumber;
  final String dealStatus; // 'pending_sale', 'completed'
  final BusinessDate purchaseDate;
  final PartyId supplierPartyId;
  final String supplierName;
  final WeightMt loadingWeight;
  final RatePerMt purchaseRate;
  final PkrAmount purchaseCost;

  final String? truckPlate;
  final String? driverName;
  final String? driverPhone;
  final String? mineName;

  // Direct Landed Costs (CT-051 / CT-065 freight, loading, unloading)
  final PkrAmount directExpenses;

  // Supplier Settlement (CT-046 / FN-04) - STRICTLY from explicitly linked vouchers
  final PkrAmount supplierPaidAmount;
  final DealPaymentStatus supplierPaymentStatus;

  // Customer reference if finalized
  final String? customerName;
  final BusinessDate? saleDate;

  /// Total landed cost basis = purchase cost + direct landed costs (freight, weighment, etc.).
  PkrAmount get totalLandedCost => purchaseCost + directExpenses;

  /// Remaining unpaid balance owed to supplier on this specific deal.
  PkrAmount get supplierRemainingPayable =>
      (purchaseCost - supplierPaidAmount).isNegative
      ? const PkrAmount.zero()
      : (purchaseCost - supplierPaidAmount);

  /// Whether the deal is still an unsold virtual inventory lot (pending sale).
  bool get isPendingSale => dealStatus == 'pending_sale';
}

/// Aggregate KPI summary metrics for the filtered Purchase Report (CT-068).
class PurchaseReportSummary {
  const PurchaseReportSummary({
    required this.totalPurchasesCount,
    required this.pendingSaleCount,
    required this.completedCount,
    required this.totalPurchasedWeight,
    required this.totalPurchaseCost,
    required this.totalDirectExpenses,
    required this.totalLandedCost,
    required this.totalSupplierPaid,
    required this.totalSupplierRemainingPayable,
    required this.paidCount,
    required this.partialCount,
    required this.unpaidCount,
  });

  final int totalPurchasesCount;
  final int pendingSaleCount;
  final int completedCount;

  final WeightMt totalPurchasedWeight;
  final PkrAmount totalPurchaseCost;
  final PkrAmount totalDirectExpenses;
  final PkrAmount totalLandedCost;
  final PkrAmount totalSupplierPaid;
  final PkrAmount totalSupplierRemainingPayable;

  final int paidCount;
  final int partialCount;
  final int unpaidCount;

  /// Weighted average purchase rate per MT across all filtered purchases.
  RatePerMt get averagePurchaseRate {
    if (totalPurchasedWeight.inKg <= 0 || totalPurchaseCost.paisa <= 0) {
      return const RatePerMt.zero();
    }
    // rate = total cost in paisa / (weight in kg / 1000) = total cost in paisa * 1000 / weight in kg
    final ratePaisa =
        (totalPurchaseCost.paisa * 1000 / totalPurchasedWeight.inKg).round();
    return RatePerMt.fromPaisa(ratePaisa);
  }

  factory PurchaseReportSummary.fromItems(List<PurchaseReportItem> items) {
    int totalCount = items.length;
    int pendingCount = 0;
    int completedCount = 0;
    int paidCount = 0;
    int partialCount = 0;
    int unpaidCount = 0;

    int totalWeightKg = 0;
    int totalCostPaisa = 0;
    int totalExpensesPaisa = 0;
    int totalPaidPaisa = 0;
    int totalRemainingPaisa = 0;

    for (final item in items) {
      if (item.isPendingSale) {
        pendingCount++;
      } else if (item.dealStatus == 'completed') {
        completedCount++;
      }

      switch (item.supplierPaymentStatus) {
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

      totalWeightKg += item.loadingWeight.inKg;
      totalCostPaisa += item.purchaseCost.paisa;
      totalExpensesPaisa += item.directExpenses.paisa;
      totalPaidPaisa += item.supplierPaidAmount.paisa;
      totalRemainingPaisa += item.supplierRemainingPayable.paisa;
    }

    final totalPurchaseCost = PkrAmount.fromPaisa(totalCostPaisa);
    final totalDirectExpenses = PkrAmount.fromPaisa(totalExpensesPaisa);
    final totalLandedCost = totalPurchaseCost + totalDirectExpenses;

    return PurchaseReportSummary(
      totalPurchasesCount: totalCount,
      pendingSaleCount: pendingCount,
      completedCount: completedCount,
      totalPurchasedWeight: WeightMt.fromKg(totalWeightKg),
      totalPurchaseCost: totalPurchaseCost,
      totalDirectExpenses: totalDirectExpenses,
      totalLandedCost: totalLandedCost,
      totalSupplierPaid: PkrAmount.fromPaisa(totalPaidPaisa),
      totalSupplierRemainingPayable: PkrAmount.fromPaisa(totalRemainingPaisa),
      paidCount: paidCount,
      partialCount: partialCount,
      unpaidCount: unpaidCount,
    );
  }
}
