import 'dart:io';
import 'dart:typed_data';

import 'package:excel_plus/excel_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/features/reports/export/report_file_saver.dart';

void main() {
  test(
    'saves workbook bytes as distinct .xlsx files with safe names',
    () async {
      final directory = await Directory.systemTemp.createTemp('erp-workbook-');
      addTearDown(() => directory.delete(recursive: true));
      final saver = ReportFileSaver(destinationDirectory: directory);
      final workbook = Excel.createExcel();
      workbook['Sheet1'].appendRow([TextCellValue('Party Ledger')]);
      final bytes = Uint8List.fromList(workbook.save()!);

      final first = await saver.saveWorkbook(
        bytes: bytes,
        suggestedName: 'Party Ledger/Quetta:2026.xlsx',
      );
      final second = await saver.saveWorkbook(
        bytes: bytes,
        suggestedName: 'Party Ledger/Quetta:2026.xlsx',
      );

      expect(first, isNotNull);
      expect(second, isNot(first));
      expect(first, endsWith('Party_Ledger_Quetta_2026.xlsx'));
      expect(second, endsWith('Party_Ledger_Quetta_2026_2.xlsx'));
      expect(await File(first!).readAsBytes(), bytes);
      expect(await File(second!).readAsBytes(), bytes);
      expect(
        Excel.decodeBytes(await File(first).readAsBytes()).sheets,
        isNotEmpty,
      );
    },
  );
}
