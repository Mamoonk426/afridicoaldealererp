import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/style_guard.dart';

void main() {
  test('feature and shell style literal counts never increase per file', () {
    final repository = Directory.current;
    final baseline = readStyleGuardBaseline(repository);
    final current = scanStyleLiterals(repository);
    final failures = [
      ...compareStyleGuardSnapshots(baseline, current),
      ...validateMigratedStyleGuardFiles(
        current,
        readMigratedStyleGuardFiles(repository),
      ),
    ];

    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
