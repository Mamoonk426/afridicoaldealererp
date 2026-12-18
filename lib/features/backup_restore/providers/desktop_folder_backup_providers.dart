import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/backup_encryption_service.dart';
import '../services/desktop_auto_backup_coordinator.dart';
import '../services/desktop_folder_backup_config_service.dart';
import '../services/desktop_folder_backup_service.dart';
import 'backup_restore_providers.dart';
import 'restore_providers.dart';

/// Whether the current platform is a supported desktop OS (Windows or macOS).
bool get isDesktopBackupPlatform => Platform.isWindows || Platform.isMacOS;

/// True when running under `flutter test`.
///
/// Widget tests mount [AppShell], so we must not install real 30s/6h timers
/// there (they would outlive the test and trip pending-timer checks).
bool get isFlutterTestEnvironment =>
    Platform.environment['FLUTTER_TEST'] == 'true';

/// Whether the app should automatically start desktop auto-backups.
bool get shouldAutoStartDesktopBackup =>
    isDesktopBackupPlatform && !isFlutterTestEnvironment;

/// Overridable desktop-platform check for UI that must render on all hosts.
final isDesktopBackupPlatformProvider = Provider<bool>(
  (ref) => isDesktopBackupPlatform,
);

final desktopFolderBackupConfigServiceProvider =
    Provider<DesktopFolderBackupConfigService>((ref) {
      return DesktopFolderBackupConfigService();
    });

final desktopFolderBackupServiceProvider = Provider<DesktopFolderBackupService>(
  (ref) {
    return DesktopFolderBackupService(
      configService: ref.watch(desktopFolderBackupConfigServiceProvider),
      exportService: ref.watch(backupExportServiceProvider),
      encryptionService: BackupEncryptionService(),
      validationService: BackupValidationService(),
    );
  },
);

/// Schedules desktop folder backups after startup and every 6 hours.
final desktopAutoBackupCoordinatorProvider =
    Provider<DesktopAutoBackupCoordinator>((ref) {
      final coordinator = DesktopAutoBackupCoordinator(
        backupService: ref.watch(desktopFolderBackupServiceProvider),
        configService: ref.watch(desktopFolderBackupConfigServiceProvider),
        isRestoreInProgress: () =>
            ref.read(restoreExecutionStateProvider).isLoading,
        onStatusChanged: () {
          ref.invalidate(desktopBackupStatusProvider);
        },
      );
      ref.onDispose(coordinator.stop);
      return coordinator;
    });

class DesktopBackupStatusSnapshot {
  const DesktopBackupStatusSnapshot({
    required this.config,
    required this.folderAvailable,
    required this.level,
  });

  final DesktopFolderBackupConfig config;
  final bool folderAvailable;
  final BackupStatusLevel level;
}

final desktopBackupStatusProvider = FutureProvider<DesktopBackupStatusSnapshot>(
  (ref) async {
    final configService = ref.watch(desktopFolderBackupConfigServiceProvider);
    final backupService = ref.watch(desktopFolderBackupServiceProvider);
    final config = await configService.loadConfig();
    final folderValidation = await backupService.validateFolder(
      config.folderPath,
    );
    final level = DesktopFolderBackupService.computeStatusLevel(
      config,
      folderAvailable: folderValidation.isValid,
    );
    return DesktopBackupStatusSnapshot(
      config: config,
      folderAvailable: folderValidation.isValid,
      level: level,
    );
  },
);
