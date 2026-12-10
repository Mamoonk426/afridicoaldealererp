import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../identity/identifiers.dart';
import '../types/business_date.dart';
import 'projections_models.dart';
import 'projections_service.dart';
import 'reconciliation_service.dart';

export 'journal_draft.dart';
export 'projections_models.dart';
export 'projections_service.dart';
export 'reconciliation_service.dart';

/// Provider for ProjectionsService.
final projectionsServiceProvider = Provider<ProjectionsService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ProjectionsService(db);
});

/// Provider for ReconciliationService.
final reconciliationServiceProvider = Provider<ReconciliationService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ReconciliationService(db);
});

/// Reactive stream provider for a party's unified signed balance.
final partyBalanceProvider =
    StreamProvider.family<PartyBalanceProjection, PartyId>((ref, partyId) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchPartyBalance(partyId);
    });

/// Reactive stream provider of signed net balances for all parties, keyed by lowercase UUID.
final allPartyBalancesStreamProvider =
    StreamProvider<Map<String, PartyBalanceProjection>>((ref) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchAllPartyBalances();
    });

/// Reactive stream provider for a party's detailed unified ledger statement (CT-043).
final partyLedgerStatementStreamProvider =
    StreamProvider.family<PartyLedgerStatement, PartyId>((ref, partyId) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchPartyLedgerStatement(partyId);
    });

/// Reactive stream provider for an owned account balance.
final accountBalanceProvider =
    StreamProvider.family<AccountBalanceProjection, AccountId>((
      ref,
      accountId,
    ) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchAccountBalance(accountId);
    });

/// Filter parameters for querying an owned bank or cash account statement.
@immutable
class AccountStatementFilter {
  const AccountStatementFilter({
    required this.accountId,
    this.fromDate,
    this.toDate,
  });

  final AccountId accountId;
  final BusinessDate? fromDate;
  final BusinessDate? toDate;

  AccountStatementFilter copyWith({
    AccountId? accountId,
    BusinessDate? fromDate,
    bool clearFromDate = false,
    BusinessDate? toDate,
    bool clearToDate = false,
  }) {
    return AccountStatementFilter(
      accountId: accountId ?? this.accountId,
      fromDate: clearFromDate ? null : (fromDate ?? this.fromDate),
      toDate: clearToDate ? null : (toDate ?? this.toDate),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccountStatementFilter &&
          accountId == other.accountId &&
          fromDate == other.fromDate &&
          toDate == other.toDate;

  @override
  int get hashCode => Object.hash(accountId, fromDate, toDate);
}

/// Reactive stream provider for an owned account's detailed ledger statement (CT-058 / Screen 18).
final accountStatementStreamProvider =
    StreamProvider.family<AccountStatement, AccountStatementFilter>((
      ref,
      filter,
    ) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchAccountStatement(
        filter.accountId,
        fromDate: filter.fromDate,
        toDate: filter.toDate,
      );
    });

/// Reactive stream provider for virtual inventory position.
final virtualInventoryProvider = StreamProvider<VirtualInventoryProjection>((
  ref,
) {
  final service = ref.watch(projectionsServiceProvider);
  return service.watchVirtualInventoryPosition();
});

/// Future provider for a deal's payment collection status.
final dealPaymentStatusProvider =
    FutureProvider.family<DealPaymentStatusProjection, DealId>((ref, dealId) {
      final service = ref.watch(projectionsServiceProvider);
      return service.getDealPaymentStatus(dealId);
    });

/// Reactive stream provider for a deal's comprehensive payment and collection settlement (CT-046).
final dealSettlementStreamProvider =
    StreamProvider.family<DealSettlementProjection, DealId>((ref, dealId) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchDealSettlement(dealId);
    });

/// Reactive stream provider for a deal's payment collection status (CT-046).
final dealPaymentStatusStreamProvider =
    StreamProvider.family<DealPaymentStatusProjection, DealId>((ref, dealId) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchDealPaymentStatus(dealId);
    });

/// Filter parameters for date-bounded profit and loss reports (CT-059).
@immutable
class PeriodDateFilter {
  const PeriodDateFilter({this.fromDate, this.toDate});

  final BusinessDate? fromDate;
  final BusinessDate? toDate;

  PeriodDateFilter copyWith({
    BusinessDate? fromDate,
    bool clearFromDate = false,
    BusinessDate? toDate,
    bool clearToDate = false,
  }) {
    return PeriodDateFilter(
      fromDate: clearFromDate ? null : (fromDate ?? this.fromDate),
      toDate: clearToDate ? null : (toDate ?? this.toDate),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PeriodDateFilter &&
          fromDate == other.fromDate &&
          toDate == other.toDate;

  @override
  int get hashCode => Object.hash(fromDate, toDate);
}

/// Reactive stream provider for a single deal's profitability (CT-059).
final dealProfitabilityStreamProvider =
    StreamProvider.family<DealProfitabilityProjection, DealId>((ref, dealId) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchDealProfitability(dealId);
    });

/// Reactive stream provider for all deals' profitability list (CT-059 / CT-071).
final dealsProfitabilityStreamProvider =
    StreamProvider.family<List<DealProfitabilityProjection>, PeriodDateFilter>((
      ref,
      filter,
    ) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchDealsProfitability(
        fromDate: filter.fromDate,
        toDate: filter.toDate,
      );
    });

/// Reactive stream provider for period Profit & Loss / Income Statement (CT-059).
final businessProfitAndLossStreamProvider =
    StreamProvider.family<BusinessProfitAndLossProjection, PeriodDateFilter>((
      ref,
      filter,
    ) {
      final service = ref.watch(projectionsServiceProvider);
      return service.watchBusinessProfitAndLoss(
        fromDate: filter.fromDate,
        toDate: filter.toDate,
      );
    });
