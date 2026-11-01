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
import '../models/purchase_report_models.dart';

/// Pure read-only service for generating Coal Purchase and Landed Cost reports (CT-068).
///
/// Invariants (PRD-REP-01, DT-02, CT-068 Acceptance, AGENTS.md):
/// - Scoped strictly by `purchase_date` per v5 DT-02.
/// - Includes all committed purchases (both completed deals and unsold pending sales).
/// - Excludes uncommitted draft deals and reversed deals.
/// - NO supplier payment inferred: payment settlement is derived SOLELY from unreversed
///   vouchers explicitly linked to this deal (CT-046 / FN-04).
/// - Direct landed costs (CT-051 / CT-065 freight) are capitalized before sale and
///   never double-counted.
/// - Pure read-only: zero financial mutations or ledger writes.
class PurchaseReportService {
  PurchaseReportService({required this.db});

  final AppDatabase db;

  /// Fetches the purchase report items and summary according to the specified filter.
  Future<({List<PurchaseReportItem> items, PurchaseReportSummary summary})>
  getPurchaseReport(PurchaseReportFilter filter) async {
    // 1. Fetch all committed deals (exclude drafts and reversed)
    final deals =
        await (db.select(db.deals)
              ..where((tbl) => tbl.status.isNotIn(['draft', 'reversed']))
              ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
            .get();

    if (deals.isEmpty) {
      return (
        items: <PurchaseReportItem>[],
        summary: PurchaseReportSummary.fromItems([]),
      );
    }

    // 2. Fetch all purchases
    final purchases = await db.select(db.purchases).get();
    final purchaseMap = {for (final p in purchases) p.dealId: p};

    // 3. Fetch master parties (suppliers & customers)
    final parties = await db.select(db.parties).get();
    final partyMap = {for (final p in parties) p.id: p.name};

    // 4. Fetch master trucks & drivers
    final trucks = await db.select(db.trucks).get();
    final truckMap = {for (final t in trucks) t.id: t.plateNumber};

    final drivers = await db.select(db.drivers).get();
    final driverMap = {for (final d in drivers) d.id: d};

    // 5. Fetch sales (for completed deals customer reference)
    final sales = await (db.select(
      db.sales,
    )..where((sale) => sale.status.equals('finalized'))).get();
    final saleMap = {for (final s in sales) s.dealId: s};

    // 6. Fetch direct expenses / landed costs attributed to deals (CT-051 / CT-065)
    final directExpenseLines =
        await (db.select(db.expenseLines)..where(
              (tbl) =>
                  tbl.category.isNotValue('general') & tbl.dealId.isNotNull(),
            ))
            .get();
    final directExpensesByDeal = <String, int>{};
    for (final el in directExpenseLines) {
      final dId = el.dealId!;
      directExpensesByDeal[dId] =
          (directExpensesByDeal[dId] ?? 0) + el.amountPaisa;
    }

    // 7. Fetch unreversed payment vouchers linked explicitly to deals for supplier payments (CT-046 / FN-04)
    // Strictly NO supplier payment inferred: unreferenced vouchers do not update deal settlement!
    final paymentVouchers =
        await (db.select(db.paymentVouchers)..where(
              (tbl) =>
                  tbl.voucherType.equals('party_payment_made') &
                  tbl.dealId.isNotNull() &
                  tbl.isReversed.equals(false),
            ))
            .get();
    final supplierPaidByDeal = <String, int>{};
    for (final pv in paymentVouchers) {
      final dId = pv.dealId!;
      supplierPaidByDeal[dId] = (supplierPaidByDeal[dId] ?? 0) + pv.amountPaisa;
    }

    // 8. Assemble raw purchase report items
    final rawItems = <PurchaseReportItem>[];

    for (final deal in deals) {
      final purchase = purchaseMap[deal.id];
      if (purchase == null) continue; // Safety check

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

      // Customer sale info if finalized
      final sale = saleMap[deal.id];
      final customerName = sale != null ? partyMap[sale.customerPartyId] : null;
      final saleDate = sale != null ? BusinessDate.parse(sale.saleDate) : null;

      rawItems.add(
        PurchaseReportItem(
          dealId: DealId(deal.id),
          dealNumber: deal.dealNumber,
          dealStatus: deal.status,
          purchaseDate: purchaseDate,
          supplierPartyId: PartyId(purchase.supplierPartyId),
          supplierName: supplierName,
          truckPlate: truckPlate,
          driverName: driver?.name,
          driverPhone: driver?.phone,
          mineName: purchase.mineName,
          loadingWeight: loadingWeight,
          purchaseRate: purchaseRate,
          purchaseCost: purchaseCost,
          directExpenses: directExpenses,
          supplierPaidAmount: supplierPaidAmount,
          supplierPaymentStatus: paymentStatus,
          customerName: customerName,
          saleDate: saleDate,
        ),
      );
    }

    // 9. Apply filters
    final filtered = rawItems.where((item) {
      // Date range scoped by purchase_date (DT-02 invariant)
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

      // Deal status filter ('pending_sale' vs 'completed')
      if (filter.dealStatus != null &&
          filter.dealStatus!.isNotEmpty &&
          filter.dealStatus != 'all') {
        if (filter.dealStatus == 'pending_sale' && !item.isPendingSale) {
          return false;
        }
        if (filter.dealStatus == 'completed' &&
            item.dealStatus != 'completed') {
          return false;
        }
      }

      // Supplier payment status filter (paid, partial, unpaid)
      if (filter.paymentStatus != null &&
          item.supplierPaymentStatus != filter.paymentStatus) {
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

    // 10. Order by purchase_date descending, then deal number descending
    filtered.sort((a, b) {
      final dateCmp = b.purchaseDate.compareTo(a.purchaseDate);
      if (dateCmp != 0) return dateCmp;
      return b.dealNumber.compareTo(a.dealNumber);
    });

    final summary = PurchaseReportSummary.fromItems(filtered);

    return (items: filtered, summary: summary);
  }

  /// Streams reactive updates to the purchase report whenever deals change.
  Stream<({List<PurchaseReportItem> items, PurchaseReportSummary summary})>
  watchPurchaseReport(PurchaseReportFilter filter) {
    return db
        .select(db.deals)
        .watch()
        .asyncMap((_) => getPurchaseReport(filter));
  }

  /// Generates pure-read CSV output for the purchase report (CT-068 / CT-076).
  String generateCsvReport({
    required List<PurchaseReportItem> items,
    required PurchaseReportSummary summary,
  }) {
    final buffer = StringBuffer();

    // CSV Header row
    buffer.writeln(
      'Deal Number,Purchase Date,Status,Supplier Party,Origin Mine,'
      'Truck Plate,Driver,Driver Phone,Loading Weight (MT),Rate/MT (PKR),'
      'Purchase Cost (PKR),Direct Landed Costs (PKR),Total Landed Cost (PKR),'
      'Supplier Paid (PKR),Supplier Balance (PKR),Supplier Settlement Status,Customer Name,Sale Date',
    );

    // Item rows
    for (final item in items) {
      final row = [
        _escapeCsv(item.dealNumber),
        item.purchaseDate.formatIso(),
        item.isPendingSale
            ? 'Pending Sale (Unsold Inventory)'
            : 'Completed Deal',
        _escapeCsv(item.supplierName),
        _escapeCsv(item.mineName ?? ''),
        _escapeCsv(item.truckPlate ?? ''),
        _escapeCsv(item.driverName ?? ''),
        _escapeCsv(item.driverPhone ?? ''),
        item.loadingWeight.inMt.toStringAsFixed(3),
        item.purchaseRate.format(includeSymbol: false, includeUnit: false),
        (item.purchaseCost.paisa ~/ 100).toString(),
        (item.directExpenses.paisa ~/ 100).toString(),
        (item.totalLandedCost.paisa ~/ 100).toString(),
        (item.supplierPaidAmount.paisa ~/ 100).toString(),
        (item.supplierRemainingPayable.paisa ~/ 100).toString(),
        item.supplierPaymentStatus.displayName,
        _escapeCsv(item.customerName ?? 'Unsold / Pending'),
        item.saleDate?.formatIso() ?? '',
      ];
      buffer.writeln(row.join(','));
    }

    // Totals line
    buffer.writeln();
    buffer.writeln(
      'TOTALS (${summary.totalPurchasesCount} Purchases: ${summary.pendingSaleCount} Pending Sale - ${summary.completedCount} Completed),,,,,,,,'
      '${summary.totalPurchasedWeight.inMt.toStringAsFixed(3)},${summary.averagePurchaseRate.format(includeSymbol: false, includeUnit: false)},'
      '${summary.totalPurchaseCost.paisa ~/ 100},${summary.totalDirectExpenses.paisa ~/ 100},${summary.totalLandedCost.paisa ~/ 100},'
      '${summary.totalSupplierPaid.paisa ~/ 100},${summary.totalSupplierRemainingPayable.paisa ~/ 100},'
      '(${summary.paidCount} Paid / ${summary.partialCount} Partial / ${summary.unpaidCount} Unpaid),,',
    );

    return buffer.toString();
  }

  /// Generates a high-fidelity PDF report as [Uint8List] bytes (pure read with zero side effects).
  Future<Uint8List> generatePdfReport({
    required List<PurchaseReportItem> items,
    required PurchaseReportSummary summary,
    required DealerProfile profile,
    PurchaseReportFilter? filter,
  }) async {
    final pdf = pw.Document(
      title: 'Coal Purchase Report',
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

    String scopeText = 'All-Time Committed Purchases';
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
                      'COAL PURCHASE REPORT (CT-068)',
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.amber800,
                      ),
                    ),
                    pw.Text(
                      scopeText,
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Divider(thickness: 1, color: PdfColors.grey300),
            pw.SizedBox(height: 6),
          ],
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Pure read-only report. Scoped strictly by purchase_date. No supplier payment inferred.',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
          ],
        ),
        build: (context) => [
          // KPI Summary Box
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _buildPdfKpiItem(
                  'Total Purchases',
                  '${summary.totalPurchasesCount}',
                  '${summary.pendingSaleCount} Pending | ${summary.completedCount} Finalized',
                ),
                _buildPdfKpiItem(
                  'Purchased Weight',
                  summary.totalPurchasedWeight.format(),
                  'Initial loading MT',
                ),
                _buildPdfKpiItem(
                  'Avg Rate / MT',
                  summary.averagePurchaseRate.format(),
                  'Weighted average',
                ),
                _buildPdfKpiItem(
                  'Purchase Cost',
                  summary.totalPurchaseCost.format(),
                  'Supplier invoice basis',
                ),
                _buildPdfKpiItem(
                  'Direct Landed Costs',
                  summary.totalDirectExpenses.format(),
                  'Freight & handling (CT-051)',
                ),
                _buildPdfKpiItem(
                  'Total Landed Cost',
                  summary.totalLandedCost.format(),
                  'Attributable COGS basis',
                ),
                _buildPdfKpiItem(
                  'Supplier Settled',
                  summary.totalSupplierPaid.format(),
                  '${summary.paidCount} Paid | ${summary.unpaidCount} Unpaid',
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
              'Status',
              'Supplier Party',
              'Mine / Origin',
              'Truck / Driver',
              'Weight (MT)',
              'Rate/MT',
              'Purchase Cost',
              'Direct Costs',
              'Total Landed',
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
                item.isPendingSale ? 'Pending Sale' : 'Completed',
                item.supplierName,
                item.mineName ?? '-',
                '${item.truckPlate ?? '-'}\n${item.driverName ?? ''}',
                item.loadingWeight.inMt.toStringAsFixed(3),
                item.purchaseRate.format(),
                item.purchaseCost.format(),
                item.directExpenses.format(),
                item.totalLandedCost.format(),
                '${item.supplierPaymentStatus.displayName}\n(Paid: ${item.supplierPaidAmount.format()})',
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
