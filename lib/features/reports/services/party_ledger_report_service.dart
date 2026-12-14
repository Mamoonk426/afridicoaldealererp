import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/accounting/financial_memo_display.dart';
import '../../../core/accounting/party_trade_weight_totals.dart';
import '../../../core/accounting/sale_ledger_deal_resolver.dart';
import '../../../core/database/app_database.dart' hide DealerProfile;
import '../../../core/identity/identifiers.dart';
import '../../../core/pdf/pdf_theme.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';
import '../../settings/models/dealer_profile.dart';
import '../models/party_ledger_report_models.dart';

final _purchaseMemoPattern = RegExp(
  r'^Purchase confirmation:\s*(D-[A-Za-z0-9_-]+)$',
);

String? _purchaseDealNumberFromMemo(String? memo) =>
    memo == null ? null : _purchaseMemoPattern.firstMatch(memo)?.group(1);

/// Pure read-only service for generating Unified Party Ledger reports and exports (CT-072).
///
/// Invariants (CT-043 / CT-072 Acceptance, AGENTS.md):
/// - Unified signed party balance: Sale (+), Purchase (-), Receipt (-), Payment made (+).
/// - Single signed net balance: Positive (+) = Receivable, Negative (-) = Payable, Zero (0) = Settled.
/// - Deterministic running balance: no balances guessed from incomplete payment history.
/// - Unreferenced vouchers and deal-referenced vouchers both update the party's signed ledger.
/// - Pure read-only: zero financial mutations or ledger writes.
class PartyLedgerReportService {
  PartyLedgerReportService({required this.db});

  final AppDatabase db;

  /// Fetches the authoritative running ledger statement for a specific party over a date window.
  Future<PartyDetailedLedgerStatement> getDetailedPartyLedger({
    required PartyId partyId,
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) async {
    final partyIdStr = partyId.value.toLowerCase();

    // 1. Fetch party master record
    final party = await (db.select(
      db.parties,
    )..where((tbl) => tbl.id.equals(partyIdStr))).getSingleOrNull();
    if (party == null) {
      throw ArgumentError('Party $partyId not found');
    }

    // 2. Fetch journal lines for this party ordered chronologically
    final query =
        (db.select(db.journalLines).join([
            innerJoin(
              db.journalEntries,
              db.journalEntries.id.equalsExp(db.journalLines.entryId),
            ),
          ])
          ..where(db.journalLines.partyId.equals(partyIdStr))
          ..orderBy([
            OrderingTerm.asc(db.journalEntries.accountingDate),
            OrderingTerm.asc(db.journalEntries.createdAt),
            OrderingTerm.asc(db.journalLines.id),
          ]));

    final rows = await query.get();
    final tradeWeights = await partyTradeWeightTotals(
      db,
      partyId,
      fromDate: fromDate,
      toDate: toDate,
    );
    final saleDeals = await finalizedSaleDealsForParty(
      db,
      partyId,
      rows.map((row) => row.readTable(db.journalEntries).memo),
    );

    // Trade measurements come from recorded purchases/sales, never from a
    // ledger amount, payment, or inferred delivery quantity.
    final purchaseNumbers = rows
        .map(
          (row) => _purchaseDealNumberFromMemo(
            row.readTable(db.journalEntries).memo,
          ),
        )
        .whereType<String>()
        .toSet();
    final purchaseDeals = purchaseNumbers.isEmpty
        ? <Deal>[]
        : await (db.select(
            db.deals,
          )..where((d) => d.dealNumber.isIn(purchaseNumbers))).get();
    final purchaseDealIds = purchaseDeals.map((d) => d.id).toSet();
    final purchaseRows = purchaseDealIds.isEmpty
        ? <Purchase>[]
        : await (db.select(db.purchases)..where(
                (p) =>
                    p.dealId.isIn(purchaseDealIds) &
                    p.supplierPartyId.equals(partyIdStr) &
                    p.status.isIn(const ['posted', 'reversed']),
              ))
              .get();
    final purchasesByDealId = {for (final p in purchaseRows) p.dealId: p};
    final purchasesByNumber = {
      for (final d in purchaseDeals)
        if (purchasesByDealId[d.id] != null)
          d.dealNumber: purchasesByDealId[d.id]!,
    };
    final saleDealIds = saleDeals.values.map((id) => id.value).toSet();
    final saleRows = saleDealIds.isEmpty
        ? <Sale>[]
        : await (db.select(db.sales)..where(
                (s) =>
                    s.dealId.isIn(saleDealIds) &
                    s.customerPartyId.equals(partyIdStr) &
                    s.status.isIn(const ['finalized', 'reversed']),
              ))
              .get();
    final salesByDealId = <String, List<Sale>>{};
    for (final sale in saleRows) {
      salesByDealId.putIfAbsent(sale.dealId, () => []).add(sale);
    }

    // 3. Preload deal references from payment vouchers & deals if linked
    final vouchers =
        await (db.select(db.paymentVouchers)..where(
              (tbl) => tbl.partyId.equals(partyIdStr) & tbl.dealId.isNotNull(),
            ))
            .get();
    final dealIds = vouchers.map((v) => v.dealId!).toSet();
    final deals = dealIds.isEmpty
        ? <Deal>[]
        : await (db.select(
            db.deals,
          )..where((tbl) => tbl.id.isIn(dealIds))).get();
    final dealMap = {for (final d in deals) d.id: d.dealNumber};
    final operationDealMap = {
      for (final v in vouchers) v.operationId: dealMap[v.dealId],
    };

    // 4. Calculate opening signed balance and in-window entries
    final fromDateStr = fromDate?.formatIso();
    final toDateStr = toDate?.formatIso();

    var openingSignedPaisa = 0;
    var runningSignedPaisa = 0;
    var periodDebitsPaisa = 0;
    var periodCreditsPaisa = 0;

    final inWindowEntries = <DetailedPartyLedgerEntry>[];

    for (final row in rows) {
      final line = row.readTable(db.journalLines);
      final entry = row.readTable(db.journalEntries);
      final entryDate = entry.accountingDate;

      final debitPaisa = line.debitPaisa;
      final creditPaisa = line.creditPaisa;
      final signedEffectPaisa = debitPaisa - creditPaisa;

      // Prior to fromDate: contributes to opening signed balance
      if (fromDateStr != null && entryDate.compareTo(fromDateStr) < 0) {
        openingSignedPaisa += signedEffectPaisa;
        runningSignedPaisa += signedEffectPaisa;
        continue;
      }

      // After toDate: excluded from statement window
      if (toDateStr != null && entryDate.compareTo(toDateStr) > 0) {
        continue;
      }

      runningSignedPaisa += signedEffectPaisa;
      periodDebitsPaisa += debitPaisa;
      periodCreditsPaisa += creditPaisa;

      final saleNumber = saleDealNumberFromMemo(entry.memo);
      final saleDealId = saleNumber == null ? null : saleDeals[saleNumber];
      final purchaseNumber = _purchaseDealNumberFromMemo(entry.memo);
      final candidatePurchase = purchasesByNumber[purchaseNumber];
      final purchase =
          candidatePurchase != null &&
              candidatePurchase.purchaseDate == entryDate &&
              candidatePurchase.totalAmountPaisa == creditPaisa &&
              debitPaisa == 0
          ? candidatePurchase
          : null;
      Sale? sale;
      if (saleDealId != null) {
        for (final candidate
            in salesByDealId[saleDealId.value] ?? const <Sale>[]) {
          if (candidate.saleDate == entryDate &&
              candidate.totalAmountPaisa == debitPaisa &&
              creditPaisa == 0) {
            sale = candidate;
            break;
          }
        }
      }
      final dealNumber = sale != null
          ? saleNumber
          : purchase != null
          ? purchaseNumber
          : operationDealMap[entry.operationId];

      inWindowEntries.add(
        DetailedPartyLedgerEntry(
          lineId: line.id,
          entryId: entry.id,
          operationId: entry.operationId,
          accountingDate: entry.accountingDate,
          description: financialMemoDisplay(
            entry.memo ?? line.memo ?? 'Party ledger movement',
          ),
          dealNumber: dealNumber,
          saleDealId: saleDealId,
          soldWeight: sale == null ? null : WeightMt.fromKg(sale.soldWeightKg),
          purchasedWeight: purchase == null
              ? null
              : WeightMt.fromKg(purchase.purchasedWeightKg),
          ratePerMt: sale != null
              ? RatePerMt.fromPaisa(sale.ratePaisaPerMt)
              : purchase != null
              ? RatePerMt.fromPaisa(purchase.ratePaisaPerMt)
              : null,
          debit: PkrAmount.fromPaisa(debitPaisa),
          credit: PkrAmount.fromPaisa(creditPaisa),
          signedEffect: PkrAmount.fromPaisa(signedEffectPaisa),
          runningSignedBalance: PkrAmount.fromPaisa(runningSignedPaisa),
          createdAt: entry.createdAt,
        ),
      );
    }

    final openingSignedBalance = PkrAmount.fromPaisa(openingSignedPaisa);
    final periodDebits = PkrAmount.fromPaisa(periodDebitsPaisa);
    final periodCredits = PkrAmount.fromPaisa(periodCreditsPaisa);
    final closingSignedBalance = PkrAmount.fromPaisa(runningSignedPaisa);

    return PartyDetailedLedgerStatement(
      partyId: partyId,
      partyName: party.name,
      phone: party.phone,
      address: party.address,
      isCustomer: party.isCustomer,
      isSupplier: party.isSupplier,
      fromDate: fromDate,
      toDate: toDate,
      openingSignedBalance: openingSignedBalance,
      entries: inWindowEntries,
      periodDebits: periodDebits,
      periodCredits: periodCredits,
      closingSignedBalance: closingSignedBalance,
      totalPurchasedWeight: tradeWeights.purchased,
      totalSoldWeight: tradeWeights.sold,
    );
  }

  /// Streams reactive updates to a party's detailed statement.
  Stream<PartyDetailedLedgerStatement> watchDetailedPartyLedger({
    required PartyId partyId,
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) {
    return db
        .select(db.journalEntries)
        .watch()
        .asyncMap(
          (_) => getDetailedPartyLedger(
            partyId: partyId,
            fromDate: fromDate,
            toDate: toDate,
          ),
        );
  }

  /// Fetches dealership-wide party balance summary items and KPI totals.
  Future<
    ({
      List<PartyBalanceSummaryItem> items,
      DealershipPartyLedgerSummary summary,
    })
  >
  getAllPartiesSummary([
    PartyLedgerReportFilter filter = const PartyLedgerReportFilter(),
  ]) async {
    final parties =
        await (db.select(db.parties)
              ..where((tbl) => tbl.archivedAt.isNull())
              ..orderBy([(tbl) => OrderingTerm.asc(tbl.name)]))
            .get();

    final fromDateStr = filter.fromDate?.formatIso();
    final toDateStr = filter.toDate?.formatIso();

    final partyItems = <PartyBalanceSummaryItem>[];

    for (final party in parties) {
      // Role filter check
      if (filter.roleFilter == 'customer' && !party.isCustomer) continue;
      if (filter.roleFilter == 'supplier' && !party.isSupplier) continue;

      // Text search check
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        final nameMatch = party.name.toLowerCase().contains(q);
        final phoneMatch = party.phone?.toLowerCase().contains(q) ?? false;
        if (!nameMatch && !phoneMatch) continue;
      }

      // Query lines for this party
      final query =
          (db.select(db.journalLines).join([
              innerJoin(
                db.journalEntries,
                db.journalEntries.id.equalsExp(db.journalLines.entryId),
              ),
            ])
            ..where(db.journalLines.partyId.equals(party.id))
            ..orderBy([
              OrderingTerm.asc(db.journalEntries.accountingDate),
              OrderingTerm.asc(db.journalEntries.createdAt),
              OrderingTerm.asc(db.journalLines.id),
            ]));

      final rows = await query.get();

      var debitsPaisa = 0;
      var creditsPaisa = 0;
      var balancePaisa = 0;
      BusinessDate? lastDate;

      for (final row in rows) {
        final line = row.readTable(db.journalLines);
        final entry = row.readTable(db.journalEntries);
        final entryDate = entry.accountingDate;

        if (toDateStr != null && entryDate.compareTo(toDateStr) > 0) {
          continue;
        }

        balancePaisa += (line.debitPaisa - line.creditPaisa);

        if (fromDateStr != null && entryDate.compareTo(fromDateStr) < 0) {
          continue;
        }

        debitsPaisa += line.debitPaisa;
        creditsPaisa += line.creditPaisa;
        lastDate = BusinessDate.parse(entryDate);
      }

      partyItems.add(
        PartyBalanceSummaryItem(
          partyId: PartyId(party.id),
          partyName: party.name,
          phone: party.phone,
          address: party.address,
          isCustomer: party.isCustomer,
          isSupplier: party.isSupplier,
          totalDebits: PkrAmount.fromPaisa(debitsPaisa),
          totalCredits: PkrAmount.fromPaisa(creditsPaisa),
          signedBalance: PkrAmount.fromPaisa(balancePaisa),
          lastActivityDate: lastDate,
        ),
      );
    }

    final summary = DealershipPartyLedgerSummary.fromPartyItems(partyItems);
    return (items: partyItems, summary: summary);
  }

  /// Streams reactive updates to all parties summary.
  Stream<
    ({
      List<PartyBalanceSummaryItem> items,
      DealershipPartyLedgerSummary summary,
    })
  >
  watchAllPartiesSummary(PartyLedgerReportFilter filter) {
    return db
        .select(db.journalEntries)
        .watch()
        .asyncMap((_) => getAllPartiesSummary(filter));
  }

  /// Generates pure-read CSV output for a single party's detailed statement.
  String generateDetailedCsvReport(PartyDetailedLedgerStatement statement) {
    final buffer = StringBuffer();

    buffer.writeln('=== AUTHORITATIVE UNIFIED PARTY LEDGER STATEMENT ===');
    buffer.writeln('Party Name,"${statement.partyName}"');
    buffer.writeln('Role,${statement.roleLabel}');
    if (statement.phone != null && statement.phone!.isNotEmpty) {
      buffer.writeln('Phone,${statement.phone}');
    }
    if (statement.fromDate != null || statement.toDate != null) {
      buffer.writeln(
        'Statement Period,${statement.fromDate?.formatIso() ?? 'Earliest'} to ${statement.toDate?.formatIso() ?? 'Latest'}',
      );
    } else {
      buffer.writeln('Statement Period,All-Time Chronological History');
    }
    buffer.writeln(
      'Opening Signed Balance,${statement.openingSignedBalance.paisa ~/ 100}',
    );
    buffer.writeln(
      'Total Ton Sold,${statement.totalSoldWeight.format(includeUnit: false)}',
    );
    buffer.writeln(
      'Total Ton Purchased,${statement.totalPurchasedWeight.format(includeUnit: false)}',
    );
    buffer.writeln();

    // Table Header
    buffer.writeln(
      'Date,Description,Deal Number,Debit (+) (PKR),Credit (-) (PKR),Signed Effect (PKR),Running Balance (PKR)',
    );

    // Opening Balance Row
    buffer.writeln(
      '${statement.fromDate?.formatIso() ?? ''},"Opening Balance",,,,'
      '${statement.openingSignedBalance.paisa ~/ 100},${statement.openingSignedBalance.paisa ~/ 100}',
    );

    // Entries
    for (final e in statement.entries) {
      final row = [
        e.accountingDate,
        _escapeCsv(e.description),
        _escapeCsv(e.dealNumber ?? ''),
        (e.debit.paisa ~/ 100).toString(),
        (e.credit.paisa ~/ 100).toString(),
        (e.signedEffect.paisa ~/ 100).toString(),
        (e.runningSignedBalance.paisa ~/ 100).toString(),
      ];
      buffer.writeln(row.join(','));
    }

    // Totals Row
    buffer.writeln();
    buffer.writeln(
      'TOTALS (${statement.entries.length} movements),,,${statement.periodDebits.paisa ~/ 100},${statement.periodCredits.paisa ~/ 100},'
      '${(statement.periodDebits.paisa - statement.periodCredits.paisa) ~/ 100},${statement.closingSignedBalance.paisa ~/ 100}',
    );
    buffer.writeln(
      'CLOSING POSITION: ${statement.closingSignedBalance.paisa ~/ 100} PKR '
      '(${statement.isReceivable
          ? "Receivable from Party"
          : statement.isPayable
          ? "Payable to Party"
          : "Settled"})',
    );

    return buffer.toString();
  }

  /// Generates pure-read CSV output for the party directory summary view.
  String generateAllPartiesCsvReport({
    required List<PartyBalanceSummaryItem> items,
    required DealershipPartyLedgerSummary summary,
  }) {
    final buffer = StringBuffer();

    buffer.writeln('=== UNIFIED PARTY LEDGER DIRECTORY SUMMARY ===');
    buffer.writeln('Total Parties,${summary.totalPartiesCount}');
    buffer.writeln(
      'Total Receivables,${summary.totalReceivables.paisa ~/ 100}',
    );
    buffer.writeln('Total Payables,${summary.totalPayables.paisa ~/ 100}');
    buffer.writeln(
      'Net Dealership Position,${summary.netDealershipPosition.paisa ~/ 100}',
    );
    buffer.writeln();

    buffer.writeln(
      'Party Name,Role,Phone,Total Debits (+) (PKR),Total Credits (-) (PKR),Net Signed Balance (PKR),Status,Last Activity',
    );

    for (final item in items) {
      final status = item.isReceivable
          ? 'Receivable'
          : item.isPayable
          ? 'Payable'
          : 'Settled';
      final row = [
        _escapeCsv(item.partyName),
        item.roleLabel,
        _escapeCsv(item.phone ?? ''),
        (item.totalDebits.paisa ~/ 100).toString(),
        (item.totalCredits.paisa ~/ 100).toString(),
        (item.signedBalance.paisa ~/ 100).toString(),
        status,
        item.lastActivityDate?.formatIso() ?? '',
      ];
      buffer.writeln(row.join(','));
    }

    return buffer.toString();
  }

  /// Generates high-fidelity PDF statement bytes for a specific party (pure read with zero side effects).
  Future<Uint8List> generateDetailedPdfReport({
    required PartyDetailedLedgerStatement statement,
    required DealerProfile profile,
    PdfPageFormat? pageFormat,
  }) async {
    final pdf = pw.Document(
      theme: await loadErpPdfTheme(),
      title: 'Party Ledger Statement - ${statement.partyName}',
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

    String scopeText = 'All-Time Statement';
    if (statement.fromDate != null && statement.toDate != null) {
      scopeText =
          'Scope: ${statement.fromDate!.formatIso()} to ${statement.toDate!.formatIso()}';
    } else if (statement.fromDate != null) {
      scopeText = 'Scope: From ${statement.fromDate!.formatIso()}';
    } else if (statement.toDate != null) {
      scopeText = 'Scope: Up to ${statement.toDate!.formatIso()}';
    }

    final netMovementPaisa =
        statement.periodDebits.paisa - statement.periodCredits.paisa;
    final netMovement = PkrAmount.fromPaisa(netMovementPaisa);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: (pageFormat ?? PdfPageFormat.a4).landscape,
        margin: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  flex: 3,
                  child: pw.Column(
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
                      if (address.isNotEmpty || phone.isNotEmpty)
                        pw.Text(
                          [
                            address,
                            phone,
                          ].where((s) => s.isNotEmpty).join(' | '),
                          style: const pw.TextStyle(
                            fontSize: 9,
                            color: PdfColors.grey700,
                          ),
                        ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 16),
                pw.Expanded(
                  flex: 2,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'UNIFIED PARTY LEDGER STATEMENT',
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blueGrey800,
                        ),
                      ),
                      pw.Text(
                        scopeText,
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: PdfColors.grey600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.Divider(thickness: 1, color: PdfColors.grey400),
            pw.SizedBox(height: 6),
          ],
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text(
                'Afridi Coal ERP | Pure Read-Only Party Statement | Running Balance: Sale (+), Purchase (-), Receipt (-), Payment (+)',
                style: const pw.TextStyle(
                  fontSize: 7.5,
                  color: PdfColors.grey500,
                ),
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(
                fontSize: 7.5,
                color: PdfColors.grey500,
              ),
            ),
          ],
        ),
        build: (context) => [
          // Party Info & Position Summary Card
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  statement.partyName,
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blueGrey900,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Role: ${statement.roleLabel}${statement.phone != null ? ' | Phone: ${statement.phone}' : ''}',
                  style: const pw.TextStyle(
                    fontSize: 8.5,
                    color: PdfColors.grey700,
                  ),
                ),
                if (statement.address != null && statement.address!.isNotEmpty)
                  pw.Text(
                    'Address: ${statement.address}',
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey600,
                    ),
                  ),
                pw.SizedBox(height: 8),
                pw.Row(
                  children: [
                    pw.Expanded(
                      child: _buildPdfKpiItem(
                        'OPENING POSITION',
                        statement.openingSignedBalance.format(),
                        'Prior to period',
                      ),
                    ),
                    pw.Expanded(
                      child: _buildPdfKpiItem(
                        'NET MOVEMENT',
                        _formatSignedEffect(netMovement),
                        'Period Change',
                      ),
                    ),
                    pw.Expanded(
                      child: _buildPdfKpiItem(
                        'CLOSING POSITION',
                        statement.closingSignedBalance.format(),
                        statement.isReceivable
                            ? 'Receivable (+)'
                            : statement.isPayable
                            ? 'Payable (-)'
                            : 'Settled',
                      ),
                    ),
                    pw.Expanded(
                      child: _buildPdfKpiItem(
                        'TOTAL TON SOLD',
                        statement.totalSoldWeight.format(),
                        'Sale dates in range',
                      ),
                    ),
                    pw.Expanded(
                      child: _buildPdfKpiItem(
                        'TOTAL TON PURCHASED',
                        statement.totalPurchasedWeight.format(),
                        'Purchase dates in range',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),

          // Transactions Table
          pw.TableHelper.fromTextArray(
            columnWidths: const {
              0: pw.FlexColumnWidth(0.9), // Date
              1: pw.FlexColumnWidth(1.2), // Deal Reference
              2: pw.FlexColumnWidth(2.6), // Movement / Memo
              3: pw.FlexColumnWidth(0.9), // Sold MT
              4: pw.FlexColumnWidth(1.0), // Purchased MT
              5: pw.FlexColumnWidth(1.2), // Rate / MT
              6: pw.FlexColumnWidth(1.3), // Signed Effect
              7: pw.FlexColumnWidth(1.4), // Running Balance
            },
            cellAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerRight,
              7: pw.Alignment.centerRight,
            },
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 3.5,
            ),
            headers: [
              'Date',
              'Deal Reference',
              'Movement / Memo',
              'Sold (MT)',
              'Purchased (MT)',
              'Rate / MT (PKR)',
              'Signed Effect (PKR)',
              'Running Balance (PKR)',
            ],
            headerStyle: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xff141b2b),
            ),
            cellStyle: const pw.TextStyle(fontSize: 7),
            cellAlignment: pw.Alignment.centerLeft,
            data: [
              // Opening Balance Line
              [
                statement.fromDate?.formatIso() ?? '-',
                '-',
                'Opening Balance (Prior to period window)',
                '-',
                '-',
                '-',
                '-',
                statement.openingSignedBalance.format(),
              ],
              ...statement.entries.map((e) {
                return [
                  e.accountingDate,
                  e.dealNumber ?? '-',
                  e.description,
                  e.soldWeight?.format(includeUnit: false) ?? '-',
                  e.purchasedWeight?.format(includeUnit: false) ?? '-',
                  e.ratePerMt?.format(includeUnit: false) ?? '-',
                  _formatSignedEffect(e.signedEffect),
                  e.runningSignedBalance.format(),
                ];
              }),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildPdfKpiItem(String title, String value, String subtitle) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          title,
          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey900,
          ),
        ),
        pw.SizedBox(height: 1),
        pw.Text(
          subtitle,
          style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey600),
        ),
      ],
    );
  }

  String _formatSignedEffect(PkrAmount value) =>
      value.isPositive ? '+${value.format()}' : value.format();

  String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
