import 'package:flutter/services.dart';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/pdf/pdf_theme.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../deals/models/deal_aggregate.dart';
import '../../deals/models/deal_financial_breakdown.dart';
import '../../expenses/models/expense_voucher.dart';
import '../../parties/models/party.dart';
import '../../settings/models/dealer_profile.dart';
import '../../trucks_drivers/models/driver.dart';
import '../../trucks_drivers/models/truck.dart';
import '../models/receipt_variant.dart';

/// Domain service generating high-fidelity PDF documents for the three receipt variants (CT-041).
///
/// Invariants:
/// - Three receipt variants share the SAME immutable deal reference (DL-08).
/// - Sale Only is strictly disabled before a finalized sale exists (DL-06).
/// - Combined document is watermarked as confidential internal record.
/// - Pure read-only: zero database mutations or ledger side effects.
/// - Business identity placeholders only if unknown.
/// - Never fabricates rate, weight, or customer/supplier names.
class ReceiptPdfService {
  const ReceiptPdfService();

  /// Generates the PDF document as [Uint8List] bytes for the requested [ReceiptVariant].
  ///
  /// Invariants (CT-041 / CT-077):
  /// - [ReceiptVariant.combined] exposes both inward purchase cost and outward selling price,
  ///   and strictly requires [isInternalAuthorized] == true.
  /// - [ReceiptVariant.purchaseOnly] and [ReceiptVariant.saleOnly] are single-legged documents.
  Future<Uint8List> generateReceiptPdf({
    required ReceiptVariant variant,
    required DealAggregate aggregate,
    required DealerProfile profile,
    Party? supplier,
    Party? customer,
    Truck? truck,
    Driver? driver,
    List<ExpenseLine> directExpenses = const [],
    bool isInternalAuthorized = false,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
  }) async {
    // 1. Invariant: Sale-only and Combined are disabled before sale finalization (DL-06)
    if (variant == ReceiptVariant.saleOnly &&
        (aggregate.sale == null || !aggregate.sale!.isFinalized)) {
      throw const ValidationFailure(
        message:
            'Sale receipt disabled until customer sale is finalized (DL-06).',
      );
    }
    if (variant == ReceiptVariant.combined &&
        (aggregate.sale == null || !aggregate.sale!.isFinalized)) {
      throw const ValidationFailure(
        message: 'Combined receipt requires a committed purchase and finalized customer sale.',
      );
    }
    if (variant == ReceiptVariant.purchaseOnly && aggregate.purchase == null) {
      throw const ValidationFailure(
        message: 'Purchase receipt requires a recorded purchase.',
      );
    }

    // 2. Invariant (CT-077): Combined document exposes both internal purchase cost and selling price.
    // Strictly requires explicit internal authorization choice.
    if (variant == ReceiptVariant.combined && !isInternalAuthorized) {
      throw const ValidationFailure(
        message: 'Combined document exposes confidential purchase cost and selling price; explicit internal authorization required (CT-077).',
      );
    }

    final branding = pw.MemoryImage(
      (await rootBundle.load(ErpAssets.companyLogo)).buffer.asUint8List(),
    );
    final doc = pw.Document(
      theme: await loadErpPdfTheme(),
      title: '${aggregate.deal.dealNumber} - ${variant.title}',
      author: profile.businessName.isNotEmpty
          ? profile.businessName
          : 'Afridi Coal Traders',
    );

    final breakdown = DealFinancialBreakdown.fromAggregate(aggregate);
    final businessName = profile.businessName.trim().isNotEmpty
        ? profile.businessName.trim()
        : 'Afridi Coal Traders';
    final businessAddress = profile.address?.trim().isNotEmpty == true
        ? profile.address!.trim()
        : 'Main Bypass Road, Quetta, Balochistan';
    final businessPhone = profile.contactPhone?.trim().isNotEmpty == true
        ? profile.contactPhone!.trim()
        : '0300-1234567';

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(40),
        build: (pw.Context context) {
          return [
            // 1. Confidential Watermark Banner for Combined
            if (variant == ReceiptVariant.combined) ...[
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(
                  vertical: 4,
                  horizontal: 8,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.amber50,
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: PdfColors.amber800, width: 0.8),
                ),
                child: pw.Center(
                  child: pw.Text(
                    'INTERNAL DEALER RECORD -- STRICTLY CONFIDENTIAL -- NOT FOR EXTERNAL DISTRIBUTION',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.brown900,
                    ),
                  ),
                ),
              ),
              pw.SizedBox(height: 14),
            ],

            pw.Image(branding, width: 58, height: 58, fit: pw.BoxFit.contain),
            pw.SizedBox(height: 8),
            // 2. Business Branding & Document Header
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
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
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blueGrey900,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Wholesale Coal Merchant & Commission Agent',
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        businessAddress,
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        'Phone: $businessPhone',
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
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.blueGrey800,
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Text(
                          variant.documentHeading,
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'Deal Ref: ${aggregate.deal.dealNumber}',
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.blueGrey900,
                        ),
                      ),
                      pw.Text(
                        'Date: ${_getDocDate(variant, aggregate)}',
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          color: PdfColors.grey800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Divider(thickness: 1, color: PdfColors.grey400),
            pw.SizedBox(height: 12),

            // 3. Party & Transit Information Block
            _buildPartySection(
              variant,
              aggregate,
              supplier,
              customer,
              truck,
              driver,
            ),
            pw.SizedBox(height: 16),

            // Keep the itemized table and signatures on the same page.
            pw.Inseparable(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    variant == ReceiptVariant.combined
                        ? 'SETTLEMENT PARTICULARS'
                        : 'COMMODITY PARTICULARS',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.blueGrey900,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  _buildTable(
                    variant,
                    aggregate,
                    breakdown,
                    directExpenses: directExpenses,
                  ),
                  pw.SizedBox(height: 24),

                  // 5. Signature Lines
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        children: [
                          pw.Container(
                            width: 160,
                            height: 0.8,
                            color: PdfColors.grey600,
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'Authorized Dealer Signature',
                            style: const pw.TextStyle(
                              fontSize: 8.5,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                      pw.Column(
                        children: [
                          pw.Container(
                            width: 160,
                            height: 0.8,
                            color: PdfColors.grey600,
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            variant == ReceiptVariant.purchaseOnly
                                ? 'Supplier / Representative'
                                : (variant == ReceiptVariant.saleOnly
                                      ? 'Customer / Receiver'
                                      : 'Audit Verification'),
                            style: const pw.TextStyle(
                              fontSize: 8.5,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 14),
                  pw.Center(
                    child: pw.Text(
                      'Pure read-only document generated for deal ${aggregate.deal.dealNumber}. Zero ledger alterations.',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ];
        },
      ),
    );

    return doc.save();
  }

  static String _getDocDate(ReceiptVariant variant, DealAggregate aggregate) {
    if (variant == ReceiptVariant.purchaseOnly && aggregate.purchase != null) {
      return aggregate.purchase!.purchaseDate.toIsoDate();
    }
    if (variant == ReceiptVariant.saleOnly && aggregate.sale != null) {
      return aggregate.sale!.saleDate.toIsoDate();
    }
    return aggregate.sale?.saleDate.toIsoDate() ??
        aggregate.purchase?.purchaseDate.toIsoDate() ??
        '-';
  }

  static pw.Widget _buildPartySection(
    ReceiptVariant variant,
    DealAggregate aggregate,
    Party? supplier,
    Party? customer,
    Truck? truck,
    Driver? driver,
  ) {
    final purchase = aggregate.purchase;
    final sale = aggregate.sale;

    if (variant == ReceiptVariant.purchaseOnly) {
      return _partyCard(
        title: 'SUPPLIER / MINING COMPANY',
        name: supplier?.name ?? 'Not set',
        contact: supplier?.phone,
        locationLabel: 'Mine Source',
        locationValue: purchase?.mineName ?? '-',
        truckPlate: truck?.plateNumber,
        driverName: driver?.name,
      );
    }

    if (variant == ReceiptVariant.saleOnly) {
      return _partyCard(
        title: 'CUSTOMER / RECEIVING PARTY',
        name: customer?.name ?? 'Not set',
        contact: customer?.phone,
        locationLabel: 'Delivery Mine No.',
        locationValue: sale?.mineNo ?? '-',
        truckPlate: truck?.plateNumber,
        driverName: driver?.name,
      );
    }

    // Combined View: Side-by-side
    return pw.Row(
      children: [
        pw.Expanded(
          child: _partyCard(
            title: 'SUPPLIER (INBOUND)',
            name: supplier?.name ?? 'Not set',
            locationLabel: 'Mine Source',
            locationValue: purchase?.mineName ?? '-',
            truckPlate: truck?.plateNumber,
            driverName: driver?.name,
          ),
        ),
        pw.SizedBox(width: 14),
        pw.Expanded(
          child: _partyCard(
            title: 'CUSTOMER (OUTBOUND)',
            name: customer?.name ?? 'Not set',
            locationLabel: 'Mine No.',
            locationValue: sale?.mineNo ?? '-',
            truckPlate: truck?.plateNumber,
            driverName: driver?.name,
          ),
        ),
      ],
    );
  }

  static pw.Widget _partyCard({
    required String title,
    required String name,
    String? contact,
    String? locationLabel,
    String? locationValue,
    String? truckPlate,
    String? driverName,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            name,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey900,
            ),
          ),
          if (contact != null && contact.isNotEmpty)
            pw.Text(
              'Phone: $contact',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey800,
              ),
            ),
          if (locationLabel != null && locationValue != null)
            pw.Text(
              '$locationLabel: $locationValue',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey800,
              ),
            ),
          if (truckPlate != null || driverName != null)
            pw.Text(
              'Transport: ${truckPlate ?? "-"} | Driver: ${driverName ?? "-"}',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey800,
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _buildTable(
    ReceiptVariant variant,
    DealAggregate aggregate,
    DealFinancialBreakdown breakdown, {
    List<ExpenseLine> directExpenses = const [],
  }) {
    final directExpensesTotal = directExpenses.fold<PkrAmount>(
      const PkrAmount.zero(),
      (sum, e) => sum + e.amount,
    );

    if (variant == ReceiptVariant.purchaseOnly && aggregate.purchase != null) {
      final p = aggregate.purchase!;
      final rate = RatePerMt.fromPaisa(p.ratePaisaPerMt);
      final totalLandedCost = p.totalAmount + directExpensesTotal;

      return pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
        columnWidths: const {
          0: pw.FlexColumnWidth(1),
          1: pw.FlexColumnWidth(4),
          2: pw.FlexColumnWidth(2),
          3: pw.FlexColumnWidth(2.5),
          4: pw.FlexColumnWidth(3),
        },
        children: [
          _row([
            '#',
            'Description',
            'Weight (MT)',
            'Rate (PKR/MT)',
            'Total Amount',
          ], isHeader: true),
          _row([
            '1',
            'Coal (Inward Run of Mine)',
            p.purchasedWeight.format(),
            rate.format(),
            p.totalAmount.format(),
          ]),
          _footerRow('Purchase Obligation:', p.totalAmount.format(), cols: 5),
          if (directExpenses.isNotEmpty) ...[
            for (final (index, exp) in directExpenses.indexed)
              _row([
                '${index + 2}',
                'Expense: ${exp.category.displayName}${exp.notes != null && exp.notes!.isNotEmpty ? " (${exp.notes})" : ""}',
                '-',
                '-',
                exp.amount.format(),
              ]),
            _footerRow(
              'Direct Landed Expenses Total:',
              directExpensesTotal.format(),
              cols: 5,
            ),
            _footerRow(
              'Total Landed Cost Basis:',
              totalLandedCost.format(),
              cols: 5,
            ),
          ],
        ],
      );
    }

    if (variant == ReceiptVariant.saleOnly && aggregate.sale != null) {
      final s = aggregate.sale!;
      final rate = RatePerMt.fromPaisa(s.ratePaisaPerMt);
      return pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
        columnWidths: const {
          0: pw.FlexColumnWidth(1),
          1: pw.FlexColumnWidth(4),
          2: pw.FlexColumnWidth(2),
          3: pw.FlexColumnWidth(2.5),
          4: pw.FlexColumnWidth(3),
        },
        children: [
          _row([
            '#',
            'Description',
            'Delivered (MT)',
            'Rate (PKR/MT)',
            'Total Amount',
          ], isHeader: true),
          _row([
            '1',
            'Coal (Outward Finalized Sale)',
            s.soldWeight.format(),
            rate.format(),
            s.totalAmount.format(),
          ]),
          _footerRow(
            'Total Invoice Billable:',
            s.totalAmount.format(),
            cols: 5,
          ),
        ],
      );
    }

    // Combined Table
    final totalCostBasis = breakdown.purchaseCost + directExpensesTotal;
    final adjustedGrossProfit = breakdown.saleRevenue != null
        ? breakdown.saleRevenue! - totalCostBasis
        : null;
    final adjustedMarginPercent =
        breakdown.saleRevenue != null && breakdown.saleRevenue!.isPositive
        ? (adjustedGrossProfit!.paisa / breakdown.saleRevenue!.paisa) * 100.0
        : null;

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(3),
        1: pw.FlexColumnWidth(2),
        2: pw.FlexColumnWidth(2.5),
        3: pw.FlexColumnWidth(3),
      },
      children: [
        _row([
          'Leg Description',
          'Measured (MT)',
          'Rate (PKR/MT)',
          'Total Amount (PKR)',
        ], isHeader: true),
        _row([
          'Purchase (Supplier Inbound)',
          breakdown.purchasedWeight.format(),
          breakdown.purchaseRate.format(),
          breakdown.purchaseCost.format(),
        ]),
        _row([
          'Sale (Customer Outbound)',
          breakdown.soldWeight?.format() ?? '-',
          breakdown.saleRate?.format() ?? '-',
          breakdown.saleRevenue?.format() ?? '-',
        ]),
        if (breakdown.hasShortage)
          _row([
            'Transit Shortage Loss',
            '-${breakdown.shortageMt.toStringAsFixed(3)} MT',
            'Attributable',
            '(-${breakdown.weightVarianceKg! < 0 ? -breakdown.weightVarianceKg! : 0} kg)',
          ]),
        if (directExpenses.isNotEmpty) ...[
          for (final exp in directExpenses)
            _row([
              'Expense: ${exp.category.displayName}${exp.notes != null && exp.notes!.isNotEmpty ? " (${exp.notes})" : ""}',
              '-',
              '-',
              exp.amount.format(),
            ]),
          _footerRow(
            'Total Direct Landed Expenses:',
            directExpensesTotal.format(),
            cols: 4,
          ),
          _footerRow(
            'Total Landed Cost Basis:',
            totalCostBasis.format(),
            cols: 4,
          ),
        ],
        _footerRow(
          'Deal Gross Profit (${adjustedMarginPercent?.toStringAsFixed(1) ?? (breakdown.grossProfitMarginPercent?.toStringAsFixed(1) ?? "0")}%):',
          adjustedGrossProfit?.format() ??
              (breakdown.grossProfit?.format() ?? '-'),
          cols: 4,
        ),
      ],
    );
  }

  static pw.TableRow _row(List<String> cells, {bool isHeader = false}) {
    return pw.TableRow(
      decoration: isHeader
          ? const pw.BoxDecoration(color: PdfColors.grey200)
          : null,
      children: cells
          .map(
            (c) => pw.Padding(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              child: pw.Text(
                c,
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: isHeader
                      ? pw.FontWeight.bold
                      : pw.FontWeight.normal,
                  color: isHeader ? PdfColors.blueGrey900 : PdfColors.black,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  static pw.TableRow _footerRow(
    String label,
    String value, {
    required int cols,
  }) {
    final emptyCount = cols - 2;
    return pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey100),
      children: [
        for (int i = 0; i < emptyCount; i++) pw.Container(),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey900,
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blueGrey900,
            ),
          ),
        ),
      ],
    );
  }
}
