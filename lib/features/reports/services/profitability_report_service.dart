import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/accounting/projections_providers.dart';
import '../../../core/database/app_database.dart' hide DealerProfile;
import '../../../core/pdf/pdf_theme.dart';
import '../../settings/models/dealer_profile.dart';

/// Pure read-only service for generating Deal Profitability & Period Income Statement reports and exports (CT-071).
///
/// Invariants (PRD-REP-01, DL-06, CT-059, CT-071 Acceptance, AGENTS.md):
/// - Net Operating Profit = Revenue - Landed COGS - General Operating Overhead - Shortage Loss.
/// - Unsold coal remains virtual inventory; COGS recognized only when sale is finalized (DL-06).
/// - Prior month purchase cost is recognized in COGS only with the later sale.
/// - General overhead expenses are recognized in the period incurred.
/// - Owner Drawings are direct equity distributions, strictly excluded from operating expenses and net profit.
/// - Pending sales strictly omit revenue and net profit (no invented numbers).
/// - Pure read-only: zero financial mutations or ledger writes.
class ProfitabilityReportService {
  ProfitabilityReportService({
    required this.db,
    ProjectionsService? projectionsService,
  }) : projectionsService = projectionsService ?? ProjectionsService(db);

  final AppDatabase db;
  final ProjectionsService projectionsService;

  /// Fetches period Profit & Loss and deals profitability projections.
  Future<
    ({
      BusinessProfitAndLossProjection pnl,
      List<DealProfitabilityProjection> deals,
    })
  >
  getProfitabilityReport(PeriodDateFilter filter) async {
    return db.transaction(() async {
      final pnl = await projectionsService.getBusinessProfitAndLoss(
        fromDate: filter.fromDate,
        toDate: filter.toDate,
      );
      final deals = await projectionsService.getDealsProfitability(
        fromDate: filter.fromDate,
        toDate: filter.toDate,
      );
      return (pnl: pnl, deals: deals);
    });
  }

  /// Streams reactive updates to the profitability report.
  Stream<
    ({
      BusinessProfitAndLossProjection pnl,
      List<DealProfitabilityProjection> deals,
    })
  >
  watchProfitabilityReport(PeriodDateFilter filter) {
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {
            db.deals,
            db.purchases,
            db.sales,
            db.expenseVouchers,
            db.expenseLines,
            db.journalEntries,
            db.journalLines,
            db.virtualInventoryLots,
            db.paymentVouchers,
          },
        )
        .watch()
        .asyncMap((_) => getProfitabilityReport(filter));
  }

  /// Generates pure-read CSV output for the Profitability Report (CT-071 / CT-076).
  String generateCsvReport({
    required BusinessProfitAndLossProjection pnl,
    required List<DealProfitabilityProjection> deals,
  }) {
    final buffer = StringBuffer();

    // 1. Executive Income Statement Section
    buffer.writeln('=== PERIOD INCOME STATEMENT & FINANCIAL PERFORMANCE ===');
    buffer.writeln('Section,Metric,Amount (PKR),Notes');
    buffer.writeln(
      '1. Revenue,Operating Sales Revenue,${pnl.totalRevenue.paisa ~/ 100},From ${pnl.finalizedDealsCount} finalized sales',
    );
    buffer.writeln(
      '2. COGS,Coal Purchase Cost Basis,${pnl.coalPurchaseCogs.paisa ~/ 100},Mine purchase cost released on finalized sales',
    );
    buffer.writeln(
      '2. COGS,Direct Landed Expenses,${pnl.directExpensesCogs.paisa ~/ 100},Attributed freight and direct handling costs',
    );
    buffer.writeln(
      '2. COGS,Total Cost of Goods Sold,${pnl.totalCogs.paisa ~/ 100},Total Landed COGS recognized upon sale',
    );
    buffer.writeln(
      '2. Trading Cost,Full Trading Cost,${pnl.fullTradingCost.paisa ~/ 100},Full purchase cost plus direct expenses',
    );
    buffer.writeln(
      '3. Trading Profit,Trading Profit,${pnl.tradingProfit.paisa ~/ 100},Sum of completed deal profits',
    );
    buffer.writeln(
      '3. Reconciliation,Shortage COGS Adjustment,${pnl.shortageCogsAdjustment.paisa ~/ 100},Already absorbed in full trading costs',
    );
    buffer.writeln(
      '3. Gross Profit,Realized Gross Profit (Accounting),${pnl.grossProfit.paisa ~/ 100},Gross Margin: ${pnl.grossMarginPercent.toStringAsFixed(2)}%',
    );
    buffer.writeln(
      '4. Overhead,General Operating Expenses,${pnl.generalOperatingExpenses.paisa ~/ 100},Rent utilities office and general overhead',
    );
    buffer.writeln(
      '4. Overhead,Recognized Shortage Loss,${pnl.recognizedShortageLoss.paisa ~/ 100},Attributable weighbridge shortage losses',
    );
    buffer.writeln(
      '4. Reconciliation,Other Loss Adjustment,${pnl.otherRecognizedLosses.paisa ~/ 100},Recognized shortage loss less shortage COGS adjustment',
    );
    buffer.writeln(
      '5. Net Profit,Net Operating Profit,${pnl.netOperatingProfit.paisa ~/ 100},Net Margin: ${pnl.netMarginPercent.toStringAsFixed(2)}%',
    );
    buffer.writeln(
      'Equity,Owner Drawings (Equity Distribution),${pnl.ownerDrawings.paisa ~/ 100},STRICT INVARIANT: Excluded from operating profit',
    );
    buffer.writeln(
      'Assets,Unsold Virtual Inventory Cost Basis,${pnl.unsoldInventoryCostBasis.paisa ~/ 100},Active virtual inventory (${pnl.pendingDealsCount} pending sales)',
    );
    buffer.writeln();

    // 2. Itemized Deal Breakdown Section
    buffer.writeln('=== ITEMIZED DEAL PROFITABILITY LEDGER ===');
    buffer.writeln(
      'Deal Number,Status,Purchase Date,Sale Date,Purchased Weight (MT),Sold Weight (MT),'
      'Landed COGS (PKR),Sales Revenue (PKR),Trading Profit (PKR),Trading Margin (%)',
    );

    for (final d in deals) {
      final row = [
        _escapeCsv(d.dealNumber),
        d.isFinalized ? 'Completed' : 'Pending Sale',
        d.purchaseDate?.formatIso() ?? '',
        d.saleDate?.formatIso() ?? '',
        d.purchasedWeight.inMt.toStringAsFixed(3),
        d.soldWeight?.inMt.toStringAsFixed(3) ?? '',
        (d.totalLandedCogs.paisa ~/ 100).toString(),
        d.revenue != null ? (d.revenue!.paisa ~/ 100).toString() : 'Pending',
        d.grossProfit != null
            ? (d.grossProfit!.paisa ~/ 100).toString()
            : 'Pending',
        d.grossMarginPercent != null
            ? d.grossMarginPercent!.toStringAsFixed(2)
            : '',
      ];
      buffer.writeln(row.join(','));
    }

    return buffer.toString();
  }

  /// Generates a high-fidelity PDF report as [Uint8List] bytes (pure read with zero side effects).
  Future<Uint8List> generatePdfReport({
    required BusinessProfitAndLossProjection pnl,
    required List<DealProfitabilityProjection> deals,
    required DealerProfile profile,
    PeriodDateFilter? filter,
  }) async {
    final pdf = pw.Document(
      theme: await loadErpPdfTheme(),
      title: 'Deal Profitability & Period Income Statement',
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

    String scopeText = 'All-Time Financial Performance';
    final f = filter;
    if (f != null && f.fromDate != null && f.toDate != null) {
      scopeText =
          'Scope: ${f.fromDate!.formatIso()} to ${f.toDate!.formatIso()}';
    } else if (f != null && f.fromDate != null) {
      scopeText = 'Scope: From ${f.fromDate!.formatIso()}';
    } else if (f != null && f.toDate != null) {
      scopeText = 'Scope: Up to ${f.toDate!.formatIso()}';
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
                    if (address.isNotEmpty || phone.isNotEmpty)
                      pw.Text(
                        [address, phone].where((s) => s.isNotEmpty).join(' | '),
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
                      'PERIOD INCOME STATEMENT & DEAL PROFITABILITY',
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
              ],
            ),
            pw.Divider(thickness: 1, color: PdfColors.grey400),
            pw.SizedBox(height: 6),
          ],
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Afridi Coal ERP | Pure Read-Only Profitability Report | Owner Drawings Excluded From Operating Profit',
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
        build: (context) => [
          // KPI Metric Banner
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _buildPdfKpiItem(
                  'OPERATING REVENUE',
                  pnl.totalRevenue.format(),
                  '${pnl.finalizedDealsCount} Finalized Sales',
                ),
                _buildPdfKpiItem(
                  'FULL TRADING COST',
                  pnl.fullTradingCost.format(),
                  'Purchase + Landed Direct Costs',
                ),
                _buildPdfKpiItem(
                  'TRADING PROFIT',
                  pnl.tradingProfit.format(),
                  'Margin: ${pnl.tradingMarginPercent.toStringAsFixed(1)}%',
                ),
                _buildPdfKpiItem(
                  'OPERATING OVERHEAD',
                  pnl.generalOperatingExpenses.format(),
                  'General Overhead',
                ),
                _buildPdfKpiItem(
                  'NET OPERATING PROFIT',
                  pnl.netOperatingProfit.format(),
                  'Net Margin: ${pnl.netMarginPercent.toStringAsFixed(1)}%',
                ),
                _buildPdfKpiItem(
                  'OWNER DRAWINGS',
                  pnl.ownerDrawings.format(),
                  'Equity (Excluded from Profit)',
                ),
                _buildPdfKpiItem(
                  'VIRTUAL INVENTORY',
                  pnl.unsoldInventoryCostBasis.format(),
                  '${pnl.pendingDealsCount} Pending Sales',
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // Income Statement Schedule
          pw.Text(
            '1. Executive Income Statement Schedule',
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey800,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: [
              'Schedule Line',
              'Classification',
              'Amount (PKR)',
              'Accounting Notes',
            ],
            headerStyle: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xff141b2b),
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellAlignment: pw.Alignment.centerLeft,
            data: [
              [
                'Operating Sales Revenue',
                'Gross Revenue',
                pnl.totalRevenue.format(),
                'Realized from ${pnl.finalizedDealsCount} finalized sales in period',
              ],
              [
                'Coal Purchase Cost',
                'COGS Component',
                '(${pnl.coalPurchaseCogs.format()})',
                'Raw coal cost released upon sale',
              ],
              [
                'Direct Landed Expenses',
                'COGS Component',
                '(${pnl.directExpensesCogs.format()})',
                'Attributed freight, loading, and weighbridge',
              ],
              [
                'Total Cost of Goods Sold',
                'Total COGS',
                '(${pnl.totalCogs.format()})',
                'Total landed cost recognized in period',
              ],
              [
                'Full Trading Cost',
                'Trading Cost',
                pnl.fullTradingCost.format(),
                'Full purchase and direct expenses',
              ],
              [
                'Trading Profit',
                'Trading Result',
                pnl.tradingProfit.format(),
                'Sum of completed deal profits',
              ],
              [
                'Shortage COGS Adjustment',
                'Reconciliation',
                pnl.shortageCogsAdjustment.format(),
                'Already absorbed in full trading cost',
              ],
              [
                'Realized Gross Profit (Accounting)',
                'Gross Margin',
                pnl.grossProfit.format(),
                'Gross Margin: ${pnl.grossMarginPercent.toStringAsFixed(2)}%',
              ],
              [
                'General Operating Overhead',
                'Period Expense',
                '(${pnl.generalOperatingExpenses.format()})',
                'Rent, office, utilities, salaries, tea',
              ],
              [
                'Recognized Shortage Loss',
                'Period Loss',
                '(${pnl.recognizedShortageLoss.format()})',
                'Dealer-borne weighbridge transit shortages',
              ],
              [
                'Other Loss Adjustment',
                'Reconciliation',
                pnl.otherRecognizedLosses.format(),
                'Shortage loss less shortage COGS adjustment',
              ],
              [
                'Net Operating Profit',
                'Operating Net',
                pnl.netOperatingProfit.format(),
                'Net Margin: ${pnl.netMarginPercent.toStringAsFixed(2)}%',
              ],
              [
                'Owner Drawings (Informational)',
                'Equity Distribution',
                pnl.ownerDrawings.format(),
                'STRICT INVARIANT: Equity movement, not an operating expense',
              ],
              [
                'Virtual Inventory Valuation (Informational)',
                'Current Asset',
                pnl.unsoldInventoryCostBasis.format(),
                '${pnl.pendingDealsCount} unsold deals held at capitalized cost basis',
              ],
            ],
          ),
          pw.SizedBox(height: 14),

          // Itemized Deal Breakdown
          if (deals.isNotEmpty) ...[
            pw.Text(
              '2. Itemized Deal Profitability Breakdown (${deals.length} deals)',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blueGrey800,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: [
                'Deal #',
                'Status',
                'Purchase Date',
                'Sale Date',
                'Purchased (MT)',
                'Sold (MT)',
                'Landed COGS',
                'Revenue',
                'Trading Profit',
                'Margin %',
              ],
              headerStyle: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xff141b2b),
              ),
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              cellAlignment: pw.Alignment.centerLeft,
              data: deals.map((d) {
                return [
                  d.dealNumber,
                  d.isFinalized ? 'Completed' : 'Pending Sale',
                  d.purchaseDate?.formatIso() ?? '-',
                  d.saleDate?.formatIso() ?? '-',
                  d.purchasedWeight.inMt.toStringAsFixed(3),
                  d.soldWeight?.inMt.toStringAsFixed(3) ?? '-',
                  d.totalLandedCogs.format(),
                  d.revenue?.format() ?? 'Pending',
                  d.grossProfit?.format() ?? 'Pending',
                  d.grossMarginPercent != null
                      ? '${d.grossMarginPercent!.toStringAsFixed(1)}%'
                      : '-',
                ];
              }).toList(),
            ),
          ],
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

  String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
