import '../../../core/accounting/projections_models.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';

/// Filter criteria for the Pending-Sale Report (CT-070 / Screen 34).
///
/// Invariants (PRD-REP-01, DT-02, CT-070 Acceptance):
/// - Scoped strictly by `purchase_date` (never sale date or voucher creation date).
/// - Includes ONLY committed deals lacking a finalized sale (`deals.status == 'pending_sale'`).
/// - Strictly excludes uncommitted draft deals and finalized completed deals.
/// - Value equality implemented for safe Riverpod family provider reactivity.
class PendingSaleReportFilter {
  const PendingSaleReportFilter({
    this.fromDate,
    this.toDate,
    this.supplierPartyId,
    this.supplierPaymentStatus,
    this.searchQuery,
  });

  final BusinessDate? fromDate;
  final BusinessDate? toDate;
  final PartyId? supplierPartyId;
  final DealPaymentStatus? supplierPaymentStatus;
  final String? searchQuery;

  PendingSaleReportFilter copyWith({
    BusinessDate? fromDate,
    BusinessDate? toDate,
    bool clearDates = false,
    PartyId? supplierPartyId,
    bool clearSupplier = false,
    DealPaymentStatus? supplierPaymentStatus,
    bool clearPaymentStatus = false,
    String? searchQuery,
  }) {
    return PendingSaleReportFilter(
      fromDate: clearDates ? null : (fromDate ?? this.fromDate),
      toDate: clearDates ? null : (toDate ?? this.toDate),
      supplierPartyId: clearSupplier
          ? null
          : (supplierPartyId ?? this.supplierPartyId),
      supplierPaymentStatus: clearPaymentStatus
          ? null
          : (supplierPaymentStatus ?? this.supplierPaymentStatus),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PendingSaleReportFilter &&
          runtimeType == other.runtimeType &&
          fromDate == other.fromDate &&
          toDate == other.toDate &&
          supplierPartyId == other.supplierPartyId &&
          supplierPaymentStatus == other.supplierPaymentStatus &&
          searchQuery == other.searchQuery;

  @override
  int get hashCode => Object.hash(
    fromDate,
    toDate,
    supplierPartyId,
    supplierPaymentStatus,
    searchQuery,
  );
}

/// Itemized record of a single committed coal purchase awaiting sale (CT-070).
///
/// Invariants (CT-070 Acceptance & AGENTS.md):
/// - Represents unsold virtual inventory held by the dealer.
/// - Strictly NO customer, sale rate, revenue, or profit invention!
/// - Landed inventory cost basis includes purchase cost + capitalized direct expenses (CT-051 / CT-065).
/// - Supplier settlement status is derived SOLELY from explicitly linked unreversed vouchers (CT-046 / FN-04).
/// - Provides deal reference for completion CTA routing directly to sale finalization.
class PendingSaleReportItem {
  const PendingSaleReportItem({
    required this.dealId,
    required this.dealNumber,
    required this.purchaseDate,
    required this.supplierPartyId,
    required this.supplierName,
    required this.loadingWeight,
    required this.purchaseRate,
    required this.purchaseCost,
    this.directExpenses = const PkrAmount.zero(),
    this.truckPlate,
    this.driverName,
    this.driverPhone,
    this.mineName,
    this.supplierPaidAmount = const PkrAmount.zero(),
    this.supplierPaymentStatus = DealPaymentStatus.unpaid,
    this.currentDate,
  });

  final DealId dealId;
  final String dealNumber;
  final BusinessDate purchaseDate;
  final PartyId supplierPartyId;
  final String supplierName;

  final WeightMt loadingWeight;
  final RatePerMt purchaseRate;
  final PkrAmount purchaseCost;
  final PkrAmount directExpenses;

  final String? truckPlate;
  final String? driverName;
  final String? driverPhone;
  final String? mineName;

  // Supplier Settlement (CT-046 / FN-04) - strictly from linked unreversed payment vouchers
  final PkrAmount supplierPaidAmount;
  final DealPaymentStatus supplierPaymentStatus;

  final DateTime? currentDate;

  /// Total Virtual Inventory Valuation = Purchase Cost + Capitalized Direct Expenses.
  PkrAmount get totalInventoryCostBasis => purchaseCost + directExpenses;

  /// Remaining unpaid liability owed to the coal supplier for this specific purchase.
  PkrAmount get supplierRemainingPayable =>
      (purchaseCost - supplierPaidAmount).isNegative
      ? const PkrAmount.zero()
      : (purchaseCost - supplierPaidAmount);

  /// Number of calendar days this coal load has remained in virtual unsold inventory.
  int get holdingDays {
    final now = currentDate ?? DateTime.now();
    final pDate = DateTime(
      purchaseDate.year,
      purchaseDate.month,
      purchaseDate.day,
    );
    final nowDate = DateTime(now.year, now.month, now.day);
    final diff = nowDate.difference(pDate).inDays;
    return diff < 0 ? 0 : diff;
  }
}

/// Aggregate KPI summary metrics for the filtered Pending-Sale Report (CT-070).
class PendingSaleReportSummary {
  const PendingSaleReportSummary({
    required this.totalPendingDealsCount,
    required this.totalUnsoldWeight,
    required this.totalPurchaseCost,
    required this.totalDirectExpenses,
    required this.totalInventoryCostBasis,
    required this.totalSupplierPaid,
    required this.totalSupplierRemainingPayable,
    required this.paidCount,
    required this.partialCount,
    required this.unpaidCount,
  });

  final int totalPendingDealsCount;
  final WeightMt totalUnsoldWeight;
  final PkrAmount totalPurchaseCost;
  final PkrAmount totalDirectExpenses;
  final PkrAmount totalInventoryCostBasis;
  final PkrAmount totalSupplierPaid;
  final PkrAmount totalSupplierRemainingPayable;

  final int paidCount;
  final int partialCount;
  final int unpaidCount;

  /// Weighted average purchase rate per MT across all unsold pending coal.
  RatePerMt get averagePurchaseRate {
    if (totalUnsoldWeight.inKg <= 0 || totalPurchaseCost.paisa <= 0) {
      return const RatePerMt.zero();
    }
    final ratePaisa = (totalPurchaseCost.paisa * 1000 / totalUnsoldWeight.inKg)
        .round();
    return RatePerMt.fromPaisa(ratePaisa);
  }

  factory PendingSaleReportSummary.fromItems(
    List<PendingSaleReportItem> items,
  ) {
    int totalCount = items.length;
    int paidCount = 0;
    int partialCount = 0;
    int unpaidCount = 0;

    int totalWeightKg = 0;
    int totalCostPaisa = 0;
    int totalDirectExpensesPaisa = 0;
    int totalPaidPaisa = 0;
    int totalRemainingPayablePaisa = 0;

    for (final item in items) {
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
      totalDirectExpensesPaisa += item.directExpenses.paisa;
      totalPaidPaisa += item.supplierPaidAmount.paisa;
      totalRemainingPayablePaisa += item.supplierRemainingPayable.paisa;
    }

    final totalInventoryCostBasisPaisa =
        totalCostPaisa + totalDirectExpensesPaisa;

    return PendingSaleReportSummary(
      totalPendingDealsCount: totalCount,
      totalUnsoldWeight: WeightMt.fromKg(totalWeightKg),
      totalPurchaseCost: PkrAmount.fromPaisa(totalCostPaisa),
      totalDirectExpenses: PkrAmount.fromPaisa(totalDirectExpensesPaisa),
      totalInventoryCostBasis: PkrAmount.fromPaisa(
        totalInventoryCostBasisPaisa,
      ),
      totalSupplierPaid: PkrAmount.fromPaisa(totalPaidPaisa),
      totalSupplierRemainingPayable: PkrAmount.fromPaisa(
        totalRemainingPayablePaisa,
      ),
      paidCount: paidCount,
      partialCount: partialCount,
      unpaidCount: unpaidCount,
    );
  }
}
