import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/accounting/projections_models.dart';
import '../../../core/database/app_database.dart' hide DealerProfile;
import '../../../core/identity/identifiers.dart';
import '../../../core/pdf/pdf_theme.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';
import '../../settings/models/dealer_profile.dart';
import '../models/sales_report_models.dart';

/// Pure read-only service for generating Coal Sales and Margin reports (CT-069).
///
/// Invariants (PRD-REP-01, DT-02, CT-069 Acceptance, AGENTS.md):
/// - Scoped strictly by `sale_date` per v5 DT-02.
/// - Finalized sales only (`deal.status == 'completed'` and `sale.status == 'finalized'`).
/// - Strictly NO pending sales or uncommitted draft deals.
/// - Strictly NO fabricated sold weight (confirmed billable sold weight).
/// - Landed COGS recognizes purchase cost + capitalized direct expenses (freight, handling, etc.).
/// - Customer collection status is derived SOLELY from explicitly linked unreversed vouchers (CT-046 / FN-05).
/// - Pure read-only: zero financial mutations or ledger writes.
class SalesReportService {
  SalesReportService({required this.db});

  final AppDatabase db;

  /// Fetches the sales report items and summary according to the specified filter.
  Future<({List<SalesReportItem> items, SalesReportSummary summary})>
  getSalesReport(SalesReportFilter filter) async {
    // 1. Fetch completed deals only (strictly exclude draft, pending_sale, reversed)
    final deals =
        await (db.select(db.deals)
              ..where(
                (tbl) =>
                    tbl.status.equals('completed') &
                    tbl.isReversed.equals(false),
              )
              ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
            .get();

    if (deals.isEmpty) {
      return (
        items: <SalesReportItem>[],
        summary: SalesReportSummary.fromItems([]),
      );
    }

    final completedDealIds = deals.map((d) => d.id).toSet();

    // 2. Fetch finalized sales for these completed deals
    final sales =
        await (db.select(db.sales)..where(
              (tbl) =>
                  tbl.status.equals('finalized') &
                  tbl.dealId.isIn(completedDealIds),
            ))
            .get();

    if (sales.isEmpty) {
      return (
        items: <SalesReportItem>[],
        summary: SalesReportSummary.fromItems([]),
      );
    }

    final dealMap = {for (final d in deals) d.id: d};

    // 3. Fetch purchases for these deals (for purchase cost and purchased loading weight)
    final purchases = await (db.select(
      db.purchases,
    )..where((tbl) => tbl.dealId.isIn(completedDealIds))).get();
    final purchaseMap = {for (final p in purchases) p.dealId: p};

    // 4. Fetch master parties (customers & suppliers)
    final parties = await db.select(db.parties).get();
    final partyMap = {for (final p in parties) p.id: p.name};

    // 5. Fetch master trucks & drivers
    final trucks = await db.select(db.trucks).get();
    final truckMap = {for (final t in trucks) t.id: t.plateNumber};

    final drivers = await db.select(db.drivers).get();
    final driverMap = {for (final d in drivers) d.id: d};

    // 6. Fetch direct expenses / landed costs attributed to deals (CT-051 / CT-065)
    final directExpenseRows =
        await (db.select(db.expenseLines).join([
              innerJoin(
                db.expenseVouchers,
                db.expenseVouchers.id.equalsExp(
                  db.expenseLines.expenseVoucherId,
                ),
              ),
            ])..where(
              db.expenseLines.dealId.isIn(completedDealIds) &
                  db.expenseVouchers.isReversed.equals(false),
            ))
            .get();
    final directExpensesByDeal = <String, int>{};
    for (final row in directExpenseRows) {
      final el = row.readTable(db.expenseLines);
      final dId = el.dealId!;
      directExpensesByDeal[dId] =
          (directExpensesByDeal[dId] ?? 0) + el.amountPaisa;
    }

    // 7. Fetch unreversed customer receipts linked explicitly to deals (CT-046 / FN-05)
    // Strictly NO customer receipt inferred: unreferenced vouchers do not update deal collection status!
    final paymentVouchers =
        await (db.select(db.paymentVouchers)..where(
              (tbl) =>
                  tbl.voucherType.equals('party_receipt_received') &
                  tbl.dealId.isNotNull() &
                  tbl.dealId.isIn(completedDealIds) &
                  tbl.isReversed.equals(false),
            ))
            .get();
    final customerCollectedByDeal = <String, int>{};
    for (final pv in paymentVouchers) {
      final dId = pv.dealId!;
      customerCollectedByDeal[dId] =
          (customerCollectedByDeal[dId] ?? 0) + pv.amountPaisa;
    }

    // 8. Assemble raw sales report items
    final rawItems = <SalesReportItem>[];

    for (final sale in sales) {
      final deal = dealMap[sale.dealId];
      if (deal == null) continue;

      final purchase = purchaseMap[sale.dealId];
      if (purchase == null || purchase.status != 'posted') continue;
      final customerName = partyMap[sale.customerPartyId] ?? 'Unknown Customer';
      final supplierName =
          partyMap[purchase.supplierPartyId] ?? 'Unknown Supplier';
      final truckPlate = truckMap[purchase.truckId];
      final driver = driverMap[purchase.driverId];

      final saleDate = BusinessDate.parse(sale.saleDate);
      final purchaseDate = BusinessDate.parse(purchase.purchaseDate);

      final soldWeight = WeightMt.fromKg(sale.soldWeightKg);
      final purchasedWeight = WeightMt.fromKg(purchase.purchasedWeightKg);

      final saleRate = RatePerMt.fromPaisa(sale.ratePaisaPerMt);
      final revenue = PkrAmount.fromPaisa(sale.totalAmountPaisa);

      final purchaseCost = PkrAmount.fromPaisa(purchase.totalAmountPaisa);

      final directExpensesPaisa = directExpensesByDeal[deal.id] ?? 0;
      final directExpenses = PkrAmount.fromPaisa(directExpensesPaisa);

      // Customer Collection (CT-046 / FN-05)
      final collectedPaisa = customerCollectedByDeal[deal.id] ?? 0;
      final customerCollectedAmount = PkrAmount.fromPaisa(collectedPaisa);

      DealPaymentStatus collectionStatus;
      if (collectedPaisa >= sale.totalAmountPaisa) {
        collectionStatus = DealPaymentStatus.paid;
      } else if (collectedPaisa > 0) {
        collectionStatus = DealPaymentStatus.partial;
      } else {
        collectionStatus = DealPaymentStatus.unpaid;
      }

      rawItems.add(
        SalesReportItem(
          dealId: DealId(deal.id),
          dealNumber: deal.dealNumber,
          saleDate: saleDate,
          purchaseDate: purchaseDate,
          customerPartyId: PartyId(sale.customerPartyId),
          customerName: customerName,
          supplierName: supplierName,
          soldWeight: soldWeight,
          purchasedWeight: purchasedWeight,
          saleRate: saleRate,
          revenue: revenue,
          purchaseCost: purchaseCost,
          directExpenses: directExpenses,
          truckPlate: truckPlate,
          driverName: driver?.name,
          driverPhone: driver?.phone,
          mineNo: sale.mineNo ?? purchase.mineName,
          customerCollectedAmount: customerCollectedAmount,
          customerCollectionStatus: collectionStatus,
        ),
      );
    }

    // 9. Apply filters
    final filtered = rawItems.where((item) {
      // Date range scoped strictly by sale_date (DT-02 invariant)
      if (filter.fromDate != null && item.saleDate.isBefore(filter.fromDate!)) {
        return false;
      }
      if (filter.toDate != null && item.saleDate.isAfter(filter.toDate!)) {
        return false;
      }

      // Customer party filter
      if (filter.customerPartyId != null &&
          item.customerPartyId != filter.customerPartyId) {
        return false;
      }

      // Collection status filter (paid, partial, unpaid)
      if (filter.collectionStatus != null &&
          item.customerCollectionStatus != filter.collectionStatus) {
        return false;
      }

      // Profitable only filter
      if (filter.profitableOnly && !item.isProfitable) {
        return false;
      }

      // Text search query
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        final dealMatch = item.dealNumber.toLowerCase().contains(q);
        final custMatch = item.customerName.toLowerCase().contains(q);
        final suppMatch = item.supplierName.toLowerCase().contains(q);
        final mineMatch = item.mineNo?.toLowerCase().contains(q) ?? false;
        final plateMatch = item.truckPlate?.toLowerCase().contains(q) ?? false;
        final driverMatch = item.driverName?.toLowerCase().contains(q) ?? false;
        if (!dealMatch &&
            !custMatch &&
            !suppMatch &&
            !mineMatch &&
            !plateMatch &&
            !driverMatch) {
          return false;
        }
      }

      return true;
    }).toList();

    // 10. Order by sale_date descending, then deal number descending
    filtered.sort((a, b) {
      final dateCmp = b.saleDate.compareTo(a.saleDate);
      if (dateCmp != 0) return dateCmp;
      return b.dealNumber.compareTo(a.dealNumber);
    });

    final summary = SalesReportSummary.fromItems(filtered);

    return (items: filtered, summary: summary);
  }

  /// Streams reactive updates to the sales report whenever deals or sales change.
  Stream<({List<SalesReportItem> items, SalesReportSummary summary})>
  watchSalesReport(SalesReportFilter filter) {
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {
            db.deals,
            db.sales,
            db.purchases,
            db.expenseVouchers,
            db.expenseLines,
            db.paymentVouchers,
            db.parties,
            db.trucks,
            db.drivers,
          },
        )
        .watch()
        .asyncMap((_) => db.transaction(() => getSalesReport(filter)));
  }

  /// Generates pure-read CSV output for the sales report (CT-069 / CT-076).
  String generateCsvReport({
    required List<SalesReportItem> items,
    required SalesReportSummary summary,
  }) {
    final buffer = StringBuffer();

    // CSV Header row
    buffer.writeln(
      'Deal Number,Sale Date,Purchase Date,Customer Party,Supplier Party,Origin Mine,'
      'Truck Plate,Driver,Driver Phone,Sold Weight (MT),Purchased Weight (MT),Weight Variance (KG),'
      'Sale Rate/MT (PKR),Revenue (PKR),Purchase Cost (PKR),Direct Landed Costs (PKR),Landed COGS (PKR),'
      'Gross Profit (PKR),Gross Margin (%),Customer Collected (PKR),Customer Receivable (PKR),Collection Status',
    );

    // Item rows
    for (final item in items) {
      final row = [
        _escapeCsv(item.dealNumber),
        item.saleDate.formatIso(),
        item.purchaseDate.formatIso(),
        _escapeCsv(item.customerName),
        _escapeCsv(item.supplierName),
        _escapeCsv(item.mineNo ?? ''),
        _escapeCsv(item.truckPlate ?? ''),
        _escapeCsv(item.driverName ?? ''),
        _escapeCsv(item.driverPhone ?? ''),
        item.soldWeight.inMt.toStringAsFixed(3),
        item.purchasedWeight.inMt.toStringAsFixed(3),
        item.weightVarianceKg.toString(),
        item.saleRate.format(includeSymbol: false, includeUnit: false),
        (item.revenue.paisa ~/ 100).toString(),
        (item.purchaseCost.paisa ~/ 100).toString(),
        (item.directExpenses.paisa ~/ 100).toString(),
        (item.landedCogs.paisa ~/ 100).toString(),
        (item.grossProfit.paisa ~/ 100).toString(),
        item.grossMarginPercent.toStringAsFixed(2),
        (item.customerCollectedAmount.paisa ~/ 100).toString(),
        (item.customerRemainingReceivable.paisa ~/ 100).toString(),
        item.customerCollectionStatus.displayName,
      ];
      buffer.writeln(row.join(','));
    }

    // Totals line
    buffer.writeln();
    buffer.writeln(
      'TOTALS (${summary.totalSalesCount} Finalized Sales: ${summary.profitableDealsCount} Profitable / ${summary.lossDealsCount} Loss),,,,,,,,,'
      '${summary.totalSoldWeight.inMt.toStringAsFixed(3)},,,'
      '${summary.averageSellingRate.format(includeSymbol: false, includeUnit: false)},'
      '${summary.totalRevenue.paisa ~/ 100},,'
      ','
      '${summary.totalLandedCogs.paisa ~/ 100},'
      '${summary.totalGrossProfit.paisa ~/ 100},'
      '${summary.overallGrossMarginPercent.toStringAsFixed(2)}%,'
      '${summary.totalCustomerCollected.paisa ~/ 100},'
      '${summary.totalCustomerReceivable.paisa ~/ 100},'
      '(${summary.paidCount} Paid / ${summary.partialCount} Partial / ${summary.unpaidCount} Unpaid)',
    );

    return buffer.toString();
  }

  /// Generates a high-fidelity PDF report as [Uint8List] bytes (pure read with zero side effects).
  Future<Uint8List> generatePdfReport({
    required List<SalesReportItem> items,
    required SalesReportSummary summary,
    required DealerProfile profile,
    SalesReportFilter? filter,
  }) async {
    final pdf = pw.Document(
      theme: await loadErpPdfTheme(),
      title: 'Coal Sales & Margin Report',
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

    String scopeText = 'All-Time Finalized Sales';
    final f = filter;
    if (f != null && f.fromDate != null && f.toDate != null) {
      scopeText =
          'Scope: ${f.fromDate!.formatIso()} to ${f.toDate!.formatIso()} (by sale_date)';
    } else if (f != null && f.fromDate != null) {
      scopeText = 'Scope: From ${f.fromDate!.formatIso()} (by sale_date)';
    } else if (f != null && f.toDate != null) {
      scopeText = 'Scope: Up to ${f.toDate!.formatIso()} (by sale_date)';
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
                      'COAL SALES & MARGIN REPORT',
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
              'Afridi Coal ERP | Pure Read-Only Sales & Landed COGS Report | Zero Financial Mutations',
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
                  'TOTAL SALES',
                  summary.totalSalesCount.toString(),
                  '${summary.profitableDealsCount} Profitable | ${summary.lossDealsCount} Loss',
                ),
                _buildPdfKpiItem(
                  'SOLD WEIGHT',
                  '${summary.totalSoldWeight.inMt.toStringAsFixed(2)} MT',
                  'Avg Rate: ${summary.averageSellingRate.format()}',
                ),
                _buildPdfKpiItem(
                  'TOTAL REVENUE',
                  summary.totalRevenue.format(),
                  'Billed Sales',
                ),
                _buildPdfKpiItem(
                  'LANDED COGS',
                  summary.totalLandedCogs.format(),
                  'Cost of Goods Sold',
                ),
                _buildPdfKpiItem(
                  'GROSS PROFIT',
                  summary.totalGrossProfit.format(),
                  'Margin: ${summary.overallGrossMarginPercent.toStringAsFixed(1)}%',
                ),
                _buildPdfKpiItem(
                  'COLLECTIONS',
                  summary.totalCustomerCollected.format(),
                  'Recv: ${summary.totalCustomerReceivable.format()}',
                ),
                _buildPdfKpiItem(
                  'SETTLEMENT',
                  '${summary.paidCount} Paid',
                  '${summary.partialCount} Part | ${summary.unpaidCount} Unpaid',
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Items Table
          pw.TableHelper.fromTextArray(
            headers: [
              'Deal #',
              'Sale Date',
              'Customer Party',
              'Supplier / Mine',
              'Truck / Driver',
              'Sold (MT)',
              'Rate/MT',
              'Revenue',
              'Landed COGS',
              'Gross Profit',
              'Margin',
              'Collection Status',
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
            data: items.map((item) {
              return [
                item.dealNumber,
                item.saleDate.formatIso(),
                item.customerName,
                '${item.supplierName}\n${item.mineNo ?? '-'}',
                '${item.truckPlate ?? '-'}\n${item.driverName ?? ''}',
                item.soldWeight.inMt.toStringAsFixed(3),
                item.saleRate.format(),
                item.revenue.format(),
                item.landedCogs.format(),
                item.grossProfit.format(),
                '${item.grossMarginPercent.toStringAsFixed(1)}%',
                '${item.customerCollectionStatus.displayName}\n(Recv: ${item.customerRemainingReceivable.format()})',
              ];
            }).toList(),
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

  String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
