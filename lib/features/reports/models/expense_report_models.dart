import 'package:flutter/foundation.dart';

import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../expenses/models/expense_category.dart';

export '../../expenses/models/expense_category.dart';

/// Filter criteria for the Expense Report (CT-074 / Screen 37).
///
/// Invariants (CT-051 / CT-052 / CT-074 Acceptance, AGENTS.md):
/// - Filters by accounting recognition date (`expenseDate`).
/// - Distinguishes between direct landed costs and general operating overhead.
/// - Allows filtering by specific expense category, deal, or paying account.
/// - Value equality implemented for safe Riverpod family provider reactivity.
@immutable
class ExpenseReportFilter {
  const ExpenseReportFilter({
    this.fromDate,
    this.toDate,
    this.typeFilter = 'all', // 'all', 'direct', 'general'
    this.category,
    this.dealId,
    this.accountId,
    this.searchQuery,
  });

  final BusinessDate? fromDate;
  final BusinessDate? toDate;

  /// 'all', 'direct' (tied to deal), 'general' (operating overhead).
  final String typeFilter;

  final ExpenseCategory? category;
  final DealId? dealId;
  final AccountId? accountId;
  final String? searchQuery;

  ExpenseReportFilter copyWith({
    BusinessDate? fromDate,
    BusinessDate? toDate,
    bool clearDates = false,
    String? typeFilter,
    ExpenseCategory? category,
    bool clearCategory = false,
    DealId? dealId,
    bool clearDeal = false,
    AccountId? accountId,
    bool clearAccount = false,
    String? searchQuery,
  }) {
    return ExpenseReportFilter(
      fromDate: clearDates ? null : (fromDate ?? this.fromDate),
      toDate: clearDates ? null : (toDate ?? this.toDate),
      typeFilter: typeFilter ?? this.typeFilter,
      category: clearCategory ? null : (category ?? this.category),
      dealId: clearDeal ? null : (dealId ?? this.dealId),
      accountId: clearAccount ? null : (accountId ?? this.accountId),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseReportFilter &&
          runtimeType == other.runtimeType &&
          fromDate == other.fromDate &&
          toDate == other.toDate &&
          typeFilter == other.typeFilter &&
          category == other.category &&
          dealId == other.dealId &&
          accountId == other.accountId &&
          searchQuery == other.searchQuery;

  @override
  int get hashCode => Object.hash(
    fromDate,
    toDate,
    typeFilter,
    category,
    dealId,
    accountId,
    searchQuery,
  );
}

/// A single itemized expense record in the report (CT-074).
///
/// Invariants:
/// - Represents one itemized line (`expense_lines`).
/// - Itemized lines and voucher aggregates are never double counted.
/// - Excludes owner drawings.
@immutable
class ExpenseReportItem {
  const ExpenseReportItem({
    required this.lineId,
    required this.voucherId,
    required this.operationId,
    required this.expenseDate,
    required this.isDirect,
    this.dealId,
    this.dealNumber,
    required this.category,
    required this.categoryDisplayName,
    required this.amount,
    this.payingAccountId,
    required this.payingAccountLabel,
    this.payeeId,
    this.notes,
    this.voucherDescription,
    required this.isCapitalizedInventory,
    required this.isRecognizedCogs,
    required this.isOperatingOverhead,
    required this.createdAt,
  });

  final String lineId;
  final String voucherId;
  final String operationId;

  /// Accounting recognition date (YYYY-MM-DD).
  final BusinessDate expenseDate;

  /// True if direct landed cost tied to a deal (CT-051); false if general overhead (CT-052).
  final bool isDirect;

  final DealId? dealId;
  final String? dealNumber;

  final ExpenseCategory category;
  final String categoryDisplayName;

  /// Paid cost amount.
  final PkrAmount amount;

  final AccountId? payingAccountId;
  final String payingAccountLabel;
  final PartyId? payeeId;

  final String? notes;
  final String? voucherDescription;

  /// True if direct cost tied to an unsold deal (capitalized into virtual inventory).
  final bool isCapitalizedInventory;

  /// True if direct cost tied to a completed/sold deal (recognized into COGS).
  final bool isRecognizedCogs;

  /// True if general operating overhead.
  final bool isOperatingOverhead;

  final DateTime createdAt;

  /// Whether this expense was posted on-account ("pay later").
  bool get isOnAccount => payeeId != null;

  String get accountingClassification {
    if (isOperatingOverhead) return 'Operating Overhead (Period Cost)';
    if (isCapitalizedInventory) return 'Capitalized Landed Cost (Inventory)';
    if (isRecognizedCogs) return 'Attributable Direct COGS (Landed)';
    return 'Direct Landed Cost';
  }
}

/// Breakdown of expenses by standard category (CT-074).
@immutable
class ExpenseCategoryBreakdown {
  const ExpenseCategoryBreakdown({
    required this.category,
    required this.categoryDisplayName,
    required this.isDirect,
    required this.totalAmount,
    required this.itemCount,
    required this.percentageOfTotal,
  });

  final ExpenseCategory category;
  final String categoryDisplayName;
  final bool isDirect;
  final PkrAmount totalAmount;
  final int itemCount;
  final double percentageOfTotal;
}

/// Comprehensive summary metrics for the Expense Report (CT-074).
///
/// Invariants:
/// - Derived aggregates and itemized detail are strictly reconciled with zero double counting.
/// - Owner drawings are tracked for audit purposes and strictly excluded from operating expenses.
@immutable
class ExpenseReportSummary {
  const ExpenseReportSummary({
    required this.totalExpenses,
    required this.totalDirectExpenses,
    required this.totalGeneralExpenses,
    required this.directExpensesRatio,
    required this.generalExpensesRatio,
    required this.capitalizedInventoryDirectTotal,
    required this.recognizedCogsDirectTotal,
    required this.ownerDrawingsExcludedTotal,
    required this.totalLineCount,
    required this.totalVouchersCount,
    required this.categoryBreakdowns,
  });

  /// Total operational expenses = totalDirectExpenses + totalGeneralExpenses.
  final PkrAmount totalExpenses;

  /// Total itemized direct landed costs tied to coal deals (CT-051 / CT-065).
  final PkrAmount totalDirectExpenses;

  /// Total general operating overhead without deal attribution (CT-052).
  final PkrAmount totalGeneralExpenses;

  /// Percentage of total expenses that are direct landed costs (0.0 to 100.0).
  final double directExpensesRatio;

  /// Percentage of total expenses that are general overhead (0.0 to 100.0).
  final double generalExpensesRatio;

  /// Direct costs on unsold deals capitalized in Virtual Inventory.
  final PkrAmount capitalizedInventoryDirectTotal;

  /// Direct costs on finalized deals recognized into Landed COGS.
  final PkrAmount recognizedCogsDirectTotal;

  /// Total owner equity drawings in period. Strictly excluded from totalExpenses (CT-074 invariant).
  final PkrAmount ownerDrawingsExcludedTotal;

  final int totalLineCount;
  final int totalVouchersCount;
  final List<ExpenseCategoryBreakdown> categoryBreakdowns;

  static const empty = ExpenseReportSummary(
    totalExpenses: PkrAmount.zero(),
    totalDirectExpenses: PkrAmount.zero(),
    totalGeneralExpenses: PkrAmount.zero(),
    directExpensesRatio: 0.0,
    generalExpensesRatio: 0.0,
    capitalizedInventoryDirectTotal: PkrAmount.zero(),
    recognizedCogsDirectTotal: PkrAmount.zero(),
    ownerDrawingsExcludedTotal: PkrAmount.zero(),
    totalLineCount: 0,
    totalVouchersCount: 0,
    categoryBreakdowns: [],
  );
}
