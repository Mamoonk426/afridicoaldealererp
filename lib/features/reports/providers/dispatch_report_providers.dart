import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../models/dispatch_report_models.dart';
import '../services/dispatch_report_service.dart';

export '../models/dispatch_report_models.dart';
export '../services/dispatch_report_service.dart';

/// Provider for the Dispatch & Weighment Report domain service (CT-066).
final dispatchReportServiceProvider = Provider<DispatchReportService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DispatchReportService(db: db);
});

/// Reactive stream provider for the filtered dispatch & weighment report.
final dispatchReportStreamProvider = StreamProvider.autoDispose
    .family<
      ({
        List<DispatchWeighmentReportItem> items,
        DispatchWeighmentReportSummary summary,
      }),
      DispatchReportFilter
    >((ref, filter) {
      final service = ref.watch(dispatchReportServiceProvider);
      return service.watchDispatchReport(filter);
    });
