import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/accounting/projections_providers.dart';
import '../../../core/database/app_database.dart';
import '../services/profitability_report_service.dart';

export '../../../core/accounting/projections_models.dart';
export '../../../core/accounting/projections_providers.dart';
export '../services/profitability_report_service.dart';

/// Provider for the Profitability Report domain service (CT-071).
final profitabilityReportServiceProvider = Provider<ProfitabilityReportService>(
  (ref) {
    final db = ref.watch(appDatabaseProvider);
    final projections = ref.watch(projectionsServiceProvider);
    return ProfitabilityReportService(db: db, projectionsService: projections);
  },
);

/// Reactive stream provider for the filtered profitability report (both P&L summary and deal list).
final profitabilityReportStreamProvider = StreamProvider.autoDispose
    .family<
      ({
        BusinessProfitAndLossProjection pnl,
        List<DealProfitabilityProjection> deals,
      }),
      PeriodDateFilter
    >((ref, filter) {
      final service = ref.watch(profitabilityReportServiceProvider);
      return service.watchProfitabilityReport(filter);
    });
