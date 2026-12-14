import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/database/app_database.dart' hide DealerProfile;
import '../../../core/identity/identifiers.dart';
import '../../../core/pdf/pdf_theme.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../settings/models/dealer_profile.dart';
import '../models/expense_report_models.dart';

/// Pure read-only service for generating Expense reports and exports (CT-074).
///
/// Invariants (CT-051 / CT-052 / CT-074 Acceptance, AGENTS.md):
/// - Direct itemized landed costs vs general operating overheads are strictly categorized.
/// - Itemized expense lines and derived voucher aggregates are never double counted.
/// - Recognition date (`expenseDate`) filtering is strictly respected.
/// - Owner drawings are tracked for audit verification and strictly excluded from operating expenses.
/// - Pure read-only reporting with zero financial mutations or side effects.
class ExpenseReportService {
  ExpenseReportService({required this.db});

  final AppDatabase db;

  /// Fetches itemized expense items and summary aggregates matching [filter].
  Future<({List<ExpenseReportItem> items, ExpenseReportSummary summary})>
  getExpenseReport([
    ExpenseReportFilter filter = const ExpenseReportFilter(),
  ]) async {
    // 1. Query expense lines joined with active non-reversed vouchers
    final query =
        (db.select(db.expenseLines).join([
            innerJoin(
              db.expenseVouchers,
              db.expenseVouchers.id.equalsExp(db.expenseLines.expenseVoucherId),
            ),
          ])
          ..where(db.expenseVouchers.isReversed.equals(false))
          ..orderBy([
            OrderingTerm.desc(db.expenseVouchers.expenseDate),
            OrderingTerm.desc(db.expenseVouchers.createdAt),
            OrderingTerm.asc(db.expenseLines.id),
          ]));

    final rows = await query.get();

    // 2. Preload bank accounts and parties for paying account / on-account payee labels
    final accounts = await (db.select(db.bankAccounts)).get();
    final accountMap = {for (final a in accounts) a.id: a.accountLabel};
    final parties = await (db.select(db.parties)).get();
    final partyMap = {for (final p in parties) p.id: p.name};

    // 3. Preload deals for deal numbers and statuses
    final deals = await (db.select(db.deals)).get();
    final dealNumberMap = {for (final d in deals) d.id: d.dealNumber};
    final dealStatusMap = {for (final d in deals) d.id: d.status};

    // 4. Preload owner drawings in the date range to quantify the excluded audit amount
    final drawingsQuery = db.select(db.ownerDrawings)
      ..where((tbl) => tbl.isReversed.equals(false));
    final drawings = await drawingsQuery.get();

    final fromDateStr = filter.fromDate?.formatIso();
    final toDateStr = filter.toDate?.formatIso();

    var ownerDrawingsExcludedPaisa = 0;
    for (final d in drawings) {
      if (fromDateStr != null && d.drawingDate.compareTo(fromDateStr) < 0) {
        continue;
      }
      if (toDateStr != null && d.drawingDate.compareTo(toDateStr) > 0) continue;
      ownerDrawingsExcludedPaisa += d.amountPaisa;
    }

    // 5. Filter and project itemized lines
    final items = <ExpenseReportItem>[];
    final voucherIds = <String>{};

    var totalDirectPaisa = 0;
    var totalGeneralPaisa = 0;
    var capitalizedInventoryDirectPaisa = 0;
    var recognizedCogsDirectPaisa = 0;

    final categoryTotalsPaisa = <ExpenseCategory, int>{};
    final categoryCounts = <ExpenseCategory, int>{};

    for (final row in rows) {
      final line = row.readTable(db.expenseLines);
      final voucher = row.readTable(db.expenseVouchers);
      final expenseDateStr = voucher.expenseDate;

      // Date filtering on recognition date
      if (fromDateStr != null && expenseDateStr.compareTo(fromDateStr) < 0) {
        continue;
      }
      if (toDateStr != null && expenseDateStr.compareTo(toDateStr) > 0) {
        continue;
      }

      final isDirect = line.dealId != null && line.dealId!.isNotEmpty;

      // Type filter check
      if (filter.typeFilter == 'direct' && !isDirect) continue;
      if (filter.typeFilter == 'general' && isDirect) continue;

      // Category filter check
      final category = ExpenseCategory.parse(line.category);
      if (filter.category != null && category != filter.category) continue;

      // Deal filter check
      if (filter.dealId != null && line.dealId != filter.dealId!.value) {
        continue;
      }

      // Account filter check
      if (filter.accountId != null &&
          voucher.accountId != filter.accountId!.value) {
        continue;
      }

      final dealNum = line.dealId != null ? dealNumberMap[line.dealId!] : null;
      final dealStatus = line.dealId != null
          ? dealStatusMap[line.dealId!]
          : null;
      final isFinalizedDeal = dealStatus == 'completed';

      final isOnAccount = voucher.settlementMode == 'on_account';
      final payingAccountLabel = isOnAccount
          ? (partyMap[voucher.payeePartyId] != null
                ? 'On Account: ${partyMap[voucher.payeePartyId]}'
                : 'On Account')
          : (voucher.accountId != null
                ? (accountMap[voucher.accountId!] ?? 'Bank/Cash')
                : 'Bank/Cash');
      final desc = voucher.description ?? '';
      final notes = line.notes ?? '';

      // Search query check
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        final matchesDesc = desc.toLowerCase().contains(q);
        final matchesNotes = notes.toLowerCase().contains(q);
        final matchesDeal = dealNum?.toLowerCase().contains(q) ?? false;
        final matchesCategory = category.displayName.toLowerCase().contains(q);
        final matchesAccount = payingAccountLabel.toLowerCase().contains(q);
        if (!matchesDesc &&
            !matchesNotes &&
            !matchesDeal &&
            !matchesCategory &&
            !matchesAccount) {
          continue;
        }
      }

      final amountPaisa = line.amountPaisa;
      final isCapitalized = isDirect && !isFinalizedDeal;
      final isRecognizedCogs = isDirect && isFinalizedDeal;
      final isOverhead = !isDirect;

      if (isDirect) {
        totalDirectPaisa += amountPaisa;
        if (isCapitalized) {
          capitalizedInventoryDirectPaisa += amountPaisa;
        } else {
          recognizedCogsDirectPaisa += amountPaisa;
        }
      } else {
        totalGeneralPaisa += amountPaisa;
      }

      categoryTotalsPaisa[category] =
          (categoryTotalsPaisa[category] ?? 0) + amountPaisa;
      categoryCounts[category] = (categoryCounts[category] ?? 0) + 1;

      voucherIds.add(voucher.id);

      items.add(
        ExpenseReportItem(
          lineId: line.id,
          voucherId: voucher.id,
          operationId: voucher.operationId,
          expenseDate: BusinessDate.parse(voucher.expenseDate),
          isDirect: isDirect,
          dealId: line.dealId != null ? DealId(line.dealId!) : null,
          dealNumber: dealNum,
          category: category,
          categoryDisplayName: category.displayName,
          amount: PkrAmount.fromPaisa(amountPaisa),
          payingAccountId: voucher.accountId != null
              ? AccountId(voucher.accountId!)
              : null,
          payingAccountLabel: payingAccountLabel,
          payeeId: voucher.payeePartyId != null
              ? PartyId(voucher.payeePartyId!)
              : null,
          notes: notes.isNotEmpty ? notes : null,
          voucherDescription: desc.isNotEmpty ? desc : null,
          isCapitalizedInventory: isCapitalized,
          isRecognizedCogs: isRecognizedCogs,
          isOperatingOverhead: isOverhead,
          createdAt: voucher.createdAt,
        ),
      );
    }

    final grandTotalExpensesPaisa = totalDirectPaisa + totalGeneralPaisa;
    final directRatio = grandTotalExpensesPaisa > 0
        ? (totalDirectPaisa / grandTotalExpensesPaisa) * 100.0
        : 0.0;
    final generalRatio = grandTotalExpensesPaisa > 0
        ? (totalGeneralPaisa / grandTotalExpensesPaisa) * 100.0
        : 0.0;

    // Build category breakdown sorted by amount descending
    final breakdowns = categoryTotalsPaisa.entries.map((entry) {
      final cat = entry.key;
      final totalPaisa = entry.value;
      final percentage = grandTotalExpensesPaisa > 0
          ? (totalPaisa / grandTotalExpensesPaisa) * 100.0
          : 0.0;

      return ExpenseCategoryBreakdown(
        category: cat,
        categoryDisplayName: cat.displayName,
        isDirect: cat.isDirectLandedCost,
        totalAmount: PkrAmount.fromPaisa(totalPaisa),
        itemCount: categoryCounts[cat] ?? 0,
        percentageOfTotal: percentage,
      );
    }).toList()..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

    final summary = ExpenseReportSummary(
      totalExpenses: PkrAmount.fromPaisa(grandTotalExpensesPaisa),
      totalDirectExpenses: PkrAmount.fromPaisa(totalDirectPaisa),
      totalGeneralExpenses: PkrAmount.fromPaisa(totalGeneralPaisa),
      directExpensesRatio: directRatio,
      generalExpensesRatio: generalRatio,
      capitalizedInventoryDirectTotal: PkrAmount.fromPaisa(
        capitalizedInventoryDirectPaisa,
      ),
      recognizedCogsDirectTotal: PkrAmount.fromPaisa(recognizedCogsDirectPaisa),
      ownerDrawingsExcludedTotal: PkrAmount.fromPaisa(
        ownerDrawingsExcludedPaisa,
      ),
      totalLineCount: items.length,
      totalVouchersCount: voucherIds.length,
      categoryBreakdowns: breakdowns,
    );

    return (items: items, summary: summary);
  }

  /// Streams reactive updates to the Expense Report.
  Stream<({List<ExpenseReportItem> items, ExpenseReportSummary summary})>
  watchExpenseReport([
    ExpenseReportFilter filter = const ExpenseReportFilter(),
  ]) {
    return db
        .select(db.expenseLines)
        .watch()
        .asyncMap((_) => getExpenseReport(filter));
  }

  /// Generates pure-read CSV output for the Expense Report (CT-074).
  String generateCsvReport({
    required List<ExpenseReportItem> items,
    required ExpenseReportSummary summary,
    String? dealerName,
  }) {
    final buffer = StringBuffer();

    buffer.writeln('=== AUTHORITATIVE EXPENSE REPORT (CT-074) ===');
    if (dealerName != null && dealerName.trim().isNotEmpty) {
      buffer.writeln('Dealership,"$dealerName"');
    }
    buffer.writeln(
      'Total Operational Expenses,${summary.totalExpenses.paisa ~/ 100}',
    );
    buffer.writeln(
      'Total Direct Landed Costs,${summary.totalDirectExpenses.paisa ~/ 100}',
    );
    buffer.writeln(
      'Total General Operating Overhead,${summary.totalGeneralExpenses.paisa ~/ 100}',
    );
    buffer.writeln(
      'Capitalized Inventory Direct Costs,${summary.capitalizedInventoryDirectTotal.paisa ~/ 100}',
    );
    buffer.writeln(
      'Recognized COGS Direct Costs,${summary.recognizedCogsDirectTotal.paisa ~/ 100}',
    );
    buffer.writeln(
      'Owner Drawings Excluded (Equity Draw),${summary.ownerDrawingsExcludedTotal.paisa ~/ 100}',
    );
    buffer.writeln('Itemized Line Count,${summary.totalLineCount}');
    buffer.writeln('Paid Voucher Count,${summary.totalVouchersCount}');
    buffer.writeln();

    // Category Breakdown Section
    buffer.writeln('--- CATEGORY BREAKDOWN ---');
    buffer.writeln(
      'Category,Classification,Item Count,Total Amount (PKR),Percentage',
    );
    for (final b in summary.categoryBreakdowns) {
      final classification = b.isDirect
          ? 'Direct Landed Cost'
          : 'General Overhead';
      buffer.writeln(
        '${_escapeCsv(b.categoryDisplayName)},$classification,${b.itemCount},'
        '${b.totalAmount.paisa ~/ 100},${b.percentageOfTotal.toStringAsFixed(1)}%',
      );
    }
    buffer.writeln();

    // Itemized Details Table
    buffer.writeln('--- ITEMIZED EXPENSES ---');
    buffer.writeln(
      'Date,Classification,Category,Deal #,Description / Notes,Paying Account,Amount (PKR)',
    );

    for (final item in items) {
      final descNotes = [
        item.voucherDescription,
        item.notes,
      ].where((s) => s != null && s.isNotEmpty).join(' - ');

      final row = [
        item.expenseDate.formatIso(),
        _escapeCsv(item.accountingClassification),
        _escapeCsv(item.categoryDisplayName),
        _escapeCsv(item.dealNumber ?? ''),
        _escapeCsv(descNotes),
        _escapeCsv(item.payingAccountLabel),
        (item.amount.paisa ~/ 100).toString(),
      ];
      buffer.writeln(row.join(','));
    }

    return buffer.toString();
  }

  /// Generates high-fidelity PDF bytes for the Expense Report (pure read with zero side effects).
  Future<Uint8List> generatePdfReport({
    required List<ExpenseReportItem> items,
    required ExpenseReportSummary summary,
    required DealerProfile profile,
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) async {
    final pdf = pw.Document(
      theme: await loadErpPdfTheme(),
      title: 'Expense Report - ${profile.businessName}',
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

    String scopeText = 'All-Time Operational Expenses';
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
                      'OPERATIONAL EXPENSE REPORT',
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
          // KPI Summary Cards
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
                      'TOTAL EXPENSES',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      summary.totalExpenses.format(),
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey900,
                      ),
                    ),
                    pw.Text(
                      '${summary.totalLineCount} items across ${summary.totalVouchersCount} vouchers',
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
                      'DIRECT LANDED COSTS',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      summary.totalDirectExpenses.format(),
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                    pw.Text(
                      '${summary.directExpensesRatio.toStringAsFixed(1)}% of total expenses',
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
                      'GENERAL OVERHEAD',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      summary.totalGeneralExpenses.format(),
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                    pw.Text(
                      '${summary.generalExpensesRatio.toStringAsFixed(1)}% of total expenses',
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
                      'EXCLUDED OWNER DRAWINGS',
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      summary.ownerDrawingsExcludedTotal.format(),
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.orange800,
                      ),
                    ),
                    pw.Text(
                      'Audit: Excluded from operating costs',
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

          // Itemized Table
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
              'Classification',
              'Category',
              'Deal #',
              'Description / Notes',
              'Paying Account',
              'Amount (PKR)',
            ],
            data: items.map((item) {
              final descNotes = [
                item.voucherDescription,
                item.notes,
              ].where((s) => s != null && s.isNotEmpty).join(' - ');

              return [
                item.expenseDate.formatIso(),
                item.accountingClassification,
                item.categoryDisplayName,
                item.dealNumber ?? '-',
                descNotes.isNotEmpty ? descNotes : '-',
                item.payingAccountLabel,
                (item.amount.paisa ~/ 100).toString(),
              ];
            }).toList(),
          ),
        ],
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'CT-074 Expense Report - Pure Read - Itemized & derived aggregates reconciled',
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
