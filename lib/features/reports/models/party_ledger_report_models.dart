import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';

/// Filter criteria for the Unified Party Ledger Report (CT-072 / Screen 35).
///
/// Invariants (CT-072 Acceptance, AGENTS.md):
/// - Scoped by accounting date range or all-time history.
/// - Allows filtering to a specific party or inspecting dealership-wide party balances.
/// - Value equality implemented for safe Riverpod family provider reactivity.
class PartyLedgerReportFilter {
  const PartyLedgerReportFilter({
    this.partyId,
    this.fromDate,
    this.toDate,
    this.roleFilter = 'all', // 'all', 'customer', 'supplier'
    this.searchQuery,
  });

  final PartyId? partyId;
  final BusinessDate? fromDate;
  final BusinessDate? toDate;
  final String roleFilter;
  final String? searchQuery;

  PartyLedgerReportFilter copyWith({
    PartyId? partyId,
    bool clearParty = false,
    BusinessDate? fromDate,
    BusinessDate? toDate,
    bool clearDates = false,
    String? roleFilter,
    String? searchQuery,
  }) {
    return PartyLedgerReportFilter(
      partyId: clearParty ? null : (partyId ?? this.partyId),
      fromDate: clearDates ? null : (fromDate ?? this.fromDate),
      toDate: clearDates ? null : (toDate ?? this.toDate),
      roleFilter: roleFilter ?? this.roleFilter,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PartyLedgerReportFilter &&
          runtimeType == other.runtimeType &&
          partyId == other.partyId &&
          fromDate == other.fromDate &&
          toDate == other.toDate &&
          roleFilter == other.roleFilter &&
          searchQuery == other.searchQuery;

  @override
  int get hashCode =>
      Object.hash(partyId, fromDate, toDate, roleFilter, searchQuery);
}

/// Summary item of a party's unified signed balance and period turnover (CT-072).
class PartyBalanceSummaryItem {
  const PartyBalanceSummaryItem({
    required this.partyId,
    required this.partyName,
    this.phone,
    this.address,
    required this.isCustomer,
    required this.isSupplier,
    required this.totalDebits,
    required this.totalCredits,
    required this.signedBalance,
    this.lastActivityDate,
  });

  final PartyId partyId;
  final String partyName;
  final String? phone;
  final String? address;
  final bool isCustomer;
  final bool isSupplier;

  /// Debits (+) = Sales billed to customer, payments made to supplier, debit adjustments.
  final PkrAmount totalDebits;

  /// Credits (-) = Purchases recorded from supplier, receipts received from customer, credit adjustments.
  final PkrAmount totalCredits;

  /// Single unified signed balance: Positive (+) = Receivable, Negative (-) = Payable, Zero (0) = Settled.
  final PkrAmount signedBalance;

  final BusinessDate? lastActivityDate;

  bool get isReceivable => signedBalance.isPositive;
  bool get isPayable => signedBalance.isNegative;
  bool get isSettled => signedBalance.isZero;

  String get roleLabel {
    if (isCustomer && isSupplier) return 'Customer & Supplier';
    if (isCustomer) return 'Customer';
    if (isSupplier) return 'Supplier';
    return 'Party';
  }
}

/// Itemized line entry in a party's detailed statement.
class DetailedPartyLedgerEntry {
  const DetailedPartyLedgerEntry({
    required this.lineId,
    required this.entryId,
    required this.operationId,
    required this.accountingDate,
    required this.description,
    this.dealNumber,
    this.saleDealId,
    this.soldWeight,
    this.purchasedWeight,
    this.ratePerMt,
    required this.debit,
    required this.credit,
    required this.signedEffect,
    required this.runningSignedBalance,
    required this.createdAt,
  });

  final String lineId;
  final String entryId;
  final String operationId;
  final String accountingDate;
  final String description;
  final String? dealNumber;
  final DealId? saleDealId;

  /// Recorded trade details, present only on the matching posted trade row.
  /// Receipt, payment, adjustment, and reversal movements do not infer weight.
  final WeightMt? soldWeight;
  final WeightMt? purchasedWeight;
  final RatePerMt? ratePerMt;

  /// Debit (+) amount.
  final PkrAmount debit;

  /// Credit (-) amount.
  final PkrAmount credit;

  /// Signed net effect = Debit - Credit.
  final PkrAmount signedEffect;

  /// Deterministic running signed balance at this line.
  final PkrAmount runningSignedBalance;

  final DateTime createdAt;
}

/// Authoritative detailed ledger statement for a specific party over a period window (CT-072).
class PartyDetailedLedgerStatement {
  const PartyDetailedLedgerStatement({
    required this.partyId,
    required this.partyName,
    this.phone,
    this.address,
    required this.isCustomer,
    required this.isSupplier,
    this.fromDate,
    this.toDate,
    required this.openingSignedBalance,
    required this.entries,
    required this.periodDebits,
    required this.periodCredits,
    required this.closingSignedBalance,
    this.totalPurchasedWeight = const WeightMt.zero(),
    this.totalSoldWeight = const WeightMt.zero(),
  });

  final PartyId partyId;
  final String partyName;
  final String? phone;
  final String? address;
  final bool isCustomer;
  final bool isSupplier;

  final BusinessDate? fromDate;
  final BusinessDate? toDate;

  /// Signed balance immediately prior to [fromDate].
  final PkrAmount openingSignedBalance;

  /// Itemized ledger entries within the statement window [fromDate] to [toDate].
  final List<DetailedPartyLedgerEntry> entries;

  /// Total debits (+) in statement period.
  final PkrAmount periodDebits;

  /// Total credits (-) in statement period.
  final PkrAmount periodCredits;

  /// Net closing signed balance at end of statement period.
  final PkrAmount closingSignedBalance;
  final WeightMt totalPurchasedWeight;
  final WeightMt totalSoldWeight;

  bool get isReceivable => closingSignedBalance.isPositive;
  bool get isPayable => closingSignedBalance.isNegative;
  bool get isSettled => closingSignedBalance.isZero;

  String get roleLabel {
    if (isCustomer && isSupplier) return 'Customer & Supplier';
    if (isCustomer) return 'Customer';
    if (isSupplier) return 'Supplier';
    return 'Party';
  }
}

/// Dealership-wide KPI summary for the party ledger report (CT-072).
class DealershipPartyLedgerSummary {
  const DealershipPartyLedgerSummary({
    required this.totalPartiesCount,
    required this.totalReceivables,
    required this.totalPayables,
    required this.netDealershipPosition,
    required this.receivablePartiesCount,
    required this.payablePartiesCount,
    required this.settledPartiesCount,
  });

  final int totalPartiesCount;

  /// Total outstanding customer/party receivables owed to the dealer (sum of positive balances).
  final PkrAmount totalReceivables;

  /// Total outstanding supplier payables owed by the dealer (sum of absolute negative balances).
  final PkrAmount totalPayables;

  /// Net Dealership Position = Total Receivables - Total Payables.
  final PkrAmount netDealershipPosition;

  final int receivablePartiesCount;
  final int payablePartiesCount;
  final int settledPartiesCount;

  static const empty = DealershipPartyLedgerSummary(
    totalPartiesCount: 0,
    totalReceivables: PkrAmount.zero(),
    totalPayables: PkrAmount.zero(),
    netDealershipPosition: PkrAmount.zero(),
    receivablePartiesCount: 0,
    payablePartiesCount: 0,
    settledPartiesCount: 0,
  );

  factory DealershipPartyLedgerSummary.fromPartyItems(
    List<PartyBalanceSummaryItem> items,
  ) {
    var receivablesPaisa = 0;
    var payablesPaisa = 0;
    var recCount = 0;
    var payCount = 0;
    var setCount = 0;

    for (final item in items) {
      if (item.isReceivable) {
        receivablesPaisa += item.signedBalance.paisa;
        recCount++;
      } else if (item.isPayable) {
        payablesPaisa += (-item.signedBalance.paisa);
        payCount++;
      } else {
        setCount++;
      }
    }

    final netPaisa = receivablesPaisa - payablesPaisa;

    return DealershipPartyLedgerSummary(
      totalPartiesCount: items.length,
      totalReceivables: PkrAmount.fromPaisa(receivablesPaisa),
      totalPayables: PkrAmount.fromPaisa(payablesPaisa),
      netDealershipPosition: PkrAmount.fromPaisa(netPaisa),
      receivablePartiesCount: recCount,
      payablePartiesCount: payCount,
      settledPartiesCount: setCount,
    );
  }
}
