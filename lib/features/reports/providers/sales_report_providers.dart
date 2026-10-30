import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../models/sales_report_models.dart';
import '../services/sales_report_service.dart';

export '../models/sales_report_models.dart';
export '../services/sales_report_service.dart';

/// Provider for the Sales Report domain service (CT-069).
final salesReportServiceProvider = Provider<SalesReportService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return SalesReportService(db: db);
});

/// Reactive stream provider for the filtered sales report.
final salesReportStreamProvider = StreamProvider.autoDispose
    .family<
      ({List<SalesReportItem> items, SalesReportSummary summary}),
      SalesReportFilter
    >((ref, filter) {
      final service = ref.watch(salesReportServiceProvider);
      return service.watchSalesReport(filter);
    });
