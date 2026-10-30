import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../models/purchase_report_models.dart';
import '../services/purchase_report_service.dart';

export '../models/purchase_report_models.dart';
export '../services/purchase_report_service.dart';

/// Provider for the Purchase Report domain service (CT-068).
final purchaseReportServiceProvider = Provider<PurchaseReportService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return PurchaseReportService(db: db);
});

/// Reactive stream provider for the filtered purchase report.
final purchaseReportStreamProvider = StreamProvider.autoDispose
    .family<
      ({List<PurchaseReportItem> items, PurchaseReportSummary summary}),
      PurchaseReportFilter
    >((ref, filter) {
      final service = ref.watch(purchaseReportServiceProvider);
      return service.watchPurchaseReport(filter);
    });
