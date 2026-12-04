import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/desktop_folder_backup_providers.dart';
import '../../services/desktop_folder_backup_service.dart';
import '../backup_restore_screen.dart';

/// Displays the last-backup status chip on desktop (Windows & macOS).
/// Hidden on Android/iOS. Tapping opens [BackupRestoreScreen].
class DesktopBackupStatusChip extends ConsumerWidget {
  const DesktopBackupStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isDesktopBackupPlatform) {
      return const SizedBox.shrink();
    }

    final statusAsync = ref.watch(desktopBackupStatusProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return statusAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (snapshot) {
        final (Color bgColor, Color fgColor, IconData icon, String label) =
            switch (snapshot.level) {
          BackupStatusLevel.green => (
              colorScheme.primaryContainer,
              colorScheme.onPrimaryContainer,
              Icons.cloud_done_outlined,
              'Backup OK',
            ),
          BackupStatusLevel.amber => (
              colorScheme.tertiaryContainer,
              colorScheme.onTertiaryContainer,
              Icons.schedule,
              'Backup due',
            ),
          BackupStatusLevel.red => (
              colorScheme.errorContainer,
              colorScheme.onErrorContainer,
              Icons.warning_amber_rounded,
              !snapshot.folderAvailable
                  ? 'Backup folder unavailable'
                  : 'Backup needed',
            ),
        };

        return Semantics(
          button: true,
          label: 'Backup status: $label. Tap to open backup settings.',
          child: ActionChip(
            avatar: Icon(icon, size: 16, color: fgColor),
            label: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: fgColor,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            backgroundColor: bgColor,
            side: BorderSide.none,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const BackupRestoreScreen(),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
