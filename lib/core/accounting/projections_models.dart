import 'package:flutter/foundation.dart';

import '../../features/deals/models/deal_status.dart';
import '../identity/identifiers.dart';
import '../types/business_date.dart';
import '../types/pkr_amount.dart';
import '../types/weight_mt.dart';

/// Unified signed party balance projection.
///
/// Invariants:
/// - Positive (+) = Receivable (party owes dealer money).
/// - Negative (-) = Payable / Advance position (dealer owes party money).
/// - Zero (0) = Settled.
@immutable
class PartyBalanceProjection {
  const PartyBalanceProjection({
    required this.partyId,
    required this.signedNetBalance,
  });

  final PartyId partyId;
  final PkrAmount signedNetBalance;

  bool get isReceivable => signedNetBalance.isPositive;
  bool get isPayable => signedNetBalance.isNegative;
  bool get isSettled => signedNetBalance.isZero;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PartyBalanceProjection &&
          partyId == other.partyId &&
          signedNetBalance == other.signedNetBalance;

  @override
  int get hashCode => Object.hash(partyId, signedNetBalance);

  @override
  String toString() =>
      'PartyBalanceProjection($partyId: ${signedNetBalance.formatPkr()})';
}

/// A single transaction line in a party's unified ledger statement (CT-043 / FN-01).
///
/// Invariants:
/// - debit (+) increases party signed balance (e.g. Sale receivable, Payment made to supplier).
/// - credit (-) decreases party signed balance (e.g. Purchase payable, Receipt collected from customer).
/// - signedEffect = debit - credit.
/// - runningSignedBalance = cumulative signed net after this entry.
@immutable
class PartyLedgerEntry {
  const PartyLedgerEntry({
    required this.lineId,
    required this.entryId,
    required this.operationId,
    required this.accountingDate,
    required this.entryMemo,
    this.lineMemo,
    required this.debit,
    required this.credit,
    required this.signedEffect,
    required this.runningSignedBalance,
    required this.createdAt,
    this.purchaseDealId,
    this.purchaseDealNumber,
    this.saleDealId,
    this.saleDealNumber,
  });

  final String lineId;
  final String entryId;
  final String operationId;
  final String accountingDate;
  final String entryMemo;
  final String? lineMemo;
  final PkrAmount debit;
  final PkrAmount credit;
  final PkrAmount signedEffect;
  final PkrAmount runningSignedBalance;
  final DateTime createdAt;
  final DealId? purchaseDealId;
  final String? purchaseDealNumber;
  final DealId? saleDealId;
  final String? saleDealNumber;

  DealId? get linkedDealId => purchaseDealId ?? saleDealId;
  String? get linkedDealNumber => purchaseDealNumber ?? saleDealNumber;
  bool get isPurchaseMovement => purchaseDealId != null;
  bool get isSaleMovement => saleDealId != null;

  bool get isDebit => debit.isPositive;
  bool get isCredit => credit.isPositive;
  bool get isPositiveEffect => signedEffect.isPositive;
  bool get isNegativeEffect => signedEffect.isNegative;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PartyLedgerEntry &&
          lineId == other.lineId &&
          entryId == other.entryId &&
          runningSignedBalance == other.runningSignedBalance &&
          purchaseDealId == other.purchaseDealId &&
          saleDealId == other.saleDealId;

  @override
  int get hashCode => Object.hash(
    lineId,
    entryId,
    runningSignedBalance,
    purchaseDealId,
    saleDealId,
  );

  @override
  String toString() =>
      'PartyLedgerEntry($accountingDate, debit: ${debit.formatPkr()}, credit: ${credit.formatPkr()}, balance: ${runningSignedBalance.formatPkr()})';
}

/// Authoritative unified statement for a party across all trades, payments, and adjustments (CT-043).
@immutable
class PartyLedgerStatement {
  const PartyLedgerStatement({
    required this.partyId,
    required this.entries,
    required this.totalDebits,
    required this.totalCredits,
    required this.closingSignedBalance,
    this.totalPurchasedWeight = const WeightMt.zero(),
    this.totalSoldWeight = const WeightMt.zero(),
  });

  final PartyId partyId;
  final List<PartyLedgerEntry> entries;
  final PkrAmount totalDebits;
  final PkrAmount totalCredits;
  final PkrAmount closingSignedBalance;
  final WeightMt totalPurchasedWeight;
  final WeightMt totalSoldWeight;

  bool get isReceivable => closingSignedBalance.isPositive;
  bool get isPayable => closingSignedBalance.isNegative;
  bool get isSettled => closingSignedBalance.isZero;
  bool get isEmpty => entries.isEmpty;
  int get entryCount => entries.length;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PartyLedgerStatement &&
          partyId == other.partyId &&
          closingSignedBalance == other.closingSignedBalance &&
          totalPurchasedWeight == other.totalPurchasedWeight &&
          totalSoldWeight == other.totalSoldWeight &&
          listEquals(entries, other.entries);

  @override
  int get hashCode => Object.hash(
    partyId,
    closingSignedBalance,
    totalPurchasedWeight,
    totalSoldWeight,
    Object.hashAll(entries),
  );

  @override
  String toString() =>
      'PartyLedgerStatement($partyId, entries: ${entries.length}, closing: ${closingSignedBalance.formatPkr()})';
}

/// Formats a signed party balance for UI display without embedding logic in widgets.
///
/// For payee roles (transporters, service providers, or non-customer suppliers):
/// negative = `"We owe <amount>"`, positive = `"Advance <amount>"`.
String formatPartyBalanceDisplay(
  PkrAmount balance, {
  required bool isPayeeStyle,
  bool includeSignForNonPayee = true,
  bool useShortPkr = false,
}) {
  String fmt(PkrAmount amt) => useShortPkr ? amt.format() : amt.formatPkr();
  if (isPayeeStyle) {
    if (balance.isNegative) {
      return 'We owe ${fmt(balance.abs())}';
    }
    if (balance.isPositive) {
      return 'Advance ${fmt(balance)}';
    }
    return fmt(const PkrAmount.zero());
  }
  if (balance.isPositive && includeSignForNonPayee) {
    return '+${fmt(balance)}';
  }
  return fmt(balance);
}

/// Owned financial account balance projection (Cash in Hand or Bank Account).
@immutable
class AccountBalanceProjection {
  const AccountBalanceProjection({
    required this.accountId,
    required this.currentBalance,
  });

  final AccountId accountId;
  final PkrAmount currentBalance;

  bool get hasAvailableFunds =>
      !currentBalance.isNegative && !currentBalance.isZero;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccountBalanceProjection &&
          accountId == other.accountId &&
          currentBalance == other.currentBalance;

  @override
  int get hashCode => Object.hash(accountId, currentBalance);

  @override
  String toString() =>
      'AccountBalanceProjection($accountId: ${currentBalance.formatPkr()})';
}

/// A single transaction line in an owned account statement (CT-058 / Screen 18).
///
/// Invariants:
/// - debit (+) increases account balance (Money In: customer receipt, transfer in, capital).
/// - credit (-) decreases account balance (Money Out: payment to supplier, transfer out, expense, drawing).
/// - netMovement = debit - credit.
/// - runningBalance = cumulative balance after this transaction.
@immutable
class AccountStatementEntry {
  const AccountStatementEntry({
    required this.lineId,
    required this.entryId,
    required this.operationId,
    required this.accountingDate,
    required this.entryMemo,
    this.lineMemo,
    this.partyId,
    this.partyName,
    this.counterAccountId,
    this.counterAccountLabel,
    required this.debit,
    required this.credit,
    required this.netMovement,
    required this.runningBalance,
    required this.createdAt,
  });

  final String lineId;
  final String entryId;
  final String operationId;
  final String accountingDate;
  final String entryMemo;
  final String? lineMemo;
  final PartyId? partyId;
  final String? partyName;
  final AccountId? counterAccountId;
  final String? counterAccountLabel;
  final PkrAmount debit;
  final PkrAmount credit;
  final PkrAmount netMovement;
  final PkrAmount runningBalance;
  final DateTime createdAt;

  bool get isMoneyIn => debit.isPositive;
  bool get isMoneyOut => credit.isPositive;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccountStatementEntry &&
          lineId == other.lineId &&
          entryId == other.entryId &&
          runningBalance == other.runningBalance;

  @override
  int get hashCode => Object.hash(lineId, entryId, runningBalance);

  @override
  String toString() =>
      'AccountStatementEntry($accountingDate, in: ${debit.formatPkr()}, out: ${credit.formatPkr()}, bal: ${runningBalance.formatPkr()})';
}

/// Authoritative running statement for an owned bank/cash account (CT-058 / Screen 18).
///
/// Contains immutable money movements only (opening balance, receipts, payments, transfers, expenses, drawings).
/// Sales revenue is never inferred or substituted as cash balance.
@immutable
class AccountStatement {
  const AccountStatement({
    required this.accountId,
    required this.entries,
    required this.openingBalance,
    required this.totalDebits,
    required this.totalCredits,
    required this.closingBalance,
    this.fromDate,
    this.toDate,
  });

  final AccountId accountId;
  final List<AccountStatementEntry> entries;
  final PkrAmount openingBalance;
  final PkrAmount totalDebits;
  final PkrAmount totalCredits;
  final PkrAmount closingBalance;
  final BusinessDate? fromDate;
  final BusinessDate? toDate;

  int get movementCount => entries.length;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccountStatement &&
          accountId == other.accountId &&
          openingBalance == other.openingBalance &&
          closingBalance == other.closingBalance &&
          listEquals(entries, other.entries);

  @override
  int get hashCode => Object.hash(
    accountId,
    openingBalance,
    closingBalance,
    Object.hashAll(entries),
  );

  @override
  String toString() =>
      'AccountStatement($accountId, entries: ${entries.length}, closing: ${closingBalance.formatPkr()})';
}

/// Virtual coal inventory position projection.
@immutable
class VirtualInventoryProjection {
  const VirtualInventoryProjection({
    required this.totalWeight,
    required this.totalCostBasis,
    required this.activeLotsCount,
  });

  final WeightMt totalWeight;
  final PkrAmount totalCostBasis;
  final int activeLotsCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VirtualInventoryProjection &&
          totalWeight == other.totalWeight &&
          totalCostBasis == other.totalCostBasis &&
          activeLotsCount == other.activeLotsCount;

  @override
  int get hashCode => Object.hash(totalWeight, totalCostBasis, activeLotsCount);

  @override
  String toString() =>
      'VirtualInventoryProjection(${totalWeight.formatMt()} MT, ${totalCostBasis.formatPkr()}, lots: $activeLotsCount)';
}

/// Deal-specific payment collection status.
enum DealPaymentStatus {
  paid,
  partial,
  unpaid;

  String get displayName {
    switch (this) {
      case DealPaymentStatus.paid:
        return 'Paid';
      case DealPaymentStatus.partial:
        return 'Partial';
      case DealPaymentStatus.unpaid:
        return 'Unpaid';
    }
  }

  static DealPaymentStatus parse(String value) {
    return DealPaymentStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => DealPaymentStatus.unpaid,
    );
  }
}

/// Deal-level payment projection derived solely from explicitly deal-referenced payments.
@immutable
class DealPaymentStatusProjection {
  const DealPaymentStatusProjection({
    required this.dealId,
    required this.billableTotal,
    required this.totalPaid,
    required this.status,
  });

  final DealId dealId;
  final PkrAmount billableTotal;
  final PkrAmount totalPaid;
  final DealPaymentStatus status;

  PkrAmount get remainingBalance => billableTotal.subtract(totalPaid).isNegative
      ? const PkrAmount.zero()
      : billableTotal.subtract(totalPaid);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DealPaymentStatusProjection &&
          dealId == other.dealId &&
          billableTotal == other.billableTotal &&
          totalPaid == other.totalPaid &&
          status == other.status;

  @override
  int get hashCode => Object.hash(dealId, billableTotal, totalPaid, status);

  @override
  String toString() =>
      'DealPaymentStatusProjection($dealId: $status, paid: ${totalPaid.formatPkr()} / ${billableTotal.formatPkr()})';
}

/// Comprehensive deal payment and collection settlement projection (CT-046).
///
/// Invariants (FN-04 / FN-05):
/// - Derived SOLELY from actual, unreversed vouchers explicitly linked to this deal.
/// - Unreferenced party vouchers NEVER alter deal-side statuses.
/// - Tracks both Supplier (Purchase leg) and Customer (Sale leg) payment statuses independently.
@immutable
class DealSettlementProjection {
  const DealSettlementProjection({
    required this.dealId,
    required this.purchasePayable,
    required this.supplierPaidAmount,
    required this.supplierPaymentStatus,
    required this.saleReceivable,
    required this.customerCollectedAmount,
    required this.customerCollectionStatus,
  });

  final DealId dealId;

  // Supplier Leg (Purchase)
  final PkrAmount purchasePayable;
  final PkrAmount supplierPaidAmount;
  final DealPaymentStatus supplierPaymentStatus;

  PkrAmount get supplierRemainingBalance =>
      purchasePayable.subtract(supplierPaidAmount).isNegative
      ? const PkrAmount.zero()
      : purchasePayable.subtract(supplierPaidAmount);

  // Customer Leg (Sale)
  final PkrAmount saleReceivable;
  final PkrAmount customerCollectedAmount;
  final DealPaymentStatus customerCollectionStatus;

  PkrAmount get customerRemainingBalance =>
      saleReceivable.subtract(customerCollectedAmount).isNegative
      ? const PkrAmount.zero()
      : saleReceivable.subtract(customerCollectedAmount);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DealSettlementProjection &&
          dealId == other.dealId &&
          purchasePayable == other.purchasePayable &&
          supplierPaidAmount == other.supplierPaidAmount &&
          supplierPaymentStatus == other.supplierPaymentStatus &&
          saleReceivable == other.saleReceivable &&
          customerCollectedAmount == other.customerCollectedAmount &&
          customerCollectionStatus == other.customerCollectionStatus;

  @override
  int get hashCode => Object.hash(
    dealId,
    purchasePayable,
    supplierPaidAmount,
    supplierPaymentStatus,
    saleReceivable,
    customerCollectedAmount,
    customerCollectionStatus,
  );

  @override
  String toString() =>
      'DealSettlementProjection($dealId, supplier: $supplierPaymentStatus [${supplierPaidAmount.formatPkr()} / ${purchasePayable.formatPkr()}], customer: $customerCollectionStatus [${customerCollectedAmount.formatPkr()} / ${saleReceivable.formatPkr()}])';
}

/// Authoritative reconciliation report verifying double-entry system balance.
@immutable
class ReconciliationReport {
  const ReconciliationReport({
    required this.isBalanced,
    required this.totalDebits,
    required this.totalCredits,
    required this.variance,
    required this.totalJournalEntriesCount,
    required this.discrepancies,
  });

  final bool isBalanced;
  final PkrAmount totalDebits;
  final PkrAmount totalCredits;
  final PkrAmount variance;
  final int totalJournalEntriesCount;
  final List<String> discrepancies;

  @override
  String toString() =>
      'ReconciliationReport(balanced: $isBalanced, debits: ${totalDebits.formatPkr()}, credits: ${totalCredits.formatPkr()}, variance: ${variance.formatPkr()}, entries: $totalJournalEntriesCount, discrepancies: ${discrepancies.length})';
}

/// Deal profitability projection including capitalized direct landed costs (CT-059).
///
/// Invariants:
/// - Realized gross profit = Revenue - Total Landed COGS (Purchase + Direct Expenses).
/// - Pending sales strictly omit revenue and gross profit (DL-06: No guessing net profit on pending sales).
@immutable
class DealProfitabilityProjection {
  /// Full-cost trading result, with shortage already absorbed in purchase cost.
  static PkrAmount calculateTradingProfit({
    required PkrAmount revenue,
    required PkrAmount purchaseCost,
    required PkrAmount directExpenses,
  }) => revenue - purchaseCost - directExpenses;

  const DealProfitabilityProjection({
    required this.dealId,
    required this.dealNumber,
    required this.status,
    required this.isFinalized,
    this.purchaseDate,
    this.saleDate,
    this.supplierPartyId,
    this.customerPartyId,
    required this.purchasedWeight,
    this.soldWeight,
    required this.purchaseCost,
    required this.directExpenses,
    required this.totalLandedCogs,
    this.revenue,
    this.grossProfit,
    this.grossMarginPercent,
    this.weightVarianceKg,
    this.shortageMt = 0.0,
  });

  final DealId dealId;
  final String dealNumber;
  final DealStatus status;
  final bool isFinalized;
  final BusinessDate? purchaseDate;
  final BusinessDate? saleDate;
  final PartyId? supplierPartyId;
  final PartyId? customerPartyId;
  final WeightMt purchasedWeight;
  final WeightMt? soldWeight;
  final PkrAmount purchaseCost;
  final PkrAmount directExpenses;
  final PkrAmount totalLandedCogs;

  /// Sale revenue (strictly null for pending/draft deals - DL-06).
  final PkrAmount? revenue;

  /// Realized gross profit = revenue - totalLandedCogs (null for pending/draft).
  final PkrAmount? grossProfit;

  /// Gross margin % (null for pending/draft).
  final double? grossMarginPercent;

  /// Weight variance (sold - purchased in kg).
  final int? weightVarianceKg;

  /// Confirmed delivery shortage in MT.
  final double shortageMt;

  bool get hasShortage => shortageMt > 0;
  bool get isProfitable => grossProfit != null && grossProfit!.isPositive;
  bool get isLoss => grossProfit != null && grossProfit!.isNegative;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DealProfitabilityProjection &&
          dealId == other.dealId &&
          status == other.status &&
          totalLandedCogs == other.totalLandedCogs &&
          revenue == other.revenue &&
          grossProfit == other.grossProfit;

  @override
  int get hashCode =>
      Object.hash(dealId, status, totalLandedCogs, revenue, grossProfit);

  @override
  String toString() =>
      'DealProfitabilityProjection($dealNumber: ${status.name}, revenue: ${revenue?.formatPkr() ?? 'N/A'}, cogs: ${totalLandedCogs.formatPkr()}, profit: ${grossProfit?.formatPkr() ?? 'N/A'})';
}

/// Period Profit & Loss (Income Statement) projection (CT-059).
///
/// Invariants:
/// - Net Operating Profit = Revenue - COGS - General Operating Overhead - Recognized Shortage Loss.
/// - Unsold coal remains virtual inventory; COGS recognized only when sale is finalized (DL-06).
/// - Purchases made in prior months are recognized as COGS only in the month when the sale is completed.
/// - General overhead expenses are recognized in the period incurred.
/// - Owner drawings are direct equity reductions and strictly excluded from operating expenses and net profit.
/// - Pending sales are excluded from revenue and net profit.
@immutable
class BusinessProfitAndLossProjection {
  const BusinessProfitAndLossProjection({
    this.fromDate,
    this.toDate,
    required this.totalRevenue,
    required this.coalPurchaseCogs,
    required this.directExpensesCogs,
    required this.totalCogs,
    required this.grossProfit,
    required this.grossMarginPercent,
    required this.generalOperatingExpenses,
    required this.recognizedShortageLoss,
    this.shortageCogsAdjustment = const PkrAmount.zero(),
    required this.netOperatingProfit,
    required this.netMarginPercent,
    required this.ownerDrawings,
    required this.unsoldInventoryCostBasis,
    required this.finalizedDealsCount,
    required this.pendingDealsCount,
  });

  final BusinessDate? fromDate;
  final BusinessDate? toDate;

  /// Realized sales revenue from finalized sales in the period.
  final PkrAmount totalRevenue;

  /// Coal purchase cost released to COGS on finalized sales.
  final PkrAmount coalPurchaseCogs;

  /// Landed direct expenses (freight, loading, weighbridge) recognized in COGS.
  final PkrAmount directExpensesCogs;

  /// Total Cost of Goods Sold = coalPurchaseCogs + directExpensesCogs.
  final PkrAmount totalCogs;

  /// Gross Profit = totalRevenue - totalCogs.
  final PkrAmount grossProfit;

  /// Gross Margin Percentage = (grossProfit / totalRevenue) * 100.
  final double grossMarginPercent;

  /// Period general operating overhead (rent, office, utilities, salaries, tea).
  final PkrAmount generalOperatingExpenses;

  /// Attributable recognized physical shortage losses.
  final PkrAmount recognizedShortageLoss;

  /// Shortage cost already reclassified out of the sold coal's accounting COGS.
  final PkrAmount shortageCogsAdjustment;

  /// Original full purchase cost for completed sales (before reclassification).
  PkrAmount get soldCoalCost => coalPurchaseCogs + shortageCogsAdjustment;

  PkrAmount get fullTradingCost => soldCoalCost + directExpensesCogs;

  /// Same full-cost result as the sum of the individual completed deals.
  PkrAmount get tradingProfit =>
      DealProfitabilityProjection.calculateTradingProfit(
        revenue: totalRevenue,
        purchaseCost: soldCoalCost,
        directExpenses: directExpensesCogs,
      );

  double get tradingMarginPercent => totalRevenue.paisa > 0
      ? tradingProfit.paisa / totalRevenue.paisa * 100.0
      : 0.0;

  /// Signed bridge to the period's accounting net profit. Can be negative
  /// when shortages were recognized in a different reporting period.
  PkrAmount get otherRecognizedLosses =>
      recognizedShortageLoss - shortageCogsAdjustment;

  /// Net Operating Profit = grossProfit - generalOperatingExpenses - recognizedShortageLoss.
  final PkrAmount netOperatingProfit;

  /// Net Operating Margin % = (netOperatingProfit / totalRevenue) * 100.
  final double netMarginPercent;

  /// Informational: Owner personal withdrawals in period (Equity reduction, strictly excluded from operating profit).
  final PkrAmount ownerDrawings;

  /// Informational: Active unsold virtual inventory asset cost basis.
  final PkrAmount unsoldInventoryCostBasis;

  /// Number of deals finalized in this period.
  final int finalizedDealsCount;

  /// Number of deals pending sale in this period.
  final int pendingDealsCount;

  bool get isOperatingProfit => netOperatingProfit.isPositive;
  bool get isOperatingLoss => netOperatingProfit.isNegative;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BusinessProfitAndLossProjection &&
          fromDate == other.fromDate &&
          toDate == other.toDate &&
          totalRevenue == other.totalRevenue &&
          totalCogs == other.totalCogs &&
          grossProfit == other.grossProfit &&
          shortageCogsAdjustment == other.shortageCogsAdjustment &&
          recognizedShortageLoss == other.recognizedShortageLoss &&
          generalOperatingExpenses == other.generalOperatingExpenses &&
          netOperatingProfit == other.netOperatingProfit &&
          ownerDrawings == other.ownerDrawings;

  @override
  int get hashCode => Object.hash(
    fromDate,
    toDate,
    totalRevenue,
    totalCogs,
    grossProfit,
    shortageCogsAdjustment,
    recognizedShortageLoss,
    generalOperatingExpenses,
    netOperatingProfit,
    ownerDrawings,
  );

  @override
  String toString() =>
      'BusinessProfitAndLossProjection(Rev: ${totalRevenue.formatPkr()}, COGS: ${totalCogs.formatPkr()}, Gross: ${grossProfit.formatPkr()} (${grossMarginPercent.toStringAsFixed(1)}%), Net: ${netOperatingProfit.formatPkr()} (${netMarginPercent.toStringAsFixed(1)}%), Draws: ${ownerDrawings.formatPkr()})';
}
