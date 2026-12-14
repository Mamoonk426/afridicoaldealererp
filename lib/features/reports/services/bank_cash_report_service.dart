import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/database/app_database.dart' hide DealerProfile;
import '../../../core/identity/identifiers.dart';
import '../../../core/pdf/pdf_theme.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../settings/models/dealer_profile.dart';
import '../models/bank_cash_report_models.dart';

/// Pure read-only service for generating Bank & Cash reports and exports (CT-073).
///
/// Invariants (CT-058 / CT-073 Acceptance, AGENTS.md):
/// - Owned account statements calculated strictly from immutable double-entry journal movements.
/// - Sales revenue is never inferred or substituted as cash balance.
/// - Internal transfers move funds between owned accounts with net 0 impact across dealership;
///   strictly excluded from revenue and expense totals.
/// - Owner drawings reduce equity and liquid funds; strictly excluded from operating expenses.
/// - Pure read-only service with zero financial side effects or ledger writes.
class BankCashReportService {
  BankCashReportService({required this.db});

  final AppDatabase db;

  /// Fetches consolidated dealership liquid funds summary and per-account balances.
  Future<
    ({
      List<AccountBalanceSummaryItem> accounts,
      DealershipLiquidFundsSummary summary,
    })
  >
  getDealershipLiquidFundsSummary([
    BankCashReportFilter filter = const BankCashReportFilter(),
  ]) async {
    final activeAccounts =
        await (db.select(db.bankAccounts)
              ..where((tbl) => tbl.archivedAt.isNull())
              ..orderBy([(tbl) => OrderingTerm.asc(tbl.accountLabel)]))
            .get();

    final fromDateStr = filter.fromDate?.formatIso();
    final toDateStr = filter.toDate?.formatIso();

    final accountSummaries = <AccountBalanceSummaryItem>[];

    var totalCashInHandPaisa = 0;
    var totalBankBalancesPaisa = 0;
    var grandTotalLiquidFundsPaisa = 0;

    var periodExternalInflowsPaisa = 0;
    var periodExternalOutflowsPaisa = 0;
    var periodInternalTransfersPaisa = 0;
    var periodOwnerDrawingsPaisa = 0;

    // Preload internal transfer and owner drawing operation IDs to isolate them
    final transferVouchers =
        await (db.select(db.paymentVouchers)..where(
              (tbl) =>
                  tbl.voucherType.equals('internal_transfer') &
                  tbl.isReversed.equals(false),
            ))
            .get();
    final transferOpIds = transferVouchers.map((v) => v.operationId).toSet();

    final drawings = await (db.select(
      db.ownerDrawings,
    )..where((tbl) => tbl.isReversed.equals(false))).get();
    final drawingOpIds = drawings.map((d) => d.operationId).toSet();

    for (final acc in activeAccounts) {
      final query =
          (db.select(db.journalLines).join([
              innerJoin(
                db.journalEntries,
                db.journalEntries.id.equalsExp(db.journalLines.entryId),
              ),
            ])
            ..where(db.journalLines.accountId.equals(acc.id))
            ..orderBy([
              OrderingTerm.asc(db.journalEntries.accountingDate),
              OrderingTerm.asc(db.journalEntries.createdAt),
              OrderingTerm.asc(db.journalLines.id),
            ]));

      final rows = await query.get();

      var openingPaisa = 0;
      var periodInflowsPaisa = 0;
      var periodOutflowsPaisa = 0;
      var closingPaisa = 0;
      var movementCount = 0;

      for (final row in rows) {
        final line = row.readTable(db.journalLines);
        final entry = row.readTable(db.journalEntries);
        final entryDate = entry.accountingDate;

        final debitPaisa = line.debitPaisa;
        final creditPaisa = line.creditPaisa;
        final netPaisa = debitPaisa - creditPaisa;

        // Prior to fromDate: contributes to opening balance
        if (fromDateStr != null && entryDate.compareTo(fromDateStr) < 0) {
          openingPaisa += netPaisa;
          closingPaisa += netPaisa;
          continue;
        }

        // After toDate: excluded from period window
        if (toDateStr != null && entryDate.compareTo(toDateStr) > 0) {
          continue;
        }

        closingPaisa += netPaisa;
        periodInflowsPaisa += debitPaisa;
        periodOutflowsPaisa += creditPaisa;
        movementCount++;

        // Audit classification: Internal transfers vs external cash movements
        final isTransfer =
            transferOpIds.contains(entry.operationId) ||
            (entry.memo?.toLowerCase().contains('transfer') ?? false);
        final isDrawing =
            drawingOpIds.contains(entry.operationId) ||
            (entry.memo?.toLowerCase().contains('drawing') ?? false);

        if (isTransfer) {
          if (debitPaisa > 0) {
            periodInternalTransfersPaisa += debitPaisa;
          }
        } else if (isDrawing) {
          periodOwnerDrawingsPaisa += creditPaisa;
          periodExternalOutflowsPaisa += creditPaisa;
        } else {
          periodExternalInflowsPaisa += debitPaisa;
          periodExternalOutflowsPaisa += creditPaisa;
        }
      }

      grandTotalLiquidFundsPaisa += closingPaisa;
      if (acc.accountType.toUpperCase() == 'CASH') {
        totalCashInHandPaisa += closingPaisa;
      } else {
        totalBankBalancesPaisa += closingPaisa;
      }

      accountSummaries.add(
        AccountBalanceSummaryItem(
          accountId: AccountId(acc.id),
          accountType: acc.accountType,
          accountLabel: acc.accountLabel,
          bankName: acc.bankName,
          accountNumber: acc.accountNumber,
          isSystemCash: acc.isSystemCash,
          openingBalance: PkrAmount.fromPaisa(openingPaisa),
          periodInflows: PkrAmount.fromPaisa(periodInflowsPaisa),
          periodOutflows: PkrAmount.fromPaisa(periodOutflowsPaisa),
          closingBalance: PkrAmount.fromPaisa(closingPaisa),
          movementCount: movementCount,
        ),
      );
    }

    final netCashFlowPaisa =
        periodExternalInflowsPaisa - periodExternalOutflowsPaisa;

    final summary = DealershipLiquidFundsSummary(
      totalLiquidFunds: PkrAmount.fromPaisa(grandTotalLiquidFundsPaisa),
      totalCashInHand: PkrAmount.fromPaisa(totalCashInHandPaisa),
      totalBankBalances: PkrAmount.fromPaisa(totalBankBalancesPaisa),
      periodTotalInflows: PkrAmount.fromPaisa(periodExternalInflowsPaisa),
      periodTotalOutflows: PkrAmount.fromPaisa(periodExternalOutflowsPaisa),
      periodNetCashFlow: PkrAmount.fromPaisa(netCashFlowPaisa),
      periodInternalTransfersTotal: PkrAmount.fromPaisa(
        periodInternalTransfersPaisa,
      ),
      periodOwnerDrawingsTotal: PkrAmount.fromPaisa(periodOwnerDrawingsPaisa),
      activeAccountsCount: activeAccounts.length,
    );

    return (accounts: accountSummaries, summary: summary);
  }

  /// Streams reactive updates to dealership-wide liquid funds summary.
  Stream<
    ({
      List<AccountBalanceSummaryItem> accounts,
      DealershipLiquidFundsSummary summary,
    })
  >
  watchDealershipLiquidFundsSummary([
    BankCashReportFilter filter = const BankCashReportFilter(),
  ]) {
    return db
        .select(db.journalEntries)
        .watch()
        .asyncMap((_) => getDealershipLiquidFundsSummary(filter));
  }

  /// Computes the detailed running statement report for a specific bank or cash account.
  Future<DetailedAccountStatementReport> getDetailedAccountStatement({
    required AccountId accountId,
    BusinessDate? fromDate,
    BusinessDate? toDate,
    String movementTypeFilter = 'all',
    String? searchQuery,
  }) async {
    final accountIdStr = accountId.value.toLowerCase();

    // 1. Fetch account master record with robust case and system-cash resolution
    var acc =
        await (db.select(db.bankAccounts)..where(
              (tbl) =>
                  tbl.id.lower().equals(accountIdStr) |
                  tbl.id.equals(accountId.value),
            ))
            .getSingleOrNull();

    if (acc == null) {
      final cashAccounts =
          await (db.select(db.bankAccounts)..where(
                (tbl) =>
                    tbl.isSystemCash.equals(true) |
                    tbl.accountType.equals('CASH'),
              ))
              .get();
      if (cashAccounts.isNotEmpty) {
        acc = cashAccounts.first;
      }
    }

    final resolvedAccId = acc?.id ?? accountId.value;
    final resolvedAccIdLower = resolvedAccId.toLowerCase();

    // 2. Fetch journal lines for this account ordered chronologically
    final query =
        (db.select(db.journalLines).join([
            innerJoin(
              db.journalEntries,
              db.journalEntries.id.equalsExp(db.journalLines.entryId),
            ),
          ])
          ..where(
            db.journalLines.accountId.lower().equals(accountIdStr) |
                db.journalLines.accountId.lower().equals(resolvedAccIdLower) |
                db.journalLines.accountId.equals(resolvedAccId) |
                db.journalLines.accountId.equals(accountId.value),
          )
          ..orderBy([
            OrderingTerm.asc(db.journalEntries.accountingDate),
            OrderingTerm.asc(db.journalEntries.createdAt),
            OrderingTerm.asc(db.journalLines.id),
          ]));

    final rows = await query.get();

    // 3. Preload entry companion lines to determine counter accounts and parties
    final entryIds = rows.map((r) => r.readTable(db.journalEntries).id).toSet();
    final companionLines = entryIds.isEmpty
        ? <JournalLine>[]
        : await (db.select(
            db.journalLines,
          )..where((tbl) => tbl.entryId.isIn(entryIds))).get();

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
      final parties = await (db.select(
        db.parties,
      )..where((tbl) => tbl.id.isIn(entryPartyIds.values.toSet()))).get();
      for (final p in parties) {
        partyNames[p.id] = p.name;
      }
    }

    // Preload counter account labels
    final accountLabels = <String, String>{};
    if (entryCounterAccountIds.isNotEmpty) {
      final accounts =
          await (db.select(db.bankAccounts)..where(
                (tbl) => tbl.id.isIn(entryCounterAccountIds.values.toSet()),
              ))
              .get();
      for (final a in accounts) {
        accountLabels[a.id] = a.accountLabel;
      }
    }

    // Preload voucher types and deal references
    final vouchers =
        await (db.select(db.paymentVouchers)..where(
              (tbl) =>
                  tbl.accountId.lower().equals(accountIdStr) |
                  tbl.accountId.lower().equals(resolvedAccIdLower) |
                  tbl.accountId.equals(resolvedAccId) |
                  tbl.destinationAccountId.lower().equals(accountIdStr) |
                  tbl.destinationAccountId.lower().equals(resolvedAccIdLower) |
                  tbl.destinationAccountId.equals(resolvedAccId),
            ))
            .get();
    final voucherTypeMap = {
      for (final v in vouchers) v.operationId: v.voucherType,
    };
    final voucherDealMap = {
      for (final v in vouchers)
        if (v.dealId != null) v.operationId: v.dealId!,
    };

    // Preload expense lines for deals
    final expenseVouchers =
        await (db.select(db.expenseVouchers)..where(
              (tbl) =>
                  tbl.accountId.lower().equals(accountIdStr) |
                  tbl.accountId.lower().equals(resolvedAccIdLower) |
                  tbl.accountId.equals(resolvedAccId),
            ))
            .get();
    final expenseOpMap = {
      for (final ev in expenseVouchers) ev.operationId: ev.id,
    };

    final expenseLines = expenseVouchers.isEmpty
        ? <ExpenseLine>[]
        : await (db.select(db.expenseLines)..where(
                (tbl) => tbl.expenseVoucherId.isIn(
                  expenseVouchers.map((e) => e.id).toSet(),
                ),
              ))
              .get();
    final expenseDealMap = {
      for (final el in expenseLines)
        if (el.dealId != null) el.expenseVoucherId: el.dealId!,
    };

    // Preload deal numbers
    final allDealIds = {
      ...voucherDealMap.values,
      ...expenseDealMap.values,
    }.toSet();
    final deals = allDealIds.isEmpty
        ? <Deal>[]
        : await (db.select(
            db.deals,
          )..where((tbl) => tbl.id.isIn(allDealIds))).get();
    final dealNumberMap = {for (final d in deals) d.id: d.dealNumber};

    // Preload owner drawings
    final drawings =
        await (db.select(db.ownerDrawings)..where(
              (tbl) =>
                  tbl.accountId.lower().equals(accountIdStr) |
                  tbl.accountId.lower().equals(resolvedAccIdLower) |
                  tbl.accountId.equals(resolvedAccId),
            ))
            .get();
    final drawingOpSet = drawings.map((d) => d.operationId).toSet();

    // 4. Calculate opening balance and in-window movements
    final fromDateStr = fromDate?.formatIso();
    final toDateStr = toDate?.formatIso();

    var openingPaisa = 0;
    var runningPaisa = 0;
    var periodInflowsPaisa = 0;
    var periodOutflowsPaisa = 0;

    var receiptsPaisa = 0;
    var paymentsPaisa = 0;
    var transfersInPaisa = 0;
    var transfersOutPaisa = 0;
    var expensesPaisa = 0;
    var drawingsPaisa = 0;

    final inWindowMovements = <DetailedAccountMovementItem>[];

    for (final row in rows) {
      final line = row.readTable(db.journalLines);
      final entry = row.readTable(db.journalEntries);
      final entryDate = entry.accountingDate;

      final debitPaisa = line.debitPaisa;
      final creditPaisa = line.creditPaisa;
      final netMovementPaisa = debitPaisa - creditPaisa;

      // Prior to fromDate: contributes to opening balance
      if (fromDateStr != null && entryDate.compareTo(fromDateStr) < 0) {
        openingPaisa += netMovementPaisa;
        runningPaisa += netMovementPaisa;
        continue;
      }

      // After toDate: excluded from period window
      if (toDateStr != null && entryDate.compareTo(toDateStr) > 0) {
        continue;
      }

      runningPaisa += netMovementPaisa;
      periodInflowsPaisa += debitPaisa;
      periodOutflowsPaisa += creditPaisa;

      // Movement type classification
      BankCashMovementType movementType;
      final voucherType = voucherTypeMap[entry.operationId];
      final isDrawing = drawingOpSet.contains(entry.operationId);
      final isExpense = expenseOpMap.containsKey(entry.operationId);

      if (voucherType == 'party_receipt_received') {
        movementType = BankCashMovementType.receipt;
        receiptsPaisa += debitPaisa;
      } else if (voucherType == 'party_payment_made') {
        movementType = BankCashMovementType.payment;
        paymentsPaisa += creditPaisa;
      } else if (voucherType == 'internal_transfer') {
        if (debitPaisa > 0) {
          movementType = BankCashMovementType.transferIn;
          transfersInPaisa += debitPaisa;
        } else {
          movementType = BankCashMovementType.transferOut;
          transfersOutPaisa += creditPaisa;
        }
      } else if (isDrawing) {
        movementType = BankCashMovementType.ownerDrawing;
        drawingsPaisa += creditPaisa;
      } else if (isExpense) {
        movementType = BankCashMovementType.generalExpense;
        expensesPaisa += creditPaisa;
      } else {
        // Fallback by memo inspection
        final memoLower = (entry.memo ?? line.memo ?? '').toLowerCase();
        if (memoLower.contains('transfer')) {
          movementType = debitPaisa > 0
              ? BankCashMovementType.transferIn
              : BankCashMovementType.transferOut;
          if (debitPaisa > 0) {
            transfersInPaisa += debitPaisa;
          } else {
            transfersOutPaisa += creditPaisa;
          }
        } else if (memoLower.contains('drawing')) {
          movementType = BankCashMovementType.ownerDrawing;
          drawingsPaisa += creditPaisa;
        } else if (memoLower.contains('receipt') ||
            memoLower.contains('sale')) {
          movementType = BankCashMovementType.receipt;
          receiptsPaisa += debitPaisa;
        } else if (memoLower.contains('payment') ||
            memoLower.contains('purchase')) {
          movementType = BankCashMovementType.payment;
          paymentsPaisa += creditPaisa;
        } else if (memoLower.contains('expense') ||
            memoLower.contains('freight')) {
          movementType = BankCashMovementType.generalExpense;
          expensesPaisa += creditPaisa;
        } else if (memoLower.contains('opening') ||
            memoLower.contains('capital')) {
          movementType = BankCashMovementType.openingBalance;
        } else {
          movementType = BankCashMovementType.other;
        }
      }

      // Filter by movement type if set
      if (movementTypeFilter != 'all') {
        if (movementTypeFilter == 'receipt' &&
            movementType != BankCashMovementType.receipt) {
          continue;
        }
        if (movementTypeFilter == 'payment' &&
            movementType != BankCashMovementType.payment) {
          continue;
        }
        if (movementTypeFilter == 'transfer' &&
            movementType != BankCashMovementType.transferIn &&
            movementType != BankCashMovementType.transferOut) {
          continue;
        }
        if (movementTypeFilter == 'expense' &&
            movementType != BankCashMovementType.directExpense &&
            movementType != BankCashMovementType.generalExpense) {
          continue;
        }
        if (movementTypeFilter == 'drawing' &&
            movementType != BankCashMovementType.ownerDrawing) {
          continue;
        }
      }

      final pId = entryPartyIds[entry.id];
      final cAccId = entryCounterAccountIds[entry.id];

      // Resolve deal number if any
      String? dealNumber;
      final voucherDealId = voucherDealMap[entry.operationId];
      if (voucherDealId != null) {
        dealNumber = dealNumberMap[voucherDealId];
      } else {
        final expenseVoucherId = expenseOpMap[entry.operationId];
        if (expenseVoucherId != null) {
          final expDealId = expenseDealMap[expenseVoucherId];
          if (expDealId != null) dealNumber = dealNumberMap[expDealId];
        }
      }

      final desc = entry.memo ?? line.memo ?? 'Money movement';

      // Text search check
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.trim().toLowerCase();
        final partyMatch = partyNames[pId]?.toLowerCase().contains(q) ?? false;
        final memoMatch = desc.toLowerCase().contains(q);
        final dealMatch = dealNumber?.toLowerCase().contains(q) ?? false;
        if (!partyMatch && !memoMatch && !dealMatch) continue;
      }

      inWindowMovements.add(
        DetailedAccountMovementItem(
          lineId: line.id,
          entryId: entry.id,
          operationId: entry.operationId,
          accountingDate: entry.accountingDate,
          movementType: movementType,
          description: desc,
          partyId: pId == null ? null : PartyId(pId),
          partyName: pId == null ? null : partyNames[pId],
          counterAccountId: cAccId == null ? null : AccountId(cAccId),
          counterAccountLabel: cAccId == null ? null : accountLabels[cAccId],
          dealNumber: dealNumber,
          moneyIn: PkrAmount.fromPaisa(debitPaisa),
          moneyOut: PkrAmount.fromPaisa(creditPaisa),
          netMovement: PkrAmount.fromPaisa(netMovementPaisa),
          runningBalance: PkrAmount.fromPaisa(runningPaisa),
          createdAt: entry.createdAt,
        ),
      );
    }

    final accountItem = AccountBalanceSummaryItem(
      accountId: AccountId(resolvedAccId),
      accountType: acc?.accountType ?? 'CASH',
      accountLabel: acc?.accountLabel ?? 'Cash in Hand',
      bankName: acc?.bankName,
      accountNumber: acc?.accountNumber,
      isSystemCash: acc?.isSystemCash ?? true,
      openingBalance: PkrAmount.fromPaisa(openingPaisa),
      periodInflows: PkrAmount.fromPaisa(periodInflowsPaisa),
      periodOutflows: PkrAmount.fromPaisa(periodOutflowsPaisa),
      closingBalance: PkrAmount.fromPaisa(runningPaisa),
      movementCount: inWindowMovements.length,
    );

    return DetailedAccountStatementReport(
      account: accountItem,
      fromDate: fromDate,
      toDate: toDate,
      openingBalance: PkrAmount.fromPaisa(openingPaisa),
      movements: inWindowMovements,
      periodInflows: PkrAmount.fromPaisa(periodInflowsPaisa),
      periodOutflows: PkrAmount.fromPaisa(periodOutflowsPaisa),
      closingBalance: PkrAmount.fromPaisa(runningPaisa),
      receiptsTotal: PkrAmount.fromPaisa(receiptsPaisa),
      paymentsTotal: PkrAmount.fromPaisa(paymentsPaisa),
      transfersInTotal: PkrAmount.fromPaisa(transfersInPaisa),
      transfersOutTotal: PkrAmount.fromPaisa(transfersOutPaisa),
      expensesTotal: PkrAmount.fromPaisa(expensesPaisa),
      drawingsTotal: PkrAmount.fromPaisa(drawingsPaisa),
    );
  }

  /// Streams reactive updates to an account's detailed statement report.
  Stream<DetailedAccountStatementReport> watchDetailedAccountStatement({
    required AccountId accountId,
    BusinessDate? fromDate,
    BusinessDate? toDate,
    String movementTypeFilter = 'all',
    String? searchQuery,
  }) {
    return db
        .select(db.journalLines)
        .watch()
        .asyncMap(
          (_) => getDetailedAccountStatement(
            accountId: accountId,
            fromDate: fromDate,
            toDate: toDate,
            movementTypeFilter: movementTypeFilter,
            searchQuery: searchQuery,
          ),
        );
  }

  /// Generates pure-read CSV output for a single account's detailed running statement.
  String generateDetailedCsvReport(
    DetailedAccountStatementReport report, {
    String? dealerName,
  }) {
    final buffer = StringBuffer();

    buffer.writeln('=== AUTHORITATIVE BANK & CASH ACCOUNT STATEMENT ===');
    if (dealerName != null && dealerName.trim().isNotEmpty) {
      buffer.writeln('Dealership,"$dealerName"');
    }
    buffer.writeln('Account Label,"${report.account.accountLabel}"');
    buffer.writeln('Account Type,${report.account.accountType}');
    if (report.account.bankName != null &&
        report.account.bankName!.isNotEmpty) {
      buffer.writeln('Bank Name,"${report.account.bankName}"');
    }
    if (report.account.accountNumber != null &&
        report.account.accountNumber!.isNotEmpty) {
      buffer.writeln('Account Number,"${report.account.accountNumber}"');
    }
    if (report.fromDate != null || report.toDate != null) {
      buffer.writeln(
        'Period,${report.fromDate?.formatIso() ?? 'Earliest'} to ${report.toDate?.formatIso() ?? 'Latest'}',
      );
    } else {
      buffer.writeln('Period,All-Time Chronological History');
    }
    buffer.writeln(
      'Opening Reconciled Balance,${report.openingBalance.paisa ~/ 100}',
    );
    buffer.writeln();

    // Table Header
    buffer.writeln(
      'Date,Type,Description / Reference,Party / Counterpart,Deal #,Money In (+) (PKR),Money Out (-) (PKR),Net Movement (PKR),Running Balance (PKR)',
    );

    // Opening Balance Row
    buffer.writeln(
      '${report.fromDate?.formatIso() ?? ''},"Opening Balance","Prior to period window",,,,,'
      '${report.openingBalance.paisa ~/ 100},${report.openingBalance.paisa ~/ 100}',
    );

    // Entries
    for (final m in report.movements) {
      final partyOrCounter = m.partyName ?? m.counterAccountLabel ?? '';
      final row = [
        m.accountingDate,
        _escapeCsv(m.typeLabel),
        _escapeCsv(m.description),
        _escapeCsv(partyOrCounter),
        _escapeCsv(m.dealNumber ?? ''),
        (m.moneyIn.paisa ~/ 100).toString(),
        (m.moneyOut.paisa ~/ 100).toString(),
        (m.netMovement.paisa ~/ 100).toString(),
        (m.runningBalance.paisa ~/ 100).toString(),
      ];
      buffer.writeln(row.join(','));
    }

    // Totals Row
    buffer.writeln();
    buffer.writeln(
      'TOTALS (${report.movements.length} movements),,,,,'
      '${report.periodInflows.paisa ~/ 100},${report.periodOutflows.paisa ~/ 100},'
      '${(report.periodInflows.paisa - report.periodOutflows.paisa) ~/ 100},${report.closingBalance.paisa ~/ 100}',
    );
    buffer.writeln(
      'CLOSING RECONCILED POSITION: ${report.closingBalance.paisa ~/ 100} PKR',
    );

    return buffer.toString();
  }

  /// Generates pure-read CSV output for dealership-wide consolidated liquid funds summary.
  String generateConsolidatedCsvReport({
    required List<AccountBalanceSummaryItem> accounts,
    required DealershipLiquidFundsSummary summary,
    String? dealerName,
  }) {
    final buffer = StringBuffer();

    buffer.writeln('=== CONSOLIDATED DEALERSHIP LIQUID FUNDS REPORT ===');
    if (dealerName != null && dealerName.trim().isNotEmpty) {
      buffer.writeln('Dealership,"$dealerName"');
    }
    buffer.writeln(
      'Total Liquid Funds (All Accounts),${summary.totalLiquidFunds.paisa ~/ 100}',
    );
    buffer.writeln(
      'Physical Cash in Hand,${summary.totalCashInHand.paisa ~/ 100}',
    );
    buffer.writeln(
      'Bank Account Balances,${summary.totalBankBalances.paisa ~/ 100}',
    );
    buffer.writeln(
      'Period External Inflows (Money In),${summary.periodTotalInflows.paisa ~/ 100}',
    );
    buffer.writeln(
      'Period External Outflows (Money Out),${summary.periodTotalOutflows.paisa ~/ 100}',
    );
    buffer.writeln(
      'Period Net Cash Flow,${summary.periodNetCashFlow.paisa ~/ 100}',
    );
    buffer.writeln(
      'Period Internal Transfers Volume (Net 0),${summary.periodInternalTransfersTotal.paisa ~/ 100}',
    );
    buffer.writeln(
      'Period Owner Drawings (Equity Draw),${summary.periodOwnerDrawingsTotal.paisa ~/ 100}',
    );
    buffer.writeln();

    buffer.writeln(
      'Account Label,Type,Bank Name,Account Number,Opening Balance (PKR),Period Inflows (+) (PKR),Period Outflows (-) (PKR),Closing Balance (PKR),Movements',
    );

    for (final acc in accounts) {
      final row = [
        _escapeCsv(acc.accountLabel),
        acc.accountType,
        _escapeCsv(acc.bankName ?? ''),
        _escapeCsv(acc.accountNumber ?? ''),
        (acc.openingBalance.paisa ~/ 100).toString(),
        (acc.periodInflows.paisa ~/ 100).toString(),
        (acc.periodOutflows.paisa ~/ 100).toString(),
        (acc.closingBalance.paisa ~/ 100).toString(),
        acc.movementCount.toString(),
      ];
      buffer.writeln(row.join(','));
    }

    return buffer.toString();
  }

  /// Generates high-fidelity PDF statement bytes for a specific account (pure read).
  Future<Uint8List> generateDetailedPdfReport({
    required DetailedAccountStatementReport report,
    required DealerProfile profile,
  }) async {
    final pdf = pw.Document(
      theme: await loadErpPdfTheme(),
      title: 'Account Statement - ${report.account.accountLabel}',
      author: profile.businessName.isNotEmpty
          ? profile.businessName
          : 'Afridi Coal Traders',
    );

    final businessName = profile.businessName.trim().isNotEmpty
        ? profile.businessName
        : 'Afridi Coal Traders';
    final address = (profile.address ?? '').trim();
    final phone = (profile.contactPhone ?? '').trim().isNotEmpty
        ? 'Phone: ${profile.contactPhone}'
        : '';

    String scopeText = 'All-Time Movement History';
    if (report.fromDate != null && report.toDate != null) {
      scopeText =
          'Scope: ${report.fromDate!.formatIso()} to ${report.toDate!.formatIso()}';
    } else if (report.fromDate != null) {
      scopeText = 'Scope: From ${report.fromDate!.formatIso()}';
    } else if (report.toDate != null) {
      scopeText = 'Scope: Up to ${report.toDate!.formatIso()}';
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      businessName,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey900,
                      ),
                    ),
                    if (address.isNotEmpty)
                      pw.Text(
                        address,
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey700,
                        ),
                      ),
                    if (phone.isNotEmpty)
                      pw.Text(
                        phone,
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey700,
                        ),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'BANK & CASH ACCOUNT STATEMENT',
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                    pw.Text(
                      scopeText,
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      'Generated: ${DateTime.now().toIso8601String().substring(0, 10)}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 10),
            // Account info bar
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Account: ${report.account.accountLabel} (${report.account.displaySubtitle.replaceAll('•', '-')})',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.blueGrey800,
                    ),
                  ),
                  pw.Text(
                    'Opening: ${report.openingBalance.format()} | Closing: ${report.closingBalance.format()}',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.blueGrey800,
                    ),
                  ),
                ],
              ),
            ),
            pw.Divider(thickness: 0.5, color: PdfColors.grey400),
            pw.SizedBox(height: 4),
          ],
        ),
        build: (context) => [
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blueGrey800,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 3,
            ),
            headers: [
              'Date',
              'Category',
              'Description / Reference',
              'Party / Counterpart',
              'Deal #',
              'Money In (+) (PKR)',
              'Money Out (-) (PKR)',
              'Running Balance (PKR)',
            ],
            data: [
              // Opening balance row
              [
                report.fromDate?.formatIso() ?? '-',
                'Opening Balance',
                'Prior to statement period window',
                '-',
                '-',
                '-',
                '-',
                report.openingBalance.format(),
              ],
              ...report.movements.map((m) {
                return [
                  m.accountingDate,
                  m.typeLabel,
                  m.description,
                  m.partyName ?? m.counterAccountLabel ?? '-',
                  m.dealNumber ?? '-',
                  m.moneyIn.isPositive
                      ? (m.moneyIn.paisa ~/ 100).toString()
                      : '-',
                  m.moneyOut.isPositive
                      ? (m.moneyOut.paisa ~/ 100).toString()
                      : '-',
                  report.closingBalance.paisa != 0
                      ? (m.runningBalance.paisa ~/ 100).toString()
                      : '0',
                ];
              }),
            ],
          ),
          pw.SizedBox(height: 12),
          // KPI Breakdown Box
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              borderRadius: pw.BorderRadius.circular(4),
              color: PdfColors.grey50,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Column(
                  children: [
                    pw.Text(
                      'RECEIPTS (+)',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      report.receiptsTotal.format(),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.green800,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text(
                      'SUPPLIER PAYMENTS (-)',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      report.paymentsTotal.format(),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.red800,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text(
                      'TRANSFERS IN/OUT',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      '${report.transfersInTotal.format()} / ${report.transfersOutTotal.format()}',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text(
                      'EXPENSES (-)',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      report.expensesTotal.format(),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.red800,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text(
                      'OWNER DRAWINGS (-)',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      report.drawingsTotal.format(),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.orange800,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text(
                      'CLOSING RECONCILED',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      report.closingBalance.format(),
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey900,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'CT-073 Bank & Cash Report - Pure Read - Double-entry reconciled',
              style: const pw.TextStyle(
                fontSize: 7.5,
                color: PdfColors.grey500,
              ),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(
                fontSize: 7.5,
                color: PdfColors.grey500,
              ),
            ),
          ],
        ),
      ),
    );

    return pdf.save();
  }

  static String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
