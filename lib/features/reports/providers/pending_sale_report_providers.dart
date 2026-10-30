import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../models/pending_sale_report_models.dart';
import '../services/pending_sale_report_service.dart';

export '../models/pending_sale_report_models.dart';
export '../services/pending_sale_report_service.dart';

/// Provider for the Pending-Sale Report domain service (CT-070).
final pendingSaleReportServiceProvider = Provider<PendingSaleReportService>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  return PendingSaleReportService(db: db);
});

/// Reactive stream provider for the filtered pending-sale report.
final pendingSaleReportStreamProvider = StreamProvider.autoDispose
    .family<
      ({List<PendingSaleReportItem> items, PendingSaleReportSummary summary}),
      PendingSaleReportFilter
    >((ref, filter) {
      final service = ref.watch(pendingSaleReportServiceProvider);
      return service.watchPendingSaleReport(filter);
    });
