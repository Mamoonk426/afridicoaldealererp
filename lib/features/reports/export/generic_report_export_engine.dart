import 'package:excel_plus/excel_plus.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../app/theme/app_theme.dart';
import '../../../core/pdf/pdf_theme.dart';
import 'report_export_models.dart';

/// Generic PDF, XLSX, and CSV Report Export Engine (CT-076).
///
/// Invariants (PRD-REP-01, CT-076 Acceptance, AGENTS.md):
/// - Reusable report templates with consistent dealership headers, date scopes, and totals.
/// - PDF and XLSX totals strictly match filter and on-screen query.
/// - Generated-at audit timestamps and filter metadata explicitly stamped.
/// - PURE READ-ONLY ENGINE: Never posts a financial transaction, never touches ledgers.
class GenericReportExportEngine {
  const GenericReportExportEngine();

  /// Generates high-fidelity PDF bytes for the given [ReportExportDocument].
  Future<Uint8List> generatePdf(ReportExportDocument doc) async {
    pw.MemoryImage? logoImage;
    try {
      final logoData = await rootBundle.load(ErpAssets.companyLogo);
      logoImage = pw.MemoryImage(logoData.buffer.asUint8List());
    } catch (_) {
      logoImage = null;
    }

    final pdf = pw.Document(
      theme: await loadErpPdfTheme(),
      title: '${doc.metadata.title} - ${doc.metadata.profile.businessName}',
      author: doc.metadata.profile.businessName.isNotEmpty
          ? doc.metadata.profile.businessName
          : 'Afridi Coal Traders',
    );

    final businessName = doc.metadata.profile.businessName.trim().isNotEmpty
        ? doc.metadata.profile.businessName
        : 'Afridi Coal Traders';
    final address = (doc.metadata.profile.address ?? '').trim();
    final phone = (doc.metadata.profile.contactPhone ?? '').trim().isNotEmpty
        ? 'Phone: ${doc.metadata.profile.contactPhone}'
        : '';

    final pageFormat = doc.isLandscape
        ? PdfPageFormat.a4.landscape
        : PdfPageFormat.a4;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (logoImage != null) ...[
                      pw.Container(
                        width: 34,
                        height: 34,
                        margin: const pw.EdgeInsets.only(right: 8),
                        child: pw.ClipRRect(
                          horizontalRadius: 6,
                          verticalRadius: 6,
                          child: pw.Image(logoImage, fit: pw.BoxFit.cover),
                        ),
                      ),
                    ],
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
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      '${doc.metadata.title.toUpperCase()} (${doc.metadata.ticketCode})',
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                    pw.Text(
                      doc.metadata.dateScopeLabel,
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.Text(
                      'Generated: ${_formatTimestamp(doc.metadata.generatedAt)}',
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
        build: (context) {
          final widgets = <pw.Widget>[];

          // 1. KPI Summary Cards Banner if provided
          if (doc.metadata.kpis.isNotEmpty) {
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: pw.BoxDecoration(
                  border: pw.TableBorder.all(
                    color: PdfColors.grey300,
                    width: 0.5,
                  ),
                  borderRadius: pw.BorderRadius.circular(4),
                  color: PdfColors.grey50,
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                  children: doc.metadata.kpis.map((kpi) {
                    return pw.Column(
                      children: [
                        pw.Text(
                          kpi.label.toUpperCase(),
                          style: const pw.TextStyle(
                            fontSize: 7.5,
                            color: PdfColors.grey600,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          kpi.value,
                          style: pw.TextStyle(
                            fontSize: 10.5,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.blueGrey900,
                          ),
                        ),
                        if (kpi.subtitle != null &&
                            kpi.subtitle!.isNotEmpty) ...[
                          pw.SizedBox(height: 1),
                          pw.Text(
                            kpi.subtitle!,
                            style: const pw.TextStyle(
                              fontSize: 7,
                              color: PdfColors.grey600,
                            ),
                          ),
                        ],
                      ],
                    );
                  }).toList(),
                ),
              ),
            );
            widgets.add(pw.SizedBox(height: 12));
          }

          // 2. Data Table with Column Alignments
          final headers = doc.columns.map((c) => c.header).toList();

          final tableData = <List<String>>[];
          for (final row in doc.rows) {
            tableData.add(row.cells.map((c) => c.displayText).toList());
          }

          if (doc.totalsRow != null) {
            tableData.add(
              doc.totalsRow!.cells.map((c) => c.displayText).toList(),
            );
          }

          final columnAlignments = <int, pw.Alignment>{};
          for (var i = 0; i < doc.columns.length; i++) {
            switch (doc.columns[i].alignment) {
              case ReportColumnAlignment.left:
                columnAlignments[i] = pw.Alignment.centerLeft;
                break;
              case ReportColumnAlignment.center:
                columnAlignments[i] = pw.Alignment.center;
                break;
              case ReportColumnAlignment.right:
                columnAlignments[i] = pw.Alignment.centerRight;
                break;
            }
          }

          widgets.add(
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
              headerAlignment: pw.Alignment.centerLeft,
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              cellAlignment: pw.Alignment.centerLeft,
              cellAlignments: columnAlignments,
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 3,
              ),
              headers: headers,
              data: tableData,
              rowDecoration: const pw.BoxDecoration(),
            ),
          );

          return widgets;
        },
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              doc.metadata.legalDisclaimer,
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

  /// Generates genuine Microsoft Excel (.xlsx) binary bytes for the given [ReportExportDocument].
  Future<Uint8List> generateXlsx(ReportExportDocument doc) async {
    final excel = Excel.createExcel();
    final sheetName = _sanitizeSheetName(doc.metadata.title);
    final defaultSheet = excel.getDefaultSheet();

    final sheet = excel[sheetName];
    excel.setDefaultSheet(sheetName);

    if (defaultSheet != null &&
        defaultSheet != sheetName &&
        excel.sheets.containsKey(defaultSheet)) {
      excel.delete(defaultSheet);
    }
    if (excel.sheets.containsKey('Sheet1') && sheetName != 'Sheet1') {
      excel.delete('Sheet1');
    }

    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      backgroundColorHex: ExcelColor.fromHexString('#1E293B'),
      horizontalAlign: HorizontalAlign.Center,
    );

    final titleStyle = CellStyle(
      bold: true,
      fontSize: 14,
      fontColorHex: ExcelColor.fromHexString('#0F172A'),
    );

    final subTitleStyle = CellStyle(
      fontColorHex: ExcelColor.fromHexString('#475569'),
    );

    final totalsStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#F1F5F9'),
      fontColorHex: ExcelColor.fromHexString('#0F172A'),
    );

    // Row 0: Business Name
    sheet.appendRow([TextCellValue(doc.metadata.profile.businessName)]);
    sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
            .cellStyle =
        titleStyle;

    // Row 1: Contact & Address
    final contactInfo = [
      doc.metadata.profile.address,
      doc.metadata.profile.contactPhone,
    ].where((s) => s != null && s.trim().isNotEmpty).join(' | ');
    sheet.appendRow([
      TextCellValue(
        contactInfo.isNotEmpty ? contactInfo : 'Afridi Coal Dealership',
      ),
    ]);
    sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1))
            .cellStyle =
        subTitleStyle;

    // Row 2: Report Title and Ticket
    sheet.appendRow([
      TextCellValue('${doc.metadata.title} (${doc.metadata.ticketCode})'),
    ]);
    sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2))
            .cellStyle =
        titleStyle;

    // Row 3: Scope and Timestamp
    sheet.appendRow([
      TextCellValue(
        '${doc.metadata.dateScopeLabel} | Generated: ${_formatTimestamp(doc.metadata.generatedAt)}',
      ),
    ]);
    sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3))
            .cellStyle =
        subTitleStyle;

    // Row 4: Filters if present
    if (doc.metadata.filterParameters.isNotEmpty) {
      final filtersText = doc.metadata.filterParameters.entries
          .map((e) => '${e.key}: ${e.value}')
          .join(' | ');
      sheet.appendRow([TextCellValue('Filters: $filtersText')]);
    } else {
      sheet.appendRow([TextCellValue('')]);
    }

    // Row 5: Blank separator
    sheet.appendRow([TextCellValue('')]);

    // KPI Summary Block if present
    if (doc.metadata.kpis.isNotEmpty) {
      final kpiLabels = <CellValue>[];
      final kpiValues = <CellValue>[];
      for (final kpi in doc.metadata.kpis) {
        kpiLabels.add(TextCellValue(kpi.label.toUpperCase()));
        kpiValues.add(TextCellValue(kpi.value));
      }
      sheet.appendRow(kpiLabels);
      sheet.appendRow(kpiValues);
      sheet.appendRow([TextCellValue('')]); // Blank
    }

    // Table Column Headers
    final headerRowIndex = sheet.maxRows;
    final headerCells = doc.columns
        .map((col) => TextCellValue(col.header))
        .toList();
    sheet.appendRow(headerCells);

    for (var col = 0; col < doc.columns.length; col++) {
      sheet
              .cell(
                CellIndex.indexByColumnRow(
                  columnIndex: col,
                  rowIndex: headerRowIndex,
                ),
              )
              .cellStyle =
          headerStyle;
    }

    // Table Data Rows
    for (final row in doc.rows) {
      final cells = <CellValue>[];
      for (var col = 0; col < doc.columns.length; col++) {
        final cell = col < row.cells.length ? row.cells[col] : null;
        if (cell == null) {
          cells.add(TextCellValue('-'));
        } else if (cell.rawValue is num) {
          cells.add(DoubleCellValue((cell.rawValue as num).toDouble()));
        } else {
          cells.add(TextCellValue(cell.displayText));
        }
      }
      sheet.appendRow(cells);
    }

    // Totals Row if present
    if (doc.totalsRow != null) {
      final totalsRowIndex = sheet.maxRows;
      final cells = <CellValue>[];
      for (var col = 0; col < doc.columns.length; col++) {
        final cell = col < doc.totalsRow!.cells.length
            ? doc.totalsRow!.cells[col]
            : null;
        if (cell == null) {
          cells.add(TextCellValue(''));
        } else if (cell.rawValue is num) {
          cells.add(DoubleCellValue((cell.rawValue as num).toDouble()));
        } else {
          cells.add(TextCellValue(cell.displayText));
        }
      }
      sheet.appendRow(cells);

      for (var col = 0; col < doc.columns.length; col++) {
        sheet
                .cell(
                  CellIndex.indexByColumnRow(
                    columnIndex: col,
                    rowIndex: totalsRowIndex,
                  ),
                )
                .cellStyle =
            totalsStyle;
      }
    }

    // Footer Disclaimer Row
    sheet.appendRow([TextCellValue('')]);
    sheet.appendRow([TextCellValue(doc.metadata.legalDisclaimer)]);

    final bytes = excel.save();
    if (bytes == null) {
      throw StateError('Failed to generate Excel (.xlsx) spreadsheet bytes.');
    }

    return Uint8List.fromList(bytes);
  }

  /// Generates standardized RFC-4180 CSV text for the given [ReportExportDocument].
  String generateCsv(ReportExportDocument doc) {
    final buffer = StringBuffer();

    // Dealership & Report Header
    buffer.writeln(
      '# Dealership: ${_escapeCsv(doc.metadata.profile.businessName)}',
    );
    buffer.writeln(
      '# Report: ${_escapeCsv(doc.metadata.title)} (${doc.metadata.ticketCode})',
    );
    buffer.writeln('# Scope: ${_escapeCsv(doc.metadata.dateScopeLabel)}');
    buffer.writeln(
      '# Generated At: ${_formatTimestamp(doc.metadata.generatedAt)}',
    );

    if (doc.metadata.filterParameters.isNotEmpty) {
      final filtersText = doc.metadata.filterParameters.entries
          .map((e) => '${e.key}=${e.value}')
          .join('; ');
      buffer.writeln('# Filters: ${_escapeCsv(filtersText)}');
    }

    if (doc.metadata.kpis.isNotEmpty) {
      final kpiText = doc.metadata.kpis
          .map((k) => '${k.label}: ${k.value}')
          .join(' | ');
      buffer.writeln('# KPI Summary: ${_escapeCsv(kpiText)}');
    }

    // Column Headers
    buffer.writeln(doc.columns.map((c) => _escapeCsv(c.header)).join(','));

    // Data Rows
    for (final row in doc.rows) {
      buffer.writeln(row.cells.map((c) => _escapeCsv(c.displayText)).join(','));
    }

    // Totals Row
    if (doc.totalsRow != null) {
      buffer.writeln(
        doc.totalsRow!.cells.map((c) => _escapeCsv(c.displayText)).join(','),
      );
    }

    buffer.writeln('# Disclaimer: ${_escapeCsv(doc.metadata.legalDisclaimer)}');

    return buffer.toString();
  }

  String _sanitizeSheetName(String title) {
    final clean = title.replaceAll(RegExp(r'[:\\/?*\[\]]'), '').trim();
    if (clean.length > 31) {
      return clean.substring(0, 31).trim();
    }
    return clean.isNotEmpty ? clean : 'Report';
  }

  String _escapeCsv(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  String _formatTimestamp(DateTime dt) {
    final year = dt.year.toString().padLeft(4, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final day = dt.day.toString().padLeft(2, '0');
    final hour = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final sec = dt.second.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$min:$sec';
  }
}
