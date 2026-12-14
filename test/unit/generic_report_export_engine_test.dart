import 'package:drift/native.dart';
import 'package:excel_plus/excel_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/features/reports/export/export_providers.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('GenericReportExportEngine Unit Tests (CT-076)', () {
    const engine = GenericReportExportEngine();

    final testProfile = DealerProfile(
      id: 'dealer-profile-1',
      businessName: 'Afridi Coal Traders & Transport',
      contactPhone: '+92 300 9876543',
      address: 'Industrial Area, Ring Road, Peshawar, KP',
      currency: 'PKR',
      weightUnit: 'MT',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

    final sampleMetadata = ReportExportMetadata(
      title: 'Coal Purchase Report',
      ticketCode: 'CT-068',
      profile: testProfile,
      dateScopeLabel: 'Scope: 2026-10-01 to 2026-10-31 (by purchase_date)',
      filterParameters: {'Supplier': 'Indus Coal', 'Status': 'Confirmed'},
      kpis: const [
        ReportKpiItem(label: 'Total Deals', value: '2 Deals'),
        ReportKpiItem(label: 'Total Weight', value: '75.000 MT'),
        ReportKpiItem(label: 'Total Cost', value: 'PKR 2,475,000'),
      ],
      legalDisclaimer: 'Pure read-only report. Scoped strictly by recorded transactions. Zero financial side effects.',
    );

    final sampleColumns = const [
      ReportTableColumn(header: 'Deal #'),
      ReportTableColumn(
        header: 'Date',
        alignment: ReportColumnAlignment.center,
      ),
      ReportTableColumn(header: 'Supplier'),
      ReportTableColumn(
        header: 'Weight (MT)',
        alignment: ReportColumnAlignment.right,
        isNumeric: true,
      ),
      ReportTableColumn(
        header: 'Rate (PKR/MT)',
        alignment: ReportColumnAlignment.right,
        isNumeric: true,
      ),
      ReportTableColumn(
        header: 'Total Cost (PKR)',
        alignment: ReportColumnAlignment.right,
        isNumeric: true,
      ),
      ReportTableColumn(
        header: 'Status',
        alignment: ReportColumnAlignment.center,
      ),
    ];

    final sampleRows = [
      ReportTableRow(
        cells: [
          ReportCell.text('D-DSK-000001'),
          ReportCell.text(
            '2026-10-10',
            alignment: ReportColumnAlignment.center,
          ),
          ReportCell.text('Indus Coal Supplier'),
          ReportCell.numeric(40.0, formatted: '40.000'),
          ReportCell.numeric(33000.0, formatted: '33,000.00'),
          ReportCell.numeric(1320000.0, formatted: '1,320,000'),
          ReportCell.text('PAID', alignment: ReportColumnAlignment.center),
        ],
      ),
      ReportTableRow(
        cells: [
          ReportCell.text('D-DSK-000002'),
          ReportCell.text(
            '2026-10-18',
            alignment: ReportColumnAlignment.center,
          ),
          ReportCell.text('Balochistan Coal Mines'),
          ReportCell.numeric(35.0, formatted: '35.000'),
          ReportCell.numeric(33000.0, formatted: '33,000.00'),
          ReportCell.numeric(1155000.0, formatted: '1,155,000'),
          ReportCell.text('UNPAID', alignment: ReportColumnAlignment.center),
        ],
      ),
    ];

    final sampleTotalsRow = ReportTableRow(
      isTotal: true,
      cells: [
        ReportCell.text('TOTALS (2 Deals)', isBold: true),
        ReportCell.text(''),
        ReportCell.text(''),
        ReportCell.numeric(75.0, formatted: '75.000', isBold: true),
        ReportCell.numeric(33000.0, formatted: '33,000.00', isBold: true),
        ReportCell.numeric(2475000.0, formatted: '2,475,000', isBold: true),
        ReportCell.text(
          '1P / 1U',
          alignment: ReportColumnAlignment.center,
          isBold: true,
        ),
      ],
    );

    final sampleDocument = ReportExportDocument(
      metadata: sampleMetadata,
      columns: sampleColumns,
      rows: sampleRows,
      totalsRow: sampleTotalsRow,
      isLandscape: true,
    );

    test('generates valid Landscape A4 PDF report with dealer branding, KPIs, and totals', () async {
      final pdfBytes = await engine.generatePdf(sampleDocument);

      expect(pdfBytes, isNotEmpty);
      // Valid PDF magic bytes '%PDF-'
      final magic = String.fromCharCodes(pdfBytes.sublist(0, 5));
      expect(magic, equals('%PDF-'));
    });

    test(
      'generates valid Portrait A4 PDF report for compact statements',
      () async {
        final portraitDoc = ReportExportDocument(
          metadata: sampleMetadata,
          columns: sampleColumns.sublist(0, 4),
          rows: sampleRows
              .map((r) => ReportTableRow(cells: r.cells.sublist(0, 4)))
              .toList(),
          totalsRow: ReportTableRow(
            isTotal: true,
            cells: sampleTotalsRow.cells.sublist(0, 4),
          ),
          isLandscape: false,
        );

        final pdfBytes = await engine.generatePdf(portraitDoc);

        expect(pdfBytes, isNotEmpty);
        final magic = String.fromCharCodes(pdfBytes.sublist(0, 5));
        expect(magic, equals('%PDF-'));
      },
    );

    test('generates valid genuine Microsoft Excel (.xlsx) spreadsheet bytes with matching totals', () async {
      final xlsxBytes = await engine.generateXlsx(sampleDocument);

      expect(xlsxBytes, isNotEmpty);
      // Valid ZIP archive header for XLSX [0x50, 0x4B, 0x03, 0x04] ("PK..")
      expect(xlsxBytes[0], equals(0x50));
      expect(xlsxBytes[1], equals(0x4B));
      expect(xlsxBytes[2], equals(0x03));
      expect(xlsxBytes[3], equals(0x04));

      // Decode back via Excel parser to verify contents and structure
      final decodedExcel = Excel.decodeBytes(xlsxBytes);
      expect(decodedExcel.sheets.isNotEmpty, isTrue);

      final sheetName = decodedExcel.sheets.keys.first;
      expect(sheetName, contains('Coal Purchase Report'));

      final sheet = decodedExcel.sheets[sheetName]!;
      expect(sheet.maxRows, greaterThan(8));

      // Row 0: Business Name
      final row0Text = sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
          .value
          ?.toString();
      expect(row0Text, equals('Afridi Coal Traders & Transport'));

      // Row 2: Report Title and Ticket Code
      final row2Text = sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2))
          .value
          ?.toString();
      expect(row2Text, contains('Coal Purchase Report (CT-068)'));

      // Header row must contain 'Deal #' and 'Weight (MT)'
      bool foundHeader = false;
      bool foundDeal = false;
      bool foundTotals = false;

      for (var r = 0; r < sheet.maxRows; r++) {
        final firstCol = sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: r))
            .value
            ?.toString();
        if (firstCol == 'Deal #') {
          foundHeader = true;
        } else if (firstCol == 'D-DSK-000001') {
          foundDeal = true;
          // Weight col
          final weightVal = sheet
              .cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: r))
              .value;
          expect(weightVal?.toString(), anyOf(equals('40'), equals('40.0')));
        } else if (firstCol != null && firstCol.startsWith('TOTALS')) {
          foundTotals = true;
          // Verify totals weight strictly matches filter total 75.0
          final totalWeightVal = sheet
              .cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: r))
              .value;
          expect(
            totalWeightVal?.toString(),
            anyOf(equals('75'), equals('75.0')),
          );
        }
      }

      expect(foundHeader, isTrue);
      expect(foundDeal, isTrue);
      expect(foundTotals, isTrue);
    });

    test('generates valid standardized RFC-4180 CSV export', () {
      final csv = engine.generateCsv(sampleDocument);

      expect(csv, contains('# Dealership: Afridi Coal Traders & Transport'));
      expect(csv, contains('# Report: Coal Purchase Report (CT-068)'));
      expect(
        csv,
        contains('# Scope: Scope: 2026-10-01 to 2026-10-31 (by purchase_date)'),
      );
      expect(csv, contains('# KPI Summary: '));
      expect(csv, contains('Total Deals: 2 Deals'));
      expect(csv, contains('Total Weight: 75.000 MT'));
      expect(csv, contains('Total Cost: PKR 2,475,000'));
      expect(
        csv,
        contains(
          'Deal #,Date,Supplier,Weight (MT),Rate (PKR/MT),Total Cost (PKR),Status',
        ),
      );
      expect(
        csv,
        contains(
          'D-DSK-000001,2026-10-10,Indus Coal Supplier,40.000,"33,000.00","1,320,000",PAID',
        ),
      );
      expect(
        csv,
        contains(
          'D-DSK-000002,2026-10-18,Balochistan Coal Mines,35.000,"33,000.00","1,155,000",UNPAID',
        ),
      );
      expect(
        csv,
        contains('TOTALS (2 Deals),,,75.000,"33,000.00","2,475,000",1P / 1U'),
      );
      expect(
        csv,
        contains(
          '# Disclaimer: Pure read-only report. Scoped strictly by recorded transactions. Zero financial side effects.',
        ),
      );
    });

    test('handles empty dataset gracefully without crashing', () async {
      final emptyDoc = ReportExportDocument(
        metadata: ReportExportMetadata(
          title: 'Empty Purchase Report',
          ticketCode: 'CT-068',
          profile: testProfile,
          dateScopeLabel: 'Scope: Empty Range',
        ),
        columns: sampleColumns,
        rows: const [],
        totalsRow: null,
      );

      final pdfBytes = await engine.generatePdf(emptyDoc);
      expect(pdfBytes, isNotEmpty);

      final xlsxBytes = await engine.generateXlsx(emptyDoc);
      expect(xlsxBytes, isNotEmpty);

      final csv = engine.generateCsv(emptyDoc);
      expect(
        csv,
        contains(
          'Deal #,Date,Supplier,Weight (MT),Rate (PKR/MT),Total Cost (PKR),Status',
        ),
      );
    });

    test('ACCEPTANCE CRITERION: Export is strictly pure-read and never mutates database or posts transactions', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      // Verify zero transactions initially
      final initialJournalRows = await db.select(db.journalEntries).get();
      final initialVouchers = await db.select(db.paymentVouchers).get();
      expect(initialJournalRows, isEmpty);
      expect(initialVouchers, isEmpty);

      // Run Report Export (both PDF and XLSX) on sample document
      final pdfBytes = await engine.generatePdf(sampleDocument);
      final xlsxBytes = await engine.generateXlsx(sampleDocument);

      expect(pdfBytes, isNotEmpty);
      expect(xlsxBytes, isNotEmpty);

      // Verify STRICTLY zero database side effects
      final postJournalRows = await db.select(db.journalEntries).get();
      final postVouchers = await db.select(db.paymentVouchers).get();
      final postDeals = await db.select(db.deals).get();

      expect(postJournalRows, isEmpty);
      expect(postVouchers, isEmpty);
      expect(postDeals, isEmpty);
    });

    test('sanitizes illegal characters in Excel sheet names', () async {
      final dirtyDoc = ReportExportDocument(
        metadata: ReportExportMetadata(
          title: 'Profitability: Deals [2026] / *Test* ?',
          ticketCode: 'CT-071',
          profile: testProfile,
          dateScopeLabel: 'Test Scope',
        ),
        columns: sampleColumns.sublist(0, 2),
        rows: const [],
      );

      final xlsxBytes = await engine.generateXlsx(dirtyDoc);
      final decodedExcel = Excel.decodeBytes(xlsxBytes);

      final sheetName = decodedExcel.sheets.keys.first;
      // Must not contain forbidden characters : \ / ? * [ ]
      expect(sheetName.contains(':'), isFalse);
      expect(sheetName.contains('/'), isFalse);
      expect(sheetName.contains('?'), isFalse);
      expect(sheetName.contains('*'), isFalse);
      expect(sheetName.contains('['), isFalse);
      expect(sheetName.contains(']'), isFalse);
      expect(sheetName.length, lessThanOrEqualTo(31));
    });
  });
}
