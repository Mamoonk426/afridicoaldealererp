import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/widgets/erp_motion.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/desktop_folder_backup_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/desktop_folder_backup_config_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/desktop_folder_backup_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/ui/widgets/desktop_backup_status_chip.dart';

void main() {
  Widget buildHarness({
    required DesktopBackupStatusSnapshot snapshot,
    required double width,
  }) {
    return ProviderScope(
      key: ValueKey('${snapshot.level}-${snapshot.folderAvailable}'),
      overrides: [
        isDesktopBackupPlatformProvider.overrideWithValue(true),
        desktopBackupStatusProvider.overrideWith((_) async => snapshot),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: width,
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const DesktopBackupStatusChip(),
                Container(
                  key: const ValueKey('test-period-filter'),
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: ErpColors.surface,
                    border: Border.all(color: ErpColors.border),
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 16,
                        color: ErpColors.slate,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'This Month',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: ErpColors.charcoal,
                        ),
                      ),
                    ],
                  ),
                ),
                ErpPressable(
                  child: ElevatedButton.icon(
                    key: const ValueKey('test-new-deal'),
                    onPressed: () {},
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New Deal'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  group('DesktopBackupStatusChip', () {
    testWidgets('matches height of period filter and New Deal button', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildHarness(
          width: 1440,
          snapshot: const DesktopBackupStatusSnapshot(
            config: DesktopFolderBackupConfig(hasPassphrase: true),
            folderAvailable: true,
            level: BackupStatusLevel.green,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chipHeight = tester
          .getSize(find.byType(DesktopBackupStatusChip))
          .height;
      final filterHeight = tester
          .getSize(find.byKey(const ValueKey('test-period-filter')))
          .height;
      final buttonHeight = tester
          .getSize(find.byKey(const ValueKey('test-new-deal')))
          .height;

      expect(chipHeight, equals(44.0));
      expect(filterHeight, equals(44.0));
      expect(buttonHeight, equals(44.0));
    });

    testWidgets('preserves Semantics label for green, amber, and red states', (
      tester,
    ) async {
      final cases = <(BackupStatusLevel, bool, String)>[
        (
          BackupStatusLevel.green,
          true,
          'Backup status: Backup OK. Tap to open backup settings.',
        ),
        (
          BackupStatusLevel.amber,
          true,
          'Backup status: Backup due. Tap to open backup settings.',
        ),
        (
          BackupStatusLevel.red,
          false,
          'Backup status: Backup folder unavailable. Tap to open backup settings.',
        ),
        (
          BackupStatusLevel.red,
          true,
          'Backup status: Backup needed. Tap to open backup settings.',
        ),
      ];

      for (final (level, folderAvailable, expectedLabel) in cases) {
        await tester.pumpWidget(
          buildHarness(
            width: 1440,
            snapshot: DesktopBackupStatusSnapshot(
              config: const DesktopFolderBackupConfig(hasPassphrase: true),
              folderAvailable: folderAvailable,
              level: level,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                w.properties.button == true &&
                w.properties.label == expectedLabel,
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('shows not-configured status when no passphrase is set', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildHarness(
          width: 1440,
          snapshot: const DesktopBackupStatusSnapshot(
            config: DesktopFolderBackupConfig(),
            folderAvailable: true,
            level: BackupStatusLevel.green,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Backup not configured'), findsOneWidget);
    });

    testWidgets('long label does not overflow at 800, 1024, and 1440 widths', (
      tester,
    ) async {
      for (final width in [800.0, 1024.0, 1440.0]) {
        await tester.pumpWidget(
          buildHarness(
            width: width,
            snapshot: const DesktopBackupStatusSnapshot(
              config: DesktopFolderBackupConfig(hasPassphrase: true),
              folderAvailable: false,
              level: BackupStatusLevel.red,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Backup folder unavailable'), findsOneWidget);
      }
    });
  });
}
