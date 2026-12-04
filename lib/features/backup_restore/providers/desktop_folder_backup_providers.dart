import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/backup_encryption_service.dart';
import '../services/desktop_folder_backup_config_service.dart';
import '../services/desktop_folder_backup_service.dart';
import 'backup_restore_providers.dart';

/// Whether the current platform is a supported desktop OS (Windows or macOS).
bool get isDesktopBackupPlatform => Platform.isWindows || Platform.isMacOS;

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
