import 'dart:convert';
import 'dart:io';

const styleGuardBaselinePath = 'tool/style_guard_baseline.json';
const styleGuardMigratedFilesPath = 'tool/style_guard_migrated_files.txt';
const styleGuardRoots = ['lib/features', 'lib/app/shell'];

const _rules = <String, String>{
  'colorConstructor': r'\bColor\s*\(',
  'materialColors': r'\bColors\.',
  'fontSize': r'\bfontSize\s*:',
  'rawEdgeInsets':
      r'\bEdgeInsets\.(?:all|symmetric|only|fromLTRB)\s*\([^;\n]*\d',
  'rawBorderRadius':
      r'\b(?:BorderRadius|Radius)\.(?:circular|elliptical)\s*\(\s*\d',
};

typedef StyleGuardSnapshot = Map<String, Map<String, int>>;

StyleGuardSnapshot scanStyleLiterals(Directory repository) {
  final snapshot = <String, Map<String, int>>{};
  for (final root in styleGuardRoots) {
    final directory = Directory('${repository.path}/$root');
    if (!directory.existsSync()) continue;
    final files =
        directory
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final relative = file.path.substring(repository.path.length + 1);
      final source = file.readAsStringSync();
      final counts = <String, int>{};
      for (final entry in _rules.entries) {
        counts[entry.key] = RegExp(entry.value).allMatches(source).length;
      }
      counts['total'] = counts.values.fold(0, (sum, value) => sum + value);
      snapshot[relative] = counts;
    }
  }
  return snapshot;
}

StyleGuardSnapshot readStyleGuardBaseline(Directory repository) {
  final file = File('${repository.path}/$styleGuardBaselinePath');
  final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final entry in decoded.entries)
      entry.key: {
        for (final count in (entry.value as Map<String, dynamic>).entries)
          count.key: count.value as int,
      },
  };
}

List<String> compareStyleGuardSnapshots(
  StyleGuardSnapshot baseline,
  StyleGuardSnapshot current,
) {
  final failures = <String>[];
  for (final file in current.keys) {
    final previous = baseline[file] ?? const <String, int>{};
    for (final rule in _rules.keys) {
      final before = previous[rule] ?? 0;
      final now = current[file]?[rule] ?? 0;
      if (now > before) failures.add('$file: $rule increased $before → $now');
    }
  }
  return failures;
}

Set<String> readMigratedStyleGuardFiles(Directory repository) {
  final file = File('${repository.path}/$styleGuardMigratedFilesPath');
  if (!file.existsSync()) return const {};
  return file
      .readAsLinesSync()
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty && !line.startsWith('#'))
      .toSet();
}

List<String> validateMigratedStyleGuardFiles(
  StyleGuardSnapshot current,
  Set<String> migratedFiles,
) => [
  for (final file in migratedFiles)
    if ((current[file]?['total'] ?? 0) != 0)
      '$file: migrated files must contain zero guarded style literals '
          '(found ${current[file]?['total'] ?? 0})',
];

void writeStyleGuardBaseline(
  Directory repository,
  StyleGuardSnapshot snapshot,
) {
  final encoder = const JsonEncoder.withIndent('  ');
  File('${repository.path}/$styleGuardBaselinePath')
    ..createSync(recursive: true)
    ..writeAsStringSync('${encoder.convert(snapshot)}\n');
}

Map<String, int> styleGuardTotals(StyleGuardSnapshot snapshot) {
  final totals = {for (final rule in _rules.keys) rule: 0};
  for (final counts in snapshot.values) {
    for (final rule in _rules.keys) {
      totals[rule] = totals[rule]! + (counts[rule] ?? 0);
    }
  }
  totals['total'] = totals.values.fold(0, (sum, value) => sum + value);
  return totals;
}

void main(List<String> arguments) {
  final repository = Directory.current;
  final current = scanStyleLiterals(repository);
  if (arguments.contains('--update')) {
    writeStyleGuardBaseline(repository, current);
    stdout.writeln('Updated $styleGuardBaselinePath');
    stdout.writeln(styleGuardTotals(current));
    return;
  }
  final baseline = readStyleGuardBaseline(repository);
  final failures = [
    ...compareStyleGuardSnapshots(baseline, current),
    ...validateMigratedStyleGuardFiles(
      current,
      readMigratedStyleGuardFiles(repository),
    ),
  ];
  if (failures.isNotEmpty) {
    stderr.writeln('Style guard failed:');
    for (final failure in failures) {
      stderr.writeln('  $failure');
    }
    exitCode = 1;
    return;
  }
  stdout.writeln('Style guard passed: ${styleGuardTotals(current)}');
}
