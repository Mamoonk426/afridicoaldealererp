import 'dart:async';
import 'dart:io';

import 'package:afridicoaldealererp/core/pdf/pdf_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PDF theme embeds Noto Sans and renders Unicode glyphs', () async {
    final printed = <String>[];

    final bytes = await runZoned(
      () async {
        final theme = await loadErpPdfTheme();
        final document = pw.Document(theme: theme);
        document.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            build: (context) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Afridi Coal Traders — Ledger • Rs 1,250.00 × 2'),
                pw.Text(
                  'Bold heading',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
        );
        return document.save();
      },
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => printed.add(line),
      ),
    );

    expect(bytes, isNotEmpty);
    expect(
      printed.where(
        (line) =>
            line.contains('Unable to find a font') ||
            line.contains('no Unicode support'),
      ),
      isEmpty,
      reason: printed.join('\n'),
    );

    await File('/tmp/erp_pdf_unicode_sample.pdf').writeAsBytes(bytes);
  });
}
