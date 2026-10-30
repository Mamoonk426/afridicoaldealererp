import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/accounting/projections_models.dart';
import '../../../core/database/app_database.dart' hide DealerProfile;
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';
import '../../settings/models/dealer_profile.dart';
import '../models/pending_sale_report_models.dart';

/// Pure read-only service for generating Pending-Sale (Unsold Virtual Inventory) reports (CT-070).
///
/// Invariants (PRD-REP-01, DT-02, CT-070 Acceptance, AGENTS.md):
/// - Scoped strictly by `purchase_date` per v5 DT-02.
/// - Includes committed purchases lacking a finalized sale (`deals.status == 'pending_sale'`).
/// - Strictly NO completed deals or uncommitted draft deals.
/// - Strictly NO customer, sale rate, revenue, or profit invention!
/// - Total inventory valuation includes purchase cost + capitalized direct landed expenses.
/// - Supplier settlement status is derived SOLELY from explicitly linked unreversed vouchers (CT-046 / FN-04).
/// - Pure read-only: zero financial mutations or ledger writes.
class PendingSaleReportService {
  PendingSaleReportService({required this.db});

  final AppDatabase db;

  /// Fetches the pending-sale report items and summary according to the specified filter.
  Future<
    ({List<PendingSaleReportItem> items, PendingSaleReportSummary summary})
  >
  getPendingSaleReport(
    PendingSaleReportFilter filter, {
    DateTime? currentDate,
  }) async {
    // 1. Fetch pending_sale deals only (strictly exclude draft, completed, reversed)
    final deals =
        await (db.select(db.deals)
              ..where((tbl) => tbl.status.equals('pending_sale'))
              ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
            .get();

    if (deals.isEmpty) {
      return (
        items: <PendingSaleReportItem>[],
        summary: PendingSaleReportSummary.fromItems([]),
      );
    }

    final pendingDealIds = deals.map((d) => d.id).toSet();
    final dealMap = {for (final d in deals) d.id: d};

    // 2. Fetch purchases for these pending deals
    final purchases = await (db.select(
      db.purchases,
    )..where((tbl) => tbl.dealId.isIn(pendingDealIds))).get();

    if (purchases.isEmpty) {
      return (
        items: <PendingSaleReportItem>[],
        summary: PendingSaleReportSummary.fromItems([]),
      );
    }

    // 3. Fetch master parties (suppliers)
    final parties = await db.select(db.parties).get();
    final partyMap = {for (final p in parties) p.id: p.name};

    // 4. Fetch master trucks & drivers
    final trucks = await db.select(db.trucks).get();
    final truckMap = {for (final t in trucks) t.id: t.plateNumber};

    final drivers = await db.select(db.drivers).get();
    final driverMap = {for (final d in drivers) d.id: d};

    // 5. Fetch direct expenses / landed costs attributed to deals (CT-051 / CT-065)
    final directExpenseLines =
        await (db.select(db.expenseLines)..where(
              (tbl) =>
                  tbl.category.isNotValue('general') &
                  tbl.dealId.isNotNull() &
                  tbl.dealId.isIn(pendingDealIds),
            ))
            .get();
    final directExpensesByDeal = <String, int>{};
    for (final el in directExpenseLines) {
      final dId = el.dealId!;
      directExpensesByDeal[dId] =
          (directExpensesByDeal[dId] ?? 0) + el.amountPaisa;
    }

    // 6. Fetch unreversed supplier payments linked explicitly to deals (CT-046 / FN-04)
    // Strictly NO supplier payment inferred: unreferenced vouchers do not update deal settlement!
    final paymentVouchers =
        await (db.select(db.paymentVouchers)..where(
              (tbl) =>
                  tbl.voucherType.equals('party_payment_made') &
                  tbl.dealId.isNotNull() &
                  tbl.dealId.isIn(pendingDealIds) &
                  tbl.isReversed.equals(false),
            ))
            .get();
    final supplierPaidByDeal = <String, int>{};
    for (final pv in paymentVouchers) {
      final dId = pv.dealId!;
      supplierPaidByDeal[dId] = (supplierPaidByDeal[dId] ?? 0) + pv.amountPaisa;
    }

    // 7. Assemble raw pending-sale report items
    final rawItems = <PendingSaleReportItem>[];

    for (final purchase in purchases) {
      final deal = dealMap[purchase.dealId];
      if (deal == null) continue;

      final supplierName =
          partyMap[purchase.supplierPartyId] ?? 'Unknown Supplier';
      final truckPlate = purchase.truckId != null
          ? truckMap[purchase.truckId]
          : null;
      final driver = purchase.driverId != null
          ? driverMap[purchase.driverId]
          : null;

      final purchaseDate = BusinessDate.parse(purchase.purchaseDate);
      final loadingWeight = WeightMt.fromKg(purchase.purchasedWeightKg);
      final purchaseRate = RatePerMt.fromPaisa(purchase.ratePaisaPerMt);
      final purchaseCost = PkrAmount.fromPaisa(purchase.totalAmountPaisa);

      final directExpensesPaisa = directExpensesByDeal[deal.id] ?? 0;
      final directExpenses = PkrAmount.fromPaisa(directExpensesPaisa);

      // Supplier Settlement (CT-046 / FN-04)
      final paidPaisa = supplierPaidByDeal[deal.id] ?? 0;
      final supplierPaidAmount = PkrAmount.fromPaisa(paidPaisa);

      DealPaymentStatus paymentStatus;
      if (paidPaisa >= purchase.totalAmountPaisa) {
        paymentStatus = DealPaymentStatus.paid;
      } else if (paidPaisa > 0) {
        paymentStatus = DealPaymentStatus.partial;
      } else {
        paymentStatus = DealPaymentStatus.unpaid;
      }

      rawItems.add(
        PendingSaleReportItem(
          dealId: DealId(deal.id),
          dealNumber: deal.dealNumber,
          purchaseDate: purchaseDate,
          supplierPartyId: PartyId(purchase.supplierPartyId),
          supplierName: supplierName,
          loadingWeight: loadingWeight,
          purchaseRate: purchaseRate,
          purchaseCost: purchaseCost,
          directExpenses: directExpenses,
          truckPlate: truckPlate,
          driverName: driver?.name,
          driverPhone: driver?.phone,
          mineName: purchase.mineName,
          supplierPaidAmount: supplierPaidAmount,
          supplierPaymentStatus: paymentStatus,
          currentDate: currentDate,
        ),
      );
    }

    // 8. Apply filters
    final filtered = rawItems.where((item) {
      // Date range scoped strictly by purchase_date (DT-02 invariant)
      if (filter.fromDate != null &&
          item.purchaseDate.isBefore(filter.fromDate!)) {
        return false;
      }
      if (filter.toDate != null && item.purchaseDate.isAfter(filter.toDate!)) {
        return false;
      }

      // Supplier party filter
      if (filter.supplierPartyId != null &&
          item.supplierPartyId != filter.supplierPartyId) {
        return false;
      }

      // Supplier payment status filter (paid, partial, unpaid)
      if (filter.supplierPaymentStatus != null &&
          item.supplierPaymentStatus != filter.supplierPaymentStatus) {
        return false;
      }

      // Text search query
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        final dealMatch = item.dealNumber.toLowerCase().contains(q);
        final suppMatch = item.supplierName.toLowerCase().contains(q);
        final mineMatch = item.mineName?.toLowerCase().contains(q) ?? false;
        final plateMatch = item.truckPlate?.toLowerCase().contains(q) ?? false;
        final driverMatch = item.driverName?.toLowerCase().contains(q) ?? false;
        if (!dealMatch &&
            !suppMatch &&
            !mineMatch &&
            !plateMatch &&
            !driverMatch) {
          return false;
        }
      }

      return true;
    }).toList();

    // 9. Order by purchase_date descending, then deal number descending
    filtered.sort((a, b) {
      final dateCmp = b.purchaseDate.compareTo(a.purchaseDate);
      if (dateCmp != 0) return dateCmp;
      return b.dealNumber.compareTo(a.dealNumber);
    });

    final summary = PendingSaleReportSummary.fromItems(filtered);

    return (items: filtered, summary: summary);
  }

  /// Streams reactive updates to the pending-sale report whenever deals change.
  Stream<
    ({List<PendingSaleReportItem> items, PendingSaleReportSummary summary})
  >
  watchPendingSaleReport(PendingSaleReportFilter filter) {
    return db
        .select(db.deals)
        .watch()
        .asyncMap((_) => getPendingSaleReport(filter));
  }

  /// Generates pure-read CSV output for the pending-sale report (CT-070 / CT-076).
  String generateCsvReport({
    required List<PendingSaleReportItem> items,
    required PendingSaleReportSummary summary,
  }) {
    final buffer = StringBuffer();

    // CSV Header row
    buffer.writeln(
      'Deal Number,Purchase Date,Holding Days,Supplier Party,Origin Mine,'
      'Truck Plate,Driver,Driver Phone,Unsold Weight (MT),Purchase Rate/MT (PKR),'
      'Purchase Cost Basis (PKR),Direct Landed Costs (PKR),Total Inventory Cost Basis (PKR),'
      'Supplier Paid (PKR),Supplier Balance (PKR),Supplier Settlement Status',
    );

    // Item rows
    for (final item in items) {
      final row = [
        _escapeCsv(item.dealNumber),
        item.purchaseDate.formatIso(),
        item.holdingDays.toString(),
        _escapeCsv(item.supplierName),
        _escapeCsv(item.mineName ?? ''),
        _escapeCsv(item.truckPlate ?? ''),
        _escapeCsv(item.driverName ?? ''),
        _escapeCsv(item.driverPhone ?? ''),
        item.loadingWeight.inMt.toStringAsFixed(3),
        item.purchaseRate.format(includeSymbol: false, includeUnit: false),
        (item.purchaseCost.paisa ~/ 100).toString(),
        (item.directExpenses.paisa ~/ 100).toString(),
        (item.totalInventoryCostBasis.paisa ~/ 100).toString(),
        (item.supplierPaidAmount.paisa ~/ 100).toString(),
        (item.supplierRemainingPayable.paisa ~/ 100).toString(),
        item.supplierPaymentStatus.displayName,
      ];
      buffer.writeln(row.join(','));
    }

    // Totals line
    buffer.writeln();
    buffer.writeln(
      'TOTALS (${summary.totalPendingDealsCount} Pending Sales / Virtual Inventory loads),,,,,,,,'
      '${summary.totalUnsoldWeight.inMt.toStringAsFixed(3)},'
      '${summary.averagePurchaseRate.format(includeSymbol: false, includeUnit: false)},'
      '${summary.totalPurchaseCost.paisa ~/ 100},'
      '${summary.totalDirectExpenses.paisa ~/ 100},'
      '${summary.totalInventoryCostBasis.paisa ~/ 100},'
      '${summary.totalSupplierPaid.paisa ~/ 100},'
      '${summary.totalSupplierRemainingPayable.paisa ~/ 100},'
      '(${summary.paidCount} Paid / ${summary.partialCount} Partial / ${summary.unpaidCount} Unpaid)',
    );

    return buffer.toString();
  }

  /// Generates a high-fidelity PDF report as [Uint8List] bytes (pure read with zero side effects).
  Future<Uint8List> generatePdfReport({
    required List<PendingSaleReportItem> items,
    required PendingSaleReportSummary summary,
    required DealerProfile profile,
    PendingSaleReportFilter? filter,
  }) async {
    final pdf = pw.Document(
      title: 'Coal Pending-Sale & Virtual Inventory Report',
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

    String scopeText = 'All-Time Unsold Virtual Inventory';
    final f = filter;
    if (f != null && f.fromDate != null && f.toDate != null) {
      scopeText =
          'Scope: ${f.fromDate!.formatIso()} to ${f.toDate!.formatIso()} (by purchase_date)';
    } else if (f != null && f.fromDate != null) {
      scopeText = 'Scope: From ${f.fromDate!.formatIso()} (by purchase_date)';
    } else if (f != null && f.toDate != null) {
      scopeText = 'Scope: Up to ${f.toDate!.formatIso()} (by purchase_date)';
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
                      'PENDING-SALE (VIRTUAL INVENTORY) REPORT',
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
              'Afridi Coal ERP | Pure Read-Only Pending-Sale Report | Zero Invented Profit or Price',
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
                  'UNSOLD DEALS',
                  '${summary.totalPendingDealsCount} Loads',
                  'Virtual Inventory',
                ),
                _buildPdfKpiItem(
                  'UNSOLD WEIGHT',
                  '${summary.totalUnsoldWeight.inMt.toStringAsFixed(2)} MT',
                  'Avg Rate: ${summary.averagePurchaseRate.format()}',
                ),
                _buildPdfKpiItem(
                  'PURCHASE COST BASIS',
                  summary.totalPurchaseCost.format(),
                  'Raw Mine Cost',
                ),
                _buildPdfKpiItem(
                  'DIRECT LANDED COSTS',
                  summary.totalDirectExpenses.format(),
                  'Freight & Handling',
                ),
                _buildPdfKpiItem(
                  'TOTAL INVENTORY BASIS',
                  summary.totalInventoryCostBasis.format(),
                  'Capitalized Value',
                ),
                _buildPdfKpiItem(
                  'SUPPLIER SETTLEMENT',
                  'Paid: ${summary.totalSupplierPaid.format()}',
                  'Payable: ${summary.totalSupplierRemainingPayable.format()}',
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Items Table
          pw.TableHelper.fromTextArray(
            headers: [
              'Deal #',
              'Purchase Date',
              'Days Held',
              'Supplier Party',
              'Mine / Origin',
              'Truck / Driver',
              'Weight (MT)',
              'Rate/MT',
              'Purchase Cost',
              'Landed Costs',
              'Total Valuation',
              'Settlement',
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
                item.purchaseDate.formatIso(),
                '${item.holdingDays} d',
                item.supplierName,
                item.mineName ?? '-',
                '${item.truckPlate ?? '-'}\n${item.driverName ?? ''}',
                item.loadingWeight.inMt.toStringAsFixed(3),
                item.purchaseRate.format(),
                item.purchaseCost.format(),
                item.directExpenses.format(),
                item.totalInventoryCostBasis.format(),
                '${item.supplierPaymentStatus.displayName}\n(Bal: ${item.supplierRemainingPayable.format()})',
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
