import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/erp_motion.dart';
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

    return statusAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (snapshot) {
        final notConfigured = !snapshot.config.hasPassphrase;
        final level = notConfigured
            ? BackupStatusLevel.red
            : snapshot.level;
        final (
          Color bgColor,
          Color fgColor,
          IconData icon,
          String label,
        ) = switch (level) {
          BackupStatusLevel.green => (
            ErpColors.successSurface,
            ErpColors.success,
            Icons.cloud_done_outlined,
            'Backup OK',
          ),
          BackupStatusLevel.amber => (
            ErpColors.warningSurface,
            ErpColors.warning,
            Icons.schedule,
            'Backup due',
          ),
          BackupStatusLevel.red => (
            ErpColors.errorSurface,
            ErpColors.error,
            Icons.warning_amber_rounded,
            notConfigured
                ? 'Backup not configured'
                : !snapshot.folderAvailable
                ? 'Backup folder unavailable'
                : 'Backup needed',
          ),
        };

        final borderRadius = BorderRadius.circular(ErpRadii.control);

        return Semantics(
          button: true,
          label: 'Backup status: $label. Tap to open backup settings.',
          child: ErpPressable(
            child: Material(
              color: bgColor,
              shape: RoundedRectangleBorder(
                borderRadius: borderRadius,
                side: BorderSide(color: fgColor.withValues(alpha: 0.35)),
              ),
              child: InkWell(
                borderRadius: borderRadius,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BackupRestoreScreen(),
                    ),
                  );
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 44,
                    maxHeight: 44,
                    maxWidth: 260,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 16, color: fgColor),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: fgColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
