import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'generic_report_export_engine.dart';

export 'generic_report_export_engine.dart';
export 'report_export_models.dart';

/// Riverpod provider for the singleton [GenericReportExportEngine].
final genericReportExportEngineProvider = Provider<GenericReportExportEngine>((
  ref,
) {
  return const GenericReportExportEngine();
});
