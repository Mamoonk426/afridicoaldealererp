import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

final reportFileSaverProvider = Provider<ReportFileSaver>(
  (ref) => const ReportFileSaver(),
);

/// Saves a generated workbook as a real file without touching report source data.
class ReportFileSaver {
  const ReportFileSaver({this.destinationDirectory});

  final Directory? destinationDirectory;

  static const _channel = MethodChannel('afridicoal/report_exports');

  /// Returns the chosen/saved location, or null when the Android picker is cancelled.
  Future<String?> saveWorkbook({
    required Uint8List bytes,
    required String suggestedName,
  }) async {
    final safeBase = suggestedName
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final fileName = safeBase.toLowerCase().endsWith('.xlsx')
        ? safeBase
        : '$safeBase.xlsx';

    if (Platform.isAndroid && destinationDirectory == null) {
      return _channel.invokeMethod<String>('saveWorkbook', {
        'fileName': fileName,
        'bytes': bytes,
      });
    }

    final directory =
        destinationDirectory ??
        await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    var destination = File(path.join(directory.path, fileName));
    var suffix = 2;
    while (await destination.exists()) {
      final stem = fileName.substring(0, fileName.length - 5);
      destination = File(path.join(directory.path, '${stem}_$suffix.xlsx'));
      suffix++;
    }
    await destination.writeAsBytes(bytes, flush: true);
    return destination.path;
  }
}
