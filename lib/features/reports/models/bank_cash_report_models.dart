import 'package:flutter/foundation.dart';

import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';

/// Filter criteria for the Bank & Cash Report (CT-073 / Screen 36).
///
/// Invariants (CT-058 / CT-073 Acceptance, AGENTS.md):
/// - Scoped by accounting date range or all-time history.
/// - Allows inspecting consolidated liquid funds across all owned accounts or a specific account.
/// - Filters by movement type (receipts, payments, internal transfers, expenses, owner drawings).
/// - Value equality implemented for safe Riverpod family provider reactivity.
@immutable
class BankCashReportFilter {
  const BankCashReportFilter({
    this.accountId,
    this.fromDate,
    this.toDate,
    this.movementTypeFilter = 'all', // 'all', 'receipt', 'payment', 'transfer', 'expense', 'drawing'
    this.searchQuery,
  });

  final AccountId? accountId;
  final BusinessDate? fromDate;
  final BusinessDate? toDate;
  final String movementTypeFilter;
  final String? searchQuery;

  BankCashReportFilter copyWith({
    AccountId? accountId,
    bool clearAccount = false,
    BusinessDate? fromDate,
    BusinessDate? toDate,
    bool clearDates = false,
    String? movementTypeFilter,
    String? searchQuery,
  }) {
    return BankCashReportFilter(
      accountId: clearAccount ? null : (accountId ?? this.accountId),
      fromDate: clearDates ? null : (fromDate ?? this.fromDate),
      toDate: clearDates ? null : (toDate ?? this.toDate),
      movementTypeFilter: movementTypeFilter ?? this.movementTypeFilter,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BankCashReportFilter &&
          runtimeType == other.runtimeType &&
          accountId == other.accountId &&
          fromDate == other.fromDate &&
          toDate == other.toDate &&
          movementTypeFilter == other.movementTypeFilter &&
          searchQuery == other.searchQuery;

  @override
  int get hashCode => Object.hash(
        accountId,
        fromDate,
        toDate,
        movementTypeFilter,
        searchQuery,
      );
}

/// Summary item of an owned bank or cash account's turnover and balances (CT-073).
@immutable
class AccountBalanceSummaryItem {
  const AccountBalanceSummaryItem({
    required this.accountId,
    required this.accountType, // 'CASH' or 'BANK'
    required this.accountLabel,
    this.bankName,
    this.accountNumber,
    required this.isSystemCash,
    required this.openingBalance,
    required this.periodInflows,
    required this.periodOutflows,
    required this.closingBalance,
    required this.movementCount,
  });

  final AccountId accountId;
  final String accountType;
  final String accountLabel;
  final String? bankName;
  final String? accountNumber;
  final bool isSystemCash;

  /// Balance immediately prior to statement fromDate.
  final PkrAmount openingBalance;

  /// Total money into account during period (Debits +).
  final PkrAmount periodInflows;

  /// Total money out of account during period (Credits -).
  final PkrAmount periodOutflows;

  /// Closing reconciled balance = openingBalance + periodInflows - periodOutflows.
  final PkrAmount closingBalance;

  final int movementCount;

  bool get isBank => accountType.toUpperCase() == 'BANK';
  bool get isCash => accountType.toUpperCase() == 'CASH';

  String get displaySubtitle {
    if (isSystemCash) return 'Main Cash in Hand';
    if (isBank) {
      final parts = <String>[];
      if (bankName != null && bankName!.isNotEmpty) parts.add(bankName!);
      if (accountNumber != null && accountNumber!.isNotEmpty) parts.add('A/C: $accountNumber');
      return parts.isNotEmpty ? parts.join(' • ') : 'Bank Account';
    }
    return 'Cash Account';
  }
}

/// Dealership-wide Liquid Funds & Cash Movement Summary (CT-073).
///
/// Invariants:
/// - Internal transfers move funds between owned accounts and net to zero across dealership.
/// - Transfers are never counted as revenue or expense.
/// - Owner drawings reduce equity and liquid funds; never operating expense.
@immutable
class DealershipLiquidFundsSummary {
  const DealershipLiquidFundsSummary({
    required this.totalLiquidFunds,
    required this.totalCashInHand,
    required this.totalBankBalances,
    required this.periodTotalInflows,
    required this.periodTotalOutflows,
    required this.periodNetCashFlow,
    required this.periodInternalTransfersTotal,
    required this.periodOwnerDrawingsTotal,
    required this.activeAccountsCount,
  });

  /// Total liquid funds currently held across all owned accounts.
  final PkrAmount totalLiquidFunds;

  /// Portion of liquid funds held as physical Cash in Hand.
  final PkrAmount totalCashInHand;

  /// Portion of liquid funds held in commercial bank accounts.
  final PkrAmount totalBankBalances;

  /// Period external money inflows (receipts, capital). Excludes internal transfers.
  final PkrAmount periodTotalInflows;

  /// Period external money outflows (supplier payments, expenses, drawings). Excludes internal transfers.
  final PkrAmount periodTotalOutflows;

  /// Net Cash Flow = External Inflows - External Outflows.
  final PkrAmount periodNetCashFlow;

  /// Total volume of internal transfers between owned accounts during period (net 0 effect).
  final PkrAmount periodInternalTransfersTotal;

  /// Total owner equity withdrawals during period (CT-050 / CT-058 invariant).
  final PkrAmount periodOwnerDrawingsTotal;

  final int activeAccountsCount;

  static const empty = DealershipLiquidFundsSummary(
    totalLiquidFunds: PkrAmount.zero(),
    totalCashInHand: PkrAmount.zero(),
    totalBankBalances: PkrAmount.zero(),
    periodTotalInflows: PkrAmount.zero(),
    periodTotalOutflows: PkrAmount.zero(),
    periodNetCashFlow: PkrAmount.zero(),
    periodInternalTransfersTotal: PkrAmount.zero(),
    periodOwnerDrawingsTotal: PkrAmount.zero(),
    activeAccountsCount: 0,
  );
}

/// Movement type category for bank/cash statement entries.
enum BankCashMovementType {
  receipt, // Money In from customer
  payment, // Money Out to supplier
  transferIn, // Money In from another owned account
  transferOut, // Money Out to another owned account
  directExpense, // Direct deal expense payment
  generalExpense, // General overhead expense payment
  ownerDrawing, // Personal owner drawing
  openingBalance, // Initial opening capital
  other,
}

/// Itemized movement entry in an owned account statement report (CT-073).
@immutable
class DetailedAccountMovementItem {
  const DetailedAccountMovementItem({
    required this.lineId,
    required this.entryId,
    required this.operationId,
    required this.accountingDate,
    required this.movementType,
    required this.description,
    this.partyId,
    this.partyName,
    this.counterAccountId,
    this.counterAccountLabel,
    this.dealNumber,
    required this.moneyIn,
    required this.moneyOut,
    required this.netMovement,
    required this.runningBalance,
    required this.createdAt,
  });

  final String lineId;
  final String entryId;
  final String operationId;
  final String accountingDate;
  final BankCashMovementType movementType;
  final String description;
  final PartyId? partyId;
  final String? partyName;
  final AccountId? counterAccountId;
  final String? counterAccountLabel;
  final String? dealNumber;

  /// Debit (+) amount: increases account balance.
  final PkrAmount moneyIn;

  /// Credit (-) amount: decreases account balance.
  final PkrAmount moneyOut;

  /// Net effect = moneyIn - moneyOut.
  final PkrAmount netMovement;

  /// Running balance after this transaction.
  final PkrAmount runningBalance;

  final DateTime createdAt;

  String get typeLabel {
    switch (movementType) {
      case BankCashMovementType.receipt:
        return 'Customer Receipt';
      case BankCashMovementType.payment:
        return 'Supplier Payment';
      case BankCashMovementType.transferIn:
        return 'Transfer In';
      case BankCashMovementType.transferOut:
        return 'Transfer Out';
      case BankCashMovementType.directExpense:
        return 'Direct Expense';
      case BankCashMovementType.generalExpense:
        return 'General Expense';
      case BankCashMovementType.ownerDrawing:
        return 'Owner Drawing';
      case BankCashMovementType.openingBalance:
        return 'Opening Balance';
      case BankCashMovementType.other:
        return 'Journal Movement';
    }
  }
}

/// Detailed running statement report for an owned bank or cash account over a period (CT-073).
@immutable
class DetailedAccountStatementReport {
  const DetailedAccountStatementReport({
    required this.account,
    this.fromDate,
    this.toDate,
    required this.openingBalance,
    required this.movements,
    required this.periodInflows,
    required this.periodOutflows,
    required this.closingBalance,
    required this.receiptsTotal,
    required this.paymentsTotal,
    required this.transfersInTotal,
    required this.transfersOutTotal,
    required this.expensesTotal,
    required this.drawingsTotal,
  });

  final AccountBalanceSummaryItem account;
  final BusinessDate? fromDate;
  final BusinessDate? toDate;

  /// Balance immediately prior to [fromDate].
  final PkrAmount openingBalance;

  /// Itemized movements within [fromDate] to [toDate].
  final List<DetailedAccountMovementItem> movements;

  /// Total money in (Debits) in period.
  final PkrAmount periodInflows;

  /// Total money out (Credits) in period.
  final PkrAmount periodOutflows;

  /// Closing balance = openingBalance + periodInflows - periodOutflows.
  final PkrAmount closingBalance;

  // Breakdown by movement category
  final PkrAmount receiptsTotal;
  final PkrAmount paymentsTotal;
  final PkrAmount transfersInTotal;
  final PkrAmount transfersOutTotal;
  final PkrAmount expensesTotal;
  final PkrAmount drawingsTotal;
}
