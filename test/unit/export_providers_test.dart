import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/features/reports/export/export_providers.dart';

void main() {
  test('genericReportExportEngineProvider returns a working GenericReportExportEngine instance', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final engine = container.read(genericReportExportEngineProvider);
    expect(engine, isA<GenericReportExportEngine>());
  });
}
