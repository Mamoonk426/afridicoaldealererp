import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/accounting/active_direct_expenses_helper.dart';
import '../../../core/database/app_database.dart' hide DealerProfile;
import '../../../core/identity/identifiers.dart';
import '../../../core/pdf/pdf_theme.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../../deliveries/models/delivery_status.dart';
import '../../settings/models/dealer_profile.dart';
import '../models/dispatch_report_models.dart';

/// Pure read-only service for generating Dispatch, Weighment & Delivery logistics reports (CT-066).
///
/// Invariants (PRD-OPS-02, OP-02, CT-066 Acceptance, AGENTS.md):
/// - Pure read with zero financial side effects.
/// - Event report uses event timestamps (actual delivery, weighment, dispatch dates), not purchase or creation date.
/// - No invented weighments or delivery statuses: unperformed events remain null / unrecorded.
/// - Strictly excludes uncommitted draft deals.
/// - Transit shortage is calculated accurately from loading weight vs destination delivered weight.
class DispatchReportService {
  DispatchReportService({required this.db});

  final AppDatabase db;

  /// Fetches the dispatch report items and summary according to the specified filter.
  Future<
    ({
      List<DispatchWeighmentReportItem> items,
      DispatchWeighmentReportSummary summary,
    })
  >
  getDispatchReport(DispatchReportFilter filter) async {
    // 1. Fetch all committed deals (exclude drafts and reversed)
    final deals =
        await (db.select(db.deals)
              ..where((tbl) => tbl.status.isNotIn(['draft', 'reversed']))
              ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
            .get();

    if (deals.isEmpty) {
      return (
        items: <DispatchWeighmentReportItem>[],
        summary: DispatchWeighmentReportSummary.fromItems([]),
      );
    }

    // 2. Fetch all related purchases
    final purchases = await db.select(db.purchases).get();
    final purchaseMap = {for (final p in purchases) p.dealId: p};

    // 3. Fetch all master data (trucks, drivers, parties)
    final trucks = await db.select(db.trucks).get();
    final truckMap = {for (final t in trucks) t.id: t.plateNumber};

    final drivers = await db.select(db.drivers).get();
    final driverMap = {for (final d in drivers) d.id: d};

    final parties = await db.select(db.parties).get();
    final partyMap = {for (final p in parties) p.id: p.name};

    // 4. Fetch weighbridge slips (grouped by deal)
    final weighments = await (db.select(
      db.weighments,
    )..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])).get();
    final weighmentMap = <String, Weighment>{};
    for (final w in weighments) {
      weighmentMap.putIfAbsent(w.dealId, () => w);
    }

    // 5. Fetch destination deliveries (grouped by deal)
    final deliveries = await (db.select(
      db.deliveries,
    )..orderBy([(tbl) => OrderingTerm.desc(tbl.confirmedAt)])).get();
    final deliveryMap = <String, Delivery>{};
    for (final d in deliveries) {
      deliveryMap.putIfAbsent(d.dealId, () => d);
    }

    // 6. Fetch sales (for customer destination reference)
    final sales = await (db.select(
      db.sales,
    )..where((sale) => sale.status.equals('finalized'))).get();
    final saleMap = {for (final s in sales) s.dealId: s};

    // 7. Fetch transport freight expense lines (CT-065).
    // Reversed expense vouchers are audit-only and must never count as freight.
    final dealFreightTotals = await getActiveDirectExpensePaisaByDeal(
      db,
      category: 'freight',
    );
    final freightLines = await getActiveDirectExpenseLines(
      db,
      category: 'freight',
    );

    final dealFreightCounts = <String, int>{};
    final dealBiltyNumbers = <String, List<String>>{};

    for (final line in freightLines) {
      final dId = line.dealId!;
      dealFreightCounts[dId] = (dealFreightCounts[dId] ?? 0) + 1;

      if (line.notes != null && line.notes!.contains('Bilty:')) {
        final match = RegExp(r'Bilty:\s*([^,]+)').firstMatch(line.notes!);
        if (match != null) {
          final bilty = match.group(1)?.trim();
          if (bilty != null && bilty.isNotEmpty) {
            dealBiltyNumbers.putIfAbsent(dId, () => []).add(bilty);
          }
        }
      }
    }

    // 8. Assemble raw report items
    final rawItems = <DispatchWeighmentReportItem>[];

    for (final deal in deals) {
      final purchase = purchaseMap[deal.id];
      if (purchase == null) continue; // Safety check

      final truckPlate = purchase.truckId != null
          ? truckMap[purchase.truckId]
          : null;
      final driver = purchase.driverId != null
          ? driverMap[purchase.driverId]
          : null;
      final supplierName = partyMap[purchase.supplierPartyId];
      final dispatchDate = BusinessDate.parse(purchase.purchaseDate);
      final loadingWeight = WeightMt.fromKg(purchase.purchasedWeightKg);

      // Weighment details
      final weighment = weighmentMap[deal.id];
      final hasWeighment = weighment != null;
      final weighmentDate = hasWeighment
          ? BusinessDate.parse(weighment.weighmentDate)
          : null;
      final netWeight = hasWeighment
          ? WeightMt.fromKg(weighment.netWeightKg)
          : null;
      final grossWeight = weighment?.grossWeightKg != null
          ? WeightMt.fromKg(weighment!.grossWeightKg!)
          : null;
      final tareWeight = weighment?.tareWeightKg != null
          ? WeightMt.fromKg(weighment!.tareWeightKg!)
          : null;
      final weighmentShortage = weighment != null && weighment.shortageKg > 0
          ? WeightMt.fromKg(weighment.shortageKg)
          : null;

      // Delivery details
      final delivery = deliveryMap[deal.id];
      final hasDelivery = delivery != null;
      final deliveryDate = hasDelivery
          ? BusinessDate.parse(delivery.deliveryDate)
          : null;
      final deliveredWeight = hasDelivery
          ? WeightMt.fromKg(delivery.deliveredWeightKg)
          : null;
      final deliveryStatus = hasDelivery
          ? DeliveryStatus.fromDbValue(delivery.status)
          : null;
      final transitShortage = delivery != null && delivery.shortageKg > 0
          ? WeightMt.fromKg(delivery.shortageKg)
          : null;

      // Sale customer
      final sale = saleMap[deal.id];
      final customerName = sale != null ? partyMap[sale.customerPartyId] : null;
      final finalizedSoldWeight = sale != null
          ? WeightMt.fromKg(sale.soldWeightKg)
          : null;

      // Freight
      final freightPaisa = dealFreightTotals[deal.id] ?? 0;
      final freightCount = dealFreightCounts[deal.id] ?? 0;
      final bilties = dealBiltyNumbers[deal.id] ?? const [];

      rawItems.add(
        DispatchWeighmentReportItem(
          dealId: DealId(deal.id),
          dealNumber: deal.dealNumber,
          dealStatus: deal.status,
          dispatchDate: dispatchDate,
          loadingWeight: loadingWeight,
          truckPlate: truckPlate,
          driverName: driver?.name,
          driverPhone: driver?.phone,
          originLocation: purchase.mineName,
          supplierName: supplierName,
          hasWeighment: hasWeighment,
          weighmentDate: weighmentDate,
          scaleName: weighment?.scaleName,
          slipNumber: weighment?.slipNumber,
          grossWeight: grossWeight,
          tareWeight: tareWeight,
          netWeight: netWeight,
          weighmentShortage: weighmentShortage,
          hasDelivery: hasDelivery,
          deliveryDate: deliveryDate,
          destinationLocation: delivery?.destinationLocation,
          receiverName: delivery?.receiverName,
          receivingSlipNumber: delivery?.receivingSlipNumber,
          deliveredWeight: deliveredWeight,
          deliveryStatus: deliveryStatus,
          transitShortage: transitShortage,
          customerName: customerName,
          finalizedSoldWeight: finalizedSoldWeight,
          totalFreightPaid: PkrAmount.fromPaisa(freightPaisa),
          freightVoucherCount: freightCount,
          biltyNumbers: bilties,
        ),
      );
    }

    // 9. Apply filters
    final filtered = rawItems.where((item) {
      // Deal number query
      if (filter.dealNumberQuery != null &&
          filter.dealNumberQuery!.trim().isNotEmpty) {
        final query = filter.dealNumberQuery!.trim().toLowerCase();
        if (!item.dealNumber.toLowerCase().contains(query)) {
          return false;
        }
      }

      // Truck or driver query
      if (filter.truckOrDriverQuery != null &&
          filter.truckOrDriverQuery!.trim().isNotEmpty) {
        final query = filter.truckOrDriverQuery!.trim().toLowerCase();
        final plateMatch =
            item.truckPlate?.toLowerCase().contains(query) ?? false;
        final driverMatch =
            item.driverName?.toLowerCase().contains(query) ?? false;
        final phoneMatch =
            item.driverPhone?.toLowerCase().contains(query) ?? false;
        final slipMatch =
            item.slipNumber?.toLowerCase().contains(query) ?? false;
        final grnMatch =
            item.receivingSlipNumber?.toLowerCase().contains(query) ?? false;
        if (!plateMatch &&
            !driverMatch &&
            !phoneMatch &&
            !slipMatch &&
            !grnMatch) {
          return false;
        }
      }

      // Shortage only filter
      if (filter.shortageOnly && !item.hasTransitShortage) {
        return false;
      }

      // Delivery status filter
      if (filter.deliveryStatus != null &&
          item.deliveryStatus != filter.deliveryStatus) {
        return false;
      }

      // Date range filter using selected date field (CT-066 invariant: actual event timestamp)
      BusinessDate? targetDate;
      switch (filter.dateField) {
        case DispatchReportDateField.effectiveEventDate:
          targetDate = item.effectiveEventDate;
          break;
        case DispatchReportDateField.deliveryDate:
          targetDate = item.deliveryDate;
          if (targetDate == null) return false;
          break;
        case DispatchReportDateField.weighmentDate:
          targetDate = item.weighmentDate;
          if (targetDate == null) return false;
          break;
        case DispatchReportDateField.dispatchDate:
          targetDate = item.dispatchDate;
          break;
      }

      if (filter.fromDate != null && targetDate.isBefore(filter.fromDate!)) {
        return false;
      }
      if (filter.toDate != null && targetDate.isAfter(filter.toDate!)) {
        return false;
      }

      return true;
    }).toList();

    // 10. Order by effective event date descending
    filtered.sort(
      (a, b) => b.effectiveEventDate.compareTo(a.effectiveEventDate),
    );

    final summary = DispatchWeighmentReportSummary.fromItems(filtered);

    return (items: filtered, summary: summary);
  }

  /// Streams reactive updates to the dispatch report as database changes occur.
  Stream<
    ({
      List<DispatchWeighmentReportItem> items,
      DispatchWeighmentReportSummary summary,
    })
  >
  watchDispatchReport(DispatchReportFilter filter) {
    // Watch relevant tables simultaneously
    return db
        .select(db.deals)
        .watch()
        .asyncMap((_) => getDispatchReport(filter));
  }

  /// Generates clean CSV data from the report items (pure read with zero side effects).
  String generateCsvReport({
    required List<DispatchWeighmentReportItem> items,
    required DispatchWeighmentReportSummary summary,
  }) {
    final buffer = StringBuffer();

    // CSV Header row
    buffer.writeln(
      'Deal Number,Operational Event Date,Dispatch Date,Origin Mine,Supplier,'
      'Truck Plate,Driver,Driver Phone,Loading Weight (MT),'
      'Weighbridge Scale,Weighbridge Slip #,Weighment Date,Net Weight (MT),Weighbridge Shortage (MT),'
      'Delivery Date,Destination,Receiver,GRN #,Delivered Weight (MT),Delivery Status,Transit Shortage (MT),Shortage (%),'
      'Transport Freight (PKR),Bilty Numbers',
    );

    // Item rows
    for (final item in items) {
      final row = [
        _escapeCsv(item.dealNumber),
        item.effectiveEventDate.formatIso(),
        item.dispatchDate.formatIso(),
        _escapeCsv(item.originLocation ?? ''),
        _escapeCsv(item.supplierName ?? ''),
        _escapeCsv(item.truckPlate ?? ''),
        _escapeCsv(item.driverName ?? ''),
        _escapeCsv(item.driverPhone ?? ''),
        item.loadingWeight.inMt.toStringAsFixed(3),
        _escapeCsv(item.scaleName ?? 'Unrecorded'),
        _escapeCsv(item.slipNumber ?? ''),
        item.weighmentDate?.formatIso() ?? '',
        item.netWeight != null ? item.netWeight!.inMt.toStringAsFixed(3) : '',
        item.weighmentShortage != null
            ? item.weighmentShortage!.inMt.toStringAsFixed(3)
            : '0.000',
        item.deliveryDate?.formatIso() ?? '',
        _escapeCsv(item.destinationLocation ?? ''),
        _escapeCsv(item.receiverName ?? ''),
        _escapeCsv(item.receivingSlipNumber ?? ''),
        item.deliveredWeight != null
            ? item.deliveredWeight!.inMt.toStringAsFixed(3)
            : '',
        _escapeCsv(item.deliveryStatus?.displayName ?? 'In Transit'),
        item.transitShortage != null
            ? item.transitShortage!.inMt.toStringAsFixed(3)
            : '0.000',
        item.shortagePercentage.toStringAsFixed(2),
        item.totalFreightPaid.paisa ~/ 100,
        _escapeCsv(item.biltyNumbers.join('; ')),
      ];
      buffer.writeln(row.join(','));
    }

    // Summary line
    buffer.writeln();
    buffer.writeln(
      'TOTALS (${summary.totalDispatches} Dispatches - ${summary.deliveredCount} Delivered - ${summary.inTransitCount} In Transit),,,,,,,,'
      '${summary.totalLoadingWeight.inMt.toStringAsFixed(3)},,,,'
      ',,,,,,${summary.totalDeliveredWeight.inMt.toStringAsFixed(3)},,'
      '${summary.totalTransitShortage.inMt.toStringAsFixed(3)},${summary.averageShortagePercentage.toStringAsFixed(2)}%,'
      '${summary.totalFreightPaid.paisa ~/ 100},',
    );

    return buffer.toString();
  }

  /// Generates high-fidelity PDF bytes for the Dispatch and Delivery Report (CT-066 / CT-075).
  Future<Uint8List> generatePdfReport({
    required List<DispatchWeighmentReportItem> items,
    required DispatchWeighmentReportSummary summary,
    required DealerProfile profile,
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) async {
    final pdf = pw.Document(
      theme: await loadErpPdfTheme(),
      title: 'Dispatch & Delivery Report - ${profile.businessName}',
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

    String scopeText = 'All-Time Logistics Events';
    if (fromDate != null && toDate != null) {
      scopeText = 'Scope: ${fromDate.formatIso()} to ${toDate.formatIso()}';
    } else if (fromDate != null) {
      scopeText = 'Scope: From ${fromDate.formatIso()}';
    } else if (toDate != null) {
      scopeText = 'Scope: Up to ${toDate.formatIso()}';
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
                      'DISPATCH & DELIVERY REPORT (CT-075)',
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
            pw.SizedBox(height: 8),
            pw.Divider(thickness: 0.5, color: PdfColors.grey400),
            pw.SizedBox(height: 4),
          ],
        ),
        build: (context) => [
          // KPI Summary Box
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
                      'DISPATCHES / DELIVERED',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      '${summary.totalDispatches} total / ${summary.deliveredCount} delivered',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey900,
                      ),
                    ),
                    pw.Text(
                      '${summary.inTransitCount} currently in transit',
                      style: const pw.TextStyle(
                        fontSize: 7,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text(
                      'PITHEAD LOADING WEIGHT',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      '${summary.totalLoadingWeight.inMt.toStringAsFixed(3)} MT',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                    pw.Text(
                      'Origin Pithead Weight',
                      style: const pw.TextStyle(
                        fontSize: 7,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text(
                      'DESTINATION DELIVERED WEIGHT',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      '${summary.totalDeliveredWeight.inMt.toStringAsFixed(3)} MT',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                    pw.Text(
                      'Confirmed receiving scale weight',
                      style: const pw.TextStyle(
                        fontSize: 7,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text(
                      'TRANSIT SHORTAGE',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      '${summary.totalTransitShortage.inMt.toStringAsFixed(3)} MT (${summary.averageShortagePercentage.toStringAsFixed(2)}%)',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.orange800,
                      ),
                    ),
                    pw.Text(
                      'Weighbridge variance loss',
                      style: const pw.TextStyle(
                        fontSize: 7,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text(
                      'TOTAL FREIGHT PAID',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      summary.totalFreightPaid.format(),
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey900,
                      ),
                    ),
                    pw.Text(
                      'Direct transport landed cost',
                      style: const pw.TextStyle(
                        fontSize: 7,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Distinct Weights Logistics Table
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blueGrey800,
            ),
            cellStyle: const pw.TextStyle(fontSize: 7.5),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 3,
              vertical: 2.5,
            ),
            headers: [
              'Deal #',
              'Event Date',
              'Truck / Driver',
              'Supplier / Origin',
              'Pithead Loading (MT)',
              'Weighbridge (Scale/Net)',
              'Destination Receiver',
              'Delivered (MT)',
              'Status',
              'Shortage (MT / %)',
              'Freight (PKR)',
            ],
            data: items.map((item) {
              final truckDriver = [
                item.truckPlate,
                item.driverName,
              ].where((s) => s != null && s.isNotEmpty).join(' / ');

              final origin = [
                item.originLocation,
                item.supplierName,
              ].where((s) => s != null && s.isNotEmpty).join(' / ');

              final scaleNet = item.netWeight != null
                  ? '${item.scaleName ?? "Scale"}: ${item.netWeight!.inMt.toStringAsFixed(3)} MT'
                  : 'Unweighed';

              final dest = [
                item.destinationLocation,
                item.receiverName,
              ].where((s) => s != null && s.isNotEmpty).join(' / ');

              final shortageText = item.transitShortage != null
                  ? '${item.transitShortage!.inMt.toStringAsFixed(3)} MT (${item.shortagePercentage.toStringAsFixed(1)}%)'
                  : '0.000 MT';

              return [
                item.dealNumber,
                item.effectiveEventDate.formatIso(),
                truckDriver.isNotEmpty ? truckDriver : '-',
                origin.isNotEmpty ? origin : '-',
                item.loadingWeight.inMt.toStringAsFixed(3),
                scaleNet,
                dest.isNotEmpty ? dest : '-',
                item.deliveredWeight != null
                    ? item.deliveredWeight!.inMt.toStringAsFixed(3)
                    : '-',
                item.deliveryStatus?.displayName ?? 'In Transit',
                shortageText,
                (item.totalFreightPaid.paisa ~/ 100).toString(),
              ];
            }).toList(),
          ),
        ],
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'CT-075 Dispatch Delivery Report - Pure Read - Event timestamps & distinct weights',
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

  String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
