import 'package:drift/drift.dart';

import '../../features/deals/models/deal_status.dart';
import '../database/app_database.dart';
import '../identity/identifiers.dart';
import '../types/business_date.dart';
import '../types/pkr_amount.dart';
import '../types/weight_mt.dart';
import 'financial_memo_display.dart';
import 'party_trade_weight_totals.dart';
import 'projections_models.dart';
import 'sale_ledger_deal_resolver.dart';
import 'supplier_settlement_helper.dart';

/// Service computing deterministic read projections directly from committed events and journals.
class ProjectionsService {
  const ProjectionsService(this._db);

  final AppDatabase _db;

  /// Computes the unified signed net balance for a party.
  ///
  /// Positive (+) = Receivable (party owes dealer money)
  /// Negative (-) = Payable / Advance position (dealer owes party money)
  /// Zero (0) = Settled
  Future<PartyBalanceProjection> getPartyBalance(PartyId partyId) async {
    final partyIdStr = partyId.value.toLowerCase();
    final lines = await (_db.select(
      _db.journalLines,
    )..where((tbl) => tbl.partyId.equals(partyIdStr))).get();

    var debits = 0;
    var credits = 0;
    for (final line in lines) {
      debits += line.debitPaisa;
      credits += line.creditPaisa;
    }

    final netPaisa = debits - credits;
    return PartyBalanceProjection(
      partyId: partyId,
      signedNetBalance: PkrAmount.fromPaisa(netPaisa),
    );
  }

  /// Streams the unified signed balance for a party, updating automatically on new postings.
  Stream<PartyBalanceProjection> watchPartyBalance(PartyId partyId) {
    final partyIdStr = partyId.value.toLowerCase();
    return (_db.select(
      _db.journalLines,
    )..where((tbl) => tbl.partyId.equals(partyIdStr))).watch().map((lines) {
      var debits = 0;
      var credits = 0;
      for (final line in lines) {
        debits += line.debitPaisa;
        credits += line.creditPaisa;
      }
      return PartyBalanceProjection(
        partyId: partyId,
        signedNetBalance: PkrAmount.fromPaisa(debits - credits),
      );
    });
  }

  /// Streams signed net balances for all parties that have journal lines,
  /// keyed by lowercase party UUID.
  Stream<Map<String, PartyBalanceProjection>> watchAllPartyBalances() {
    return (_db.select(
      _db.journalLines,
    )..where((tbl) => tbl.partyId.isNotNull())).watch().map((lines) {
      final netByParty = <String, int>{};
      for (final line in lines) {
        final partyId = line.partyId?.toLowerCase();
        if (partyId == null || partyId.isEmpty) continue;
        netByParty[partyId] =
            (netByParty[partyId] ?? 0) + (line.debitPaisa - line.creditPaisa);
      }
      return {
        for (final entry in netByParty.entries)
          entry.key: PartyBalanceProjection(
            partyId: PartyId(entry.key),
            signedNetBalance: PkrAmount.fromPaisa(entry.value),
          ),
      };
    });
  }

  /// Computes the detailed unified ledger statement with running signed balance (CT-043).
  Future<PartyLedgerStatement> getPartyLedgerStatement(PartyId partyId) async {
    final partyIdStr = partyId.value.toLowerCase();

    final query =
        (_db.select(_db.journalLines).join([
            innerJoin(
              _db.journalEntries,
              _db.journalEntries.id.equalsExp(_db.journalLines.entryId),
            ),
          ])
          ..where(_db.journalLines.partyId.equals(partyIdStr))
          ..orderBy([
            OrderingTerm.asc(_db.journalEntries.accountingDate),
            OrderingTerm.asc(_db.journalEntries.createdAt),
            OrderingTerm.asc(_db.journalLines.id),
          ]));

    final rows = await query.get();
    final tradeWeights = await partyTradeWeightTotals(_db, partyId);
    final saleDeals = await finalizedSaleDealsForParty(
      _db,
      partyId,
      rows.map((row) => row.readTable(_db.journalEntries).memo),
    );
    final purchaseDeals = await postedPurchaseDealsForParty(
      _db,
      partyId,
      rows.map((row) => row.readTable(_db.journalEntries).memo),
    );

    final entries = <PartyLedgerEntry>[];
    var runningPaisa = 0;
    var totalDebitsPaisa = 0;
    var totalCreditsPaisa = 0;

    for (final row in rows) {
      final line = row.readTable(_db.journalLines);
      final entry = row.readTable(_db.journalEntries);
      final saleDealNumber = saleDealNumberFromMemo(entry.memo);
      final saleDealId = saleDealNumber == null
          ? null
          : saleDeals[saleDealNumber];
      final purchaseDealNumber = purchaseDealNumberFromMemo(entry.memo);
      final purchaseDealId = purchaseDealNumber == null
          ? null
          : purchaseDeals[purchaseDealNumber];

      final debitPaisa = line.debitPaisa;
      final creditPaisa = line.creditPaisa;
      final signedEffectPaisa = debitPaisa - creditPaisa;

      runningPaisa += signedEffectPaisa;
      totalDebitsPaisa += debitPaisa;
      totalCreditsPaisa += creditPaisa;

      entries.add(
        PartyLedgerEntry(
          lineId: line.id,
          entryId: entry.id,
          operationId: entry.operationId,
          accountingDate: entry.accountingDate,
          entryMemo: financialMemoDisplay(entry.memo ?? ''),
          lineMemo: line.memo == null ? null : financialMemoDisplay(line.memo!),
          debit: PkrAmount.fromPaisa(debitPaisa),
          credit: PkrAmount.fromPaisa(creditPaisa),
          signedEffect: PkrAmount.fromPaisa(signedEffectPaisa),
          runningSignedBalance: PkrAmount.fromPaisa(runningPaisa),
          createdAt: entry.createdAt,
          purchaseDealId: purchaseDealId,
          purchaseDealNumber: purchaseDealId == null
              ? null
              : purchaseDealNumber,
          saleDealId: saleDealId,
          saleDealNumber: saleDealId == null ? null : saleDealNumber,
        ),
      );
    }

    return PartyLedgerStatement(
      partyId: partyId,
      entries: entries,
      totalDebits: PkrAmount.fromPaisa(totalDebitsPaisa),
      totalCredits: PkrAmount.fromPaisa(totalCreditsPaisa),
      closingSignedBalance: PkrAmount.fromPaisa(runningPaisa),
      totalPurchasedWeight: tradeWeights.purchased,
      totalSoldWeight: tradeWeights.sold,
    );
  }

  /// Streams the detailed unified ledger statement with real-time updates on any journal line change (CT-043).
  Stream<PartyLedgerStatement> watchPartyLedgerStatement(PartyId partyId) {
    final partyIdStr = partyId.value.toLowerCase();
    return (_db.select(_db.journalLines)
          ..where((tbl) => tbl.partyId.equals(partyIdStr)))
        .watch()
        .asyncMap((_) => getPartyLedgerStatement(partyId));
  }

  /// Computes the current balance of an owned financial account (Cash in Hand or Bank Account).
  ///
  /// For owned asset accounts: Balance = Total Debits - Total Credits.
  Future<AccountBalanceProjection> getAccountBalance(
    AccountId accountId,
  ) async {
    final accountIdStr = accountId.value.toLowerCase();

    final acc =
        await (_db.select(_db.bankAccounts)..where(
              (tbl) =>
                  tbl.id.lower().equals(accountIdStr) |
                  tbl.id.equals(accountId.value),
            ))
            .getSingleOrNull() ??
        await (_db.select(_db.bankAccounts)..where(
              (tbl) =>
                  tbl.isSystemCash.equals(true) |
                  tbl.accountType.equals('CASH'),
            ))
            .getSingleOrNull();

    final resolvedId = acc?.id ?? accountId.value;
    final resolvedIdLower = resolvedId.toLowerCase();

    final lines =
        await (_db.select(_db.journalLines)..where(
              (tbl) =>
                  tbl.accountId.lower().equals(accountIdStr) |
                  tbl.accountId.lower().equals(resolvedIdLower) |
                  tbl.accountId.equals(resolvedId) |
                  tbl.accountId.equals(accountId.value),
            ))
            .get();

    var debits = 0;
    var credits = 0;
    for (final line in lines) {
      debits += line.debitPaisa;
      credits += line.creditPaisa;
    }

    final balancePaisa = debits - credits;
    return AccountBalanceProjection(
      accountId: accountId,
      currentBalance: PkrAmount.fromPaisa(balancePaisa),
    );
  }

  /// Streams the current balance of an owned account.
  Stream<AccountBalanceProjection> watchAccountBalance(AccountId accountId) {
    return _db
        .select(_db.journalLines)
        .watch()
        .asyncMap((_) => getAccountBalance(accountId));
  }

  /// Computes the authoritative running ledger statement for an owned bank or cash account (CT-058 / Screen 18).
  ///
  /// Invariants:
  /// - Actual posted money movements only (opening balance, receipts, payments, transfers, expenses, drawings).
  /// - Balance = Opening Balance + Debits (Money In) - Credits (Money Out).
  /// - Source and destination transfers are clearly linked.
  /// - Does not use sales revenue as cash balance.
  Future<AccountStatement> getAccountStatement(
    AccountId accountId, {
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) async {
    final accountIdStr = accountId.value.toLowerCase();

    final acc =
        await (_db.select(_db.bankAccounts)..where(
              (tbl) =>
                  tbl.id.lower().equals(accountIdStr) |
                  tbl.id.equals(accountId.value),
            ))
            .getSingleOrNull() ??
        await (_db.select(_db.bankAccounts)..where(
              (tbl) =>
                  tbl.isSystemCash.equals(true) |
                  tbl.accountType.equals('CASH'),
            ))
            .getSingleOrNull();

    final resolvedId = acc?.id ?? accountId.value;
    final resolvedIdLower = resolvedId.toLowerCase();

    final query =
        (_db.select(_db.journalLines).join([
            innerJoin(
              _db.journalEntries,
              _db.journalEntries.id.equalsExp(_db.journalLines.entryId),
            ),
          ])
          ..where(
            _db.journalLines.accountId.lower().equals(accountIdStr) |
                _db.journalLines.accountId.lower().equals(resolvedIdLower) |
                _db.journalLines.accountId.equals(resolvedId) |
                _db.journalLines.accountId.equals(accountId.value),
          )
          ..orderBy([
            OrderingTerm.asc(_db.journalEntries.accountingDate),
            OrderingTerm.asc(_db.journalEntries.createdAt),
            OrderingTerm.asc(_db.journalLines.id),
          ]));

    final rows = await query.get();

    // Collect entry IDs to resolve linked counterparties and transfer counterpart accounts
    final entryIds = rows
        .map((r) => r.readTable(_db.journalEntries).id)
        .toSet();
    final companionLines = entryIds.isEmpty
        ? <JournalLine>[]
        : await (_db.select(
            _db.journalLines,
          )..where((tbl) => tbl.entryId.isIn(entryIds))).get();

    // Map companion line info by entryId
    final entryPartyIds = <String, String>{};
    final entryCounterAccountIds = <String, String>{};

    for (final line in companionLines) {
      if (line.partyId != null && !entryPartyIds.containsKey(line.entryId)) {
        entryPartyIds[line.entryId] = line.partyId!;
      }
      if (line.accountId != null &&
          line.accountId != accountIdStr &&
          !entryCounterAccountIds.containsKey(line.entryId)) {
        entryCounterAccountIds[line.entryId] = line.accountId!;
      }
    }

    // Preload party names
    final partyNames = <String, String>{};
    if (entryPartyIds.isNotEmpty) {
      final parties = await (_db.select(
        _db.parties,
      )..where((tbl) => tbl.id.isIn(entryPartyIds.values.toSet()))).get();
      for (final p in parties) {
        partyNames[p.id] = p.name;
      }
    }

    // Preload counter account labels
    final accountLabels = <String, String>{};
    if (entryCounterAccountIds.isNotEmpty) {
      final accounts =
          await (_db.select(_db.bankAccounts)..where(
                (tbl) => tbl.id.isIn(entryCounterAccountIds.values.toSet()),
              ))
              .get();
      for (final a in accounts) {
        accountLabels[a.id] = a.accountLabel;
      }
    }

    var openingPaisa = 0;
    var totalDebitsPaisa = 0;
    var totalCreditsPaisa = 0;
    final entries = <AccountStatementEntry>[];

    final fromDateStr = fromDate?.formatIso();
    final toDateStr = toDate?.formatIso();

    var runningPaisa = 0;

    for (final row in rows) {
      final line = row.readTable(_db.journalLines);
      final entry = row.readTable(_db.journalEntries);
      final entryDate = entry.accountingDate;

      final debit = PkrAmount.fromPaisa(line.debitPaisa);
      final credit = PkrAmount.fromPaisa(line.creditPaisa);
      final netMovement = PkrAmount.fromPaisa(
        line.debitPaisa - line.creditPaisa,
      );

      // Prior to fromDate: contributes to opening balance
      if (fromDateStr != null && entryDate.compareTo(fromDateStr) < 0) {
        openingPaisa += netMovement.paisa;
        runningPaisa += netMovement.paisa;
        continue;
      }

      // After toDate: exclude from this statement window
      if (toDateStr != null && entryDate.compareTo(toDateStr) > 0) {
        continue;
      }

      runningPaisa += netMovement.paisa;
      totalDebitsPaisa += line.debitPaisa;
      totalCreditsPaisa += line.creditPaisa;

      final pId = entryPartyIds[entry.id];
      final cAccId = entryCounterAccountIds[entry.id];

      entries.add(
        AccountStatementEntry(
          lineId: line.id,
          entryId: entry.id,
          operationId: entry.operationId,
          accountingDate: entry.accountingDate,
          entryMemo: financialMemoDisplay(entry.memo ?? 'Account movement'),
          lineMemo: line.memo == null ? null : financialMemoDisplay(line.memo!),
          partyId: pId == null ? null : PartyId(pId),
          partyName: pId == null ? null : partyNames[pId],
          counterAccountId: cAccId == null ? null : AccountId(cAccId),
          counterAccountLabel: cAccId == null ? null : accountLabels[cAccId],
          debit: debit,
          credit: credit,
          netMovement: netMovement,
          runningBalance: PkrAmount.fromPaisa(runningPaisa),
          createdAt: entry.createdAt,
        ),
      );
    }

    final closingPaisa = openingPaisa + totalDebitsPaisa - totalCreditsPaisa;

    return AccountStatement(
      accountId: accountId,
      entries: entries,
      openingBalance: PkrAmount.fromPaisa(openingPaisa),
      totalDebits: PkrAmount.fromPaisa(totalDebitsPaisa),
      totalCredits: PkrAmount.fromPaisa(totalCreditsPaisa),
      closingBalance: PkrAmount.fromPaisa(closingPaisa),
      fromDate: fromDate,
      toDate: toDate,
    );
  }

  /// Streams the detailed account statement with real-time updates on any journal line change (CT-058).
  Stream<AccountStatement> watchAccountStatement(
    AccountId accountId, {
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) {
    return _db
        .select(_db.journalLines)
        .watch()
        .asyncMap(
          (_) => getAccountStatement(
            accountId,
            fromDate: fromDate,
            toDate: toDate,
          ),
        );
  }

  /// Computes the current active virtual coal inventory positions and matched cost basis.
  Future<VirtualInventoryProjection> getVirtualInventoryPosition() async {
    final unreleasedLots = await (_db.select(
      _db.virtualInventoryLots,
    )..where((tbl) => tbl.isReleased.equals(false))).get();

    var totalKg = 0;
    var totalCostPaisa = 0;

    for (final lot in unreleasedLots) {
      totalKg += lot.weightKg;
      totalCostPaisa += lot.costBasisPaisa;
    }

    return VirtualInventoryProjection(
      totalWeight: WeightMt.fromKg(totalKg),
      totalCostBasis: PkrAmount.fromPaisa(totalCostPaisa),
      activeLotsCount: unreleasedLots.length,
    );
  }

  /// Streams the virtual inventory position.
  Stream<VirtualInventoryProjection> watchVirtualInventoryPosition() {
    return (_db.select(
      _db.virtualInventoryLots,
    )..where((tbl) => tbl.isReleased.equals(false))).watch().map((lots) {
      var totalKg = 0;
      var totalCostPaisa = 0;

      for (final lot in lots) {
        totalKg += lot.weightKg;
        totalCostPaisa += lot.costBasisPaisa;
      }

      return VirtualInventoryProjection(
        totalWeight: WeightMt.fromKg(totalKg),
        totalCostBasis: PkrAmount.fromPaisa(totalCostPaisa),
        activeLotsCount: lots.length,
      );
    });
  }

  /// Computes the deal-level payment status strictly from explicitly deal-referenced payments.
  ///
  /// Invariant (FN-04 / FN-05):
  /// - Only unreversed payments with `payment_vouchers.deal_id == deal.id` update this status.
  /// - Unreferenced payments never alter individual deal statuses.
  Future<DealPaymentStatusProjection> getDealPaymentStatus(
    DealId dealId,
  ) async {
    final dealIdStr = dealId.value.toLowerCase();

    // 1. Get billable sale total
    final sale =
        await (_db.select(_db.sales)..where(
              (tbl) =>
                  tbl.dealId.equals(dealIdStr) & tbl.status.equals('finalized'),
            ))
            .getSingleOrNull();
    final billablePaisa = sale?.totalAmountPaisa ?? 0;

    // 2. Sum explicitly linked unreversed receipts
    final linkedReceipts =
        await (_db.select(_db.paymentVouchers)..where(
              (tbl) =>
                  tbl.dealId.equals(dealIdStr) &
                  tbl.isReversed.equals(false) &
                  tbl.voucherType.equals('party_receipt_received'),
            ))
            .get();

    var paidPaisa = 0;
    for (final receipt in linkedReceipts) {
      paidPaisa += receipt.amountPaisa;
    }

    // 3. Derive payment status
    final DealPaymentStatus status;
    if (paidPaisa == 0 || billablePaisa == 0) {
      status = DealPaymentStatus.unpaid;
    } else if (paidPaisa >= billablePaisa) {
      status = DealPaymentStatus.paid;
    } else {
      status = DealPaymentStatus.partial;
    }

    return DealPaymentStatusProjection(
      dealId: dealId,
      billableTotal: PkrAmount.fromPaisa(billablePaisa),
      totalPaid: PkrAmount.fromPaisa(paidPaisa),
      status: status,
    );
  }

  /// Streams real-time deal payment status projection.
  Stream<DealPaymentStatusProjection> watchDealPaymentStatus(DealId dealId) {
    final dealIdStr = dealId.value.toLowerCase();
    return (_db.select(_db.paymentVouchers)
          ..where((tbl) => tbl.dealId.equals(dealIdStr)))
        .watch()
        .asyncMap((_) => getDealPaymentStatus(dealId));
  }

  /// Computes the comprehensive deal settlement projection (CT-046).
  ///
  /// Invariants (FN-04 / FN-05):
  /// - Only unreversed vouchers with `payment_vouchers.deal_id == deal.id` update deal states.
  /// - Customer collection: calculated from `party_receipt_received`.
  /// - Supplier payment: calculated via [getSupplierPaidPaisaByDeal] from
  ///   `party_payment_made` where `party_id == purchase.supplier_party_id`.
  /// - Unreferenced vouchers and payments to non-supplier parties NEVER alter deal supplier status.
  Future<DealSettlementProjection> getDealSettlement(DealId dealId) async {
    final dealIdStr = dealId.value.toLowerCase();

    // 1. Get purchase payable obligation
    final purchase = await (_db.select(
      _db.purchases,
    )..where((tbl) => tbl.dealId.equals(dealIdStr))).getSingleOrNull();
    final purchasePaisa = purchase?.totalAmountPaisa ?? 0;

    // 2. Get finalized sale receivable
    final sale =
        await (_db.select(_db.sales)..where(
              (tbl) =>
                  tbl.dealId.equals(dealIdStr) & tbl.status.equals('finalized'),
            ))
            .getSingleOrNull();
    final isSaleFinalized = sale != null && sale.status == 'finalized';
    final salePaisa = isSaleFinalized ? sale.totalAmountPaisa : 0;

    // 3. Get supplier payments (filtered to deal's actual supplier) and customer receipts
    final supplierPaidMap = await getSupplierPaidPaisaByDeal(
      _db,
      dealIds: {dealIdStr},
    );
    final supplierPaidPaisa = supplierPaidMap[dealIdStr] ?? 0;

    final vouchers =
        await (_db.select(_db.paymentVouchers)..where(
              (tbl) =>
                  tbl.dealId.equals(dealIdStr) &
                  tbl.voucherType.equals('party_receipt_received') &
                  tbl.isReversed.equals(false),
            ))
            .get();

    var customerCollectedPaisa = 0;
    for (final v in vouchers) {
      customerCollectedPaisa += v.amountPaisa;
    }

    // 4. Derive supplier payment status
    final DealPaymentStatus supplierStatus;
    if (purchasePaisa == 0 || supplierPaidPaisa == 0) {
      supplierStatus = DealPaymentStatus.unpaid;
    } else if (supplierPaidPaisa >= purchasePaisa) {
      supplierStatus = DealPaymentStatus.paid;
    } else {
      supplierStatus = DealPaymentStatus.partial;
    }

    // 5. Derive customer collection status
    final DealPaymentStatus customerStatus;
    if (!isSaleFinalized || salePaisa == 0 || customerCollectedPaisa == 0) {
      customerStatus = DealPaymentStatus.unpaid;
    } else if (customerCollectedPaisa >= salePaisa) {
      customerStatus = DealPaymentStatus.paid;
    } else {
      customerStatus = DealPaymentStatus.partial;
    }

    return DealSettlementProjection(
      dealId: dealId,
      purchasePayable: PkrAmount.fromPaisa(purchasePaisa),
      supplierPaidAmount: PkrAmount.fromPaisa(supplierPaidPaisa),
      supplierPaymentStatus: supplierStatus,
      saleReceivable: PkrAmount.fromPaisa(salePaisa),
      customerCollectedAmount: PkrAmount.fromPaisa(customerCollectedPaisa),
      customerCollectionStatus: customerStatus,
    );
  }

  /// Streams real-time deal settlement projection, updating on any voucher change.
  Stream<DealSettlementProjection> watchDealSettlement(DealId dealId) {
    final dealIdStr = dealId.value.toLowerCase();
    return (_db.select(_db.paymentVouchers)
          ..where((tbl) => tbl.dealId.equals(dealIdStr)))
        .watch()
        .asyncMap((_) => getDealSettlement(dealId));
  }

  /// Computes profitability projection for a specific coal deal, including capitalized direct expenses (CT-059).
  ///
  /// Invariants:
  /// - Realized gross profit = Revenue - Total Landed COGS (Purchase Cost + Direct Expenses).
  /// - Pending deals strictly return null for revenue and gross profit (DL-06).
  Future<DealProfitabilityProjection> getDealProfitability(
    DealId dealId,
  ) async {
    final dealIdStr = dealId.value.toLowerCase();
    final deal = await (_db.select(
      _db.deals,
    )..where((tbl) => tbl.id.equals(dealIdStr))).getSingleOrNull();
    if (deal == null) {
      throw ArgumentError('Deal $dealId not found');
    }

    final purchase = await (_db.select(
      _db.purchases,
    )..where((tbl) => tbl.dealId.equals(dealIdStr))).getSingleOrNull();
    final sale =
        await (_db.select(_db.sales)..where(
              (tbl) =>
                  tbl.dealId.equals(dealIdStr) & tbl.status.equals('finalized'),
            ))
            .getSingleOrNull();

    // Query itemized direct expenses for this deal (freight, loading, weighbridge)
    final expenseLines =
        await (_db.select(_db.expenseLines).join([
              innerJoin(
                _db.expenseVouchers,
                _db.expenseVouchers.id.equalsExp(
                  _db.expenseLines.expenseVoucherId,
                ),
              ),
            ])..where(
              _db.expenseLines.dealId.equals(dealIdStr) &
                  _db.expenseVouchers.isReversed.equals(false),
            ))
            .get();

    var directExpensesPaisa = 0;
    for (final row in expenseLines) {
      final line = row.readTable(_db.expenseLines);
      directExpensesPaisa += line.amountPaisa;
    }
    final directExpenses = PkrAmount.fromPaisa(directExpensesPaisa);

    final purchaseCost = purchase != null
        ? PkrAmount.fromPaisa(purchase.totalAmountPaisa)
        : const PkrAmount.zero();
    final totalLandedCogs = purchaseCost + directExpenses;
    final purchasedWeight = purchase != null
        ? WeightMt.fromKg(purchase.purchasedWeightKg)
        : const WeightMt.zero();

    final status = DealStatus.fromDbValue(deal.status);
    final isFinalized =
        status == DealStatus.completed &&
        !deal.isReversed &&
        purchase?.status == 'posted' &&
        sale != null &&
        sale.status == 'finalized';

    if (!isFinalized || purchase == null) {
      return DealProfitabilityProjection(
        dealId: dealId,
        dealNumber: deal.dealNumber,
        status: status,
        isFinalized: false,
        purchaseDate: purchase == null
            ? null
            : BusinessDate.parse(purchase.purchaseDate),
        supplierPartyId: purchase == null
            ? null
            : PartyId(purchase.supplierPartyId),
        purchasedWeight: purchasedWeight,
        purchaseCost: purchaseCost,
        directExpenses: directExpenses,
        totalLandedCogs: totalLandedCogs,
        revenue: null,
        grossProfit: null,
        grossMarginPercent: null,
        soldWeight: null,
        weightVarianceKg: null,
        shortageMt: 0.0,
      );
    }

    final revenue = PkrAmount.fromPaisa(sale.totalAmountPaisa);
    final grossProfit = DealProfitabilityProjection.calculateTradingProfit(
      revenue: revenue,
      purchaseCost: purchaseCost,
      directExpenses: directExpenses,
    );
    final grossMarginPercent = revenue.paisa > 0
        ? (grossProfit.paisa / revenue.paisa) * 100.0
        : 0.0;
    final soldWeight = WeightMt.fromKg(sale.soldWeightKg);
    final varianceKg = sale.soldWeightKg - purchase.purchasedWeightKg;
    final shortageMt = varianceKg < 0 ? (-varianceKg) / 1000.0 : 0.0;

    return DealProfitabilityProjection(
      dealId: dealId,
      dealNumber: deal.dealNumber,
      status: status,
      isFinalized: true,
      purchaseDate: BusinessDate.parse(purchase.purchaseDate),
      saleDate: BusinessDate.parse(sale.saleDate),
      supplierPartyId: PartyId(purchase.supplierPartyId),
      customerPartyId: PartyId(sale.customerPartyId),
      purchasedWeight: purchasedWeight,
      soldWeight: soldWeight,
      purchaseCost: purchaseCost,
      directExpenses: directExpenses,
      totalLandedCogs: totalLandedCogs,
      revenue: revenue,
      grossProfit: grossProfit,
      grossMarginPercent: grossMarginPercent,
      weightVarianceKg: varianceKg,
      shortageMt: shortageMt,
    );
  }

  /// Streams deal profitability for a deal, updating on deal/expense changes.
  Stream<DealProfitabilityProjection> watchDealProfitability(DealId dealId) {
    return _watchDealProfitInputs().asyncMap(
      (_) => _db.transaction(() => getDealProfitability(dealId)),
    );
  }

  /// Computes profitability projections for multiple deals with optional date filtering.
  Future<List<DealProfitabilityProjection>> getDealsProfitability({
    BusinessDate? fromDate,
    BusinessDate? toDate,
    bool onlyFinalized = false,
  }) async {
    final deals =
        await (_db.select(_db.deals)
              ..where((tbl) => tbl.isReversed.equals(false))
              ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
            .get();

    final result = <DealProfitabilityProjection>[];
    for (final deal in deals) {
      final p = await getDealProfitability(DealId(deal.id));
      if (onlyFinalized && !p.isFinalized) continue;

      if (fromDate != null || toDate != null) {
        final refDate = p.saleDate ?? p.purchaseDate;
        if (refDate != null) {
          if (fromDate != null && refDate.isBefore(fromDate)) continue;
          if (toDate != null && refDate.isAfter(toDate)) continue;
        }
      }

      result.add(p);
    }
    return result;
  }

  /// Streams deals profitability list with real-time updates.
  Stream<List<DealProfitabilityProjection>> watchDealsProfitability({
    BusinessDate? fromDate,
    BusinessDate? toDate,
    bool onlyFinalized = false,
  }) {
    return _watchDealProfitInputs().asyncMap(
      (_) => _db.transaction(
        () => getDealsProfitability(
          fromDate: fromDate,
          toDate: toDate,
          onlyFinalized: onlyFinalized,
        ),
      ),
    );
  }

  Stream<List<QueryRow>> _watchDealProfitInputs() => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {
          _db.deals,
          _db.purchases,
          _db.sales,
          _db.expenseVouchers,
          _db.expenseLines,
        },
      )
      .watch();

  /// Computes period Profit & Loss / Income Statement projection (CT-059).
  ///
  /// Invariants:
  /// - Realized Revenue from finalized sales in period.
  /// - COGS = Coal Purchase Cost + Direct Landed Expenses released upon sale in this period.
  /// - Prior month purchase cost is recognized in COGS only when the sale is completed (DL-06).
  /// - General Operating Overhead deducted from operating profit.
  /// - Owner Drawings are direct equity distributions, strictly excluded from operating profit.
  /// - Pending deals remain virtual inventory, excluded from revenue and net profit.
  Future<BusinessProfitAndLossProjection> getBusinessProfitAndLoss({
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) async {
    final fromDateStr = fromDate?.formatIso();
    final toDateStr = toDate?.formatIso();

    // Use exactly the same eligible sales and full-cost amounts as deal reports.
    final finalizedDeals = await getDealsProfitability(
      fromDate: fromDate,
      toDate: toDate,
      onlyFinalized: true,
    );
    var totalRevenuePaisa = 0;
    var soldCoalCostPaisa = 0;
    var directExpensesCogsPaisa = 0;
    var shortageCogsAdjustmentPaisa = 0;
    final reversedJournalEntryIds = await _reversedJournalEntryIds();

    for (final deal in finalizedDeals) {
      totalRevenuePaisa += deal.revenue!.paisa;
      soldCoalCostPaisa += deal.purchaseCost.paisa;
      directExpensesCogsPaisa += deal.directExpenses.paisa;
      final dealNumber = deal.dealNumber;
      // Check if shortage was recognized and reclassified out of COGS on this deal (OP-05)
      final reclassedCogsRows =
          await (_db.select(_db.journalLines).join([
                innerJoin(
                  _db.journalEntries,
                  _db.journalEntries.id.equalsExp(_db.journalLines.entryId),
                ),
              ])..where(
                _db.journalEntries.isReversed.equals(false) &
                    _db.journalLines.accountType.equals('expense') &
                    _db.journalLines.creditPaisa.isBiggerThanValue(0) &
                    (_db.journalEntries.memo.like('%shortage%') |
                        _db.journalEntries.memo.like('%Shortage%')),
              ))
              .get();
      for (final r in reclassedCogsRows) {
        final entry = r.readTable(_db.journalEntries);
        if (reversedJournalEntryIds.contains(entry.id)) continue;
        final memo = entry.memo ?? '';
        if (memo.contains(deal.dealId.value) ||
            (dealNumber.isNotEmpty && memo.contains(dealNumber))) {
          shortageCogsAdjustmentPaisa += r
              .readTable(_db.journalLines)
              .creditPaisa;
        }
      }
      // When shortage was approved before sale, its voucher credited
      // inventory instead of COGS. That cost was never part of sale COGS.
      final preSaleShortageRows =
          await (_db.select(_db.journalLines).join([
                innerJoin(
                  _db.journalEntries,
                  _db.journalEntries.id.equalsExp(_db.journalLines.entryId),
                ),
              ])..where(
                _db.journalEntries.isReversed.equals(false) &
                    _db.journalLines.accountType.equals('asset') &
                    _db.journalLines.creditPaisa.isBiggerThanValue(0) &
                    _db.journalLines.memo.like(
                      'Reduce virtual inventory for transit shortage: %',
                    ),
              ))
              .get();
      for (final row in preSaleShortageRows) {
        final entry = row.readTable(_db.journalEntries);
        if (reversedJournalEntryIds.contains(entry.id)) continue;
        if (dealNumber.isNotEmpty &&
            row.readTable(_db.journalLines).memo?.endsWith(dealNumber) ==
                true) {
          shortageCogsAdjustmentPaisa += row
              .readTable(_db.journalLines)
              .creditPaisa;
        }
      }
    }

    final coalPurchaseCogsPaisa =
        soldCoalCostPaisa - shortageCogsAdjustmentPaisa;
    final totalCogsPaisa = coalPurchaseCogsPaisa + directExpensesCogsPaisa;
    final grossProfitPaisa = totalRevenuePaisa - totalCogsPaisa;
    final grossMarginPercent = totalRevenuePaisa > 0
        ? (grossProfitPaisa / totalRevenuePaisa) * 100.0
        : 0.0;

    // 2. General Operating Overhead (dealId is NULL)
    var genExpenseQuery =
        _db.select(_db.expenseLines).join([
          innerJoin(
            _db.expenseVouchers,
            _db.expenseVouchers.id.equalsExp(_db.expenseLines.expenseVoucherId),
          ),
        ])..where(
          _db.expenseLines.dealId.isNull() &
              _db.expenseVouchers.isReversed.equals(false),
        );

    if (fromDateStr != null) {
      genExpenseQuery = genExpenseQuery
        ..where(
          _db.expenseVouchers.expenseDate.isBiggerOrEqualValue(fromDateStr),
        );
    }
    if (toDateStr != null) {
      genExpenseQuery = genExpenseQuery
        ..where(
          _db.expenseVouchers.expenseDate.isSmallerOrEqualValue(toDateStr),
        );
    }
    final genExpenseRows = await genExpenseQuery.get();

    var genExpensesPaisa = 0;
    for (final row in genExpenseRows) {
      genExpensesPaisa += row.readTable(_db.expenseLines).amountPaisa;
    }

    // 3. Recognized Shortage Loss (attributable physical losses) (CT-059, CT-064)
    var shortageLossQuery =
        _db.select(_db.journalLines).join([
          innerJoin(
            _db.journalEntries,
            _db.journalEntries.id.equalsExp(_db.journalLines.entryId),
          ),
        ])..where(
          _db.journalEntries.isReversed.equals(false) &
              _db.journalLines.accountType.equals('expense') &
              _db.journalLines.debitPaisa.isBiggerThanValue(0) &
              (_db.journalEntries.memo.like('%Shortage%') |
                  _db.journalEntries.memo.like('%shortage%') |
                  _db.journalLines.memo.like('%Shortage%') |
                  _db.journalLines.memo.like('%shortage%')),
        );
    if (fromDateStr != null) {
      shortageLossQuery = shortageLossQuery
        ..where(
          _db.journalEntries.accountingDate.isBiggerOrEqualValue(fromDateStr),
        );
    }
    if (toDateStr != null) {
      shortageLossQuery = shortageLossQuery
        ..where(
          _db.journalEntries.accountingDate.isSmallerOrEqualValue(toDateStr),
        );
    }
    final shortageLossRows = await shortageLossQuery.get();
    var recognizedShortageLossPaisa = 0;
    for (final row in shortageLossRows) {
      final entry = row.readTable(_db.journalEntries);
      if (reversedJournalEntryIds.contains(entry.id)) continue;
      recognizedShortageLossPaisa += row.readTable(_db.journalLines).debitPaisa;
    }

    // 4. Net Operating Profit
    final netOperatingProfitPaisa =
        grossProfitPaisa - genExpensesPaisa - recognizedShortageLossPaisa;
    final netMarginPercent = totalRevenuePaisa > 0
        ? (netOperatingProfitPaisa / totalRevenuePaisa) * 100.0
        : 0.0;

    // 5. Owner Drawings (STRICT INVARIANT: Equity movement, excluded from operating overhead and profit)
    var drawingQuery = _db.select(_db.paymentVouchers)
      ..where(
        (tbl) =>
            tbl.voucherType.equals('owner_drawing') &
            tbl.isReversed.equals(false),
      );
    if (fromDateStr != null) {
      drawingQuery = drawingQuery
        ..where((tbl) => tbl.paymentDate.isBiggerOrEqualValue(fromDateStr));
    }
    if (toDateStr != null) {
      drawingQuery = drawingQuery
        ..where((tbl) => tbl.paymentDate.isSmallerOrEqualValue(toDateStr));
    }
    final drawingRows = await drawingQuery.get();

    var ownerDrawingsPaisa = 0;
    for (final d in drawingRows) {
      ownerDrawingsPaisa += d.amountPaisa;
    }

    // 6. Active Unsold Virtual Inventory
    final unreleasedLots = await (_db.select(
      _db.virtualInventoryLots,
    )..where((tbl) => tbl.isReleased.equals(false))).get();
    var unsoldInventoryCostPaisa = 0;
    for (final lot in unreleasedLots) {
      unsoldInventoryCostPaisa += lot.costBasisPaisa;
    }

    // 7. Pending Deals count
    final pendingDeals =
        await (_db.select(_db.deals)..where(
              (tbl) =>
                  (tbl.status.equals(DealStatus.pendingSale.dbValue) |
                      tbl.status.equals(DealStatus.pendingSale.name)) &
                  tbl.isReversed.equals(false),
            ))
            .get();

    return BusinessProfitAndLossProjection(
      fromDate: fromDate,
      toDate: toDate,
      totalRevenue: PkrAmount.fromPaisa(totalRevenuePaisa),
      coalPurchaseCogs: PkrAmount.fromPaisa(coalPurchaseCogsPaisa),
      directExpensesCogs: PkrAmount.fromPaisa(directExpensesCogsPaisa),
      totalCogs: PkrAmount.fromPaisa(totalCogsPaisa),
      grossProfit: PkrAmount.fromPaisa(grossProfitPaisa),
      grossMarginPercent: grossMarginPercent,
      generalOperatingExpenses: PkrAmount.fromPaisa(genExpensesPaisa),
      recognizedShortageLoss: PkrAmount.fromPaisa(recognizedShortageLossPaisa),
      netOperatingProfit: PkrAmount.fromPaisa(netOperatingProfitPaisa),
      netMarginPercent: netMarginPercent,
      ownerDrawings: PkrAmount.fromPaisa(ownerDrawingsPaisa),
      unsoldInventoryCostBasis: PkrAmount.fromPaisa(unsoldInventoryCostPaisa),
      finalizedDealsCount: finalizedDeals.length,
      shortageCogsAdjustment: PkrAmount.fromPaisa(shortageCogsAdjustmentPaisa),
      pendingDealsCount: pendingDeals.length,
    );
  }

  Future<Set<String>> _reversedJournalEntryIds() async {
    final rows =
        await (_db.selectOnly(_db.journalEntries)
              ..addColumns([_db.journalEntries.reversalOfEntryId])
              ..where(_db.journalEntries.reversalOfEntryId.isNotNull()))
            .get();
    return rows
        .map((row) => row.read(_db.journalEntries.reversalOfEntryId))
        .whereType<String>()
        .toSet();
  }

  /// Streams period Profit & Loss with real-time updates.
  Stream<BusinessProfitAndLossProjection> watchBusinessProfitAndLoss({
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) {
    return _db
        .customSelect(
          'SELECT 1',
          readsFrom: {
            _db.sales,
            _db.purchases,
            _db.deals,
            _db.expenseVouchers,
            _db.expenseLines,
            _db.journalEntries,
            _db.journalLines,
            _db.virtualInventoryLots,
            _db.paymentVouchers,
          },
        )
        .watch()
        .asyncMap(
          (_) => _db.transaction(
            () => getBusinessProfitAndLoss(fromDate: fromDate, toDate: toDate),
          ),
        );
  }
}
