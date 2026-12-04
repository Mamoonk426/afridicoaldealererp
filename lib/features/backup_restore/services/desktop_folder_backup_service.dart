import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../models/backup_encryption_models.dart';
import '../models/backup_package.dart';
import 'backup_encryption_service.dart';
import 'backup_export_service.dart';
import 'backup_validation_service.dart';
import 'desktop_folder_backup_config_service.dart';
import 'google_drive_backup_service.dart';

/// Result of validating a desktop backup folder.
class BackupFolderValidationResult {
  const BackupFolderValidationResult({
    required this.isValid,
    required this.message,
  });

  final bool isValid;
  final String message;
}

/// Entry representing a backup file in the configured desktop folder.
class DesktopBackupFileEntry {
  const DesktopBackupFileEntry({
    required this.filePath,
    required this.fileName,
    required this.modifiedAt,
    required this.sizeBytes,
  });

  final String filePath;
  final String fileName;
  final DateTime modifiedAt;
  final int sizeBytes;
}

/// Result of a desktop folder backup run.
class DesktopBackupRunResult {
  const DesktopBackupRunResult({
    required this.success,
    this.filePath,
    this.errorMessage,
    this.skipped = false,
  });

  final bool success;
  final String? filePath;
  final String? errorMessage;
  final bool skipped;
}

/// Status color levels for the last-backup status chip.
enum BackupStatusLevel {
  green,
  amber,
  red,
}

/// Service for validating a desktop backup folder, suggesting Google Drive
/// for desktop locations, running atomic encrypted backups, and enforcing
/// retention.
class DesktopFolderBackupService {
  DesktopFolderBackupService({
    required this.configService,
    required this.exportService,
    required this.encryptionService,
    required this.validationService,
    DateTime Function()? nowProvider,
  }) : _now = nowProvider ?? DateTime.now;

  final DesktopFolderBackupConfigService configService;
  final BackupExportService exportService;
  final BackupEncryptionService encryptionService;
  final BackupValidationService validationService;
  final DateTime Function() _now;

  /// Matches `CoalERP_backup_<yyyyMMdd_HHmmss>_<devicePrefix>.cdeb.enc`.
  static final RegExp backupFileNamePattern = RegExp(
    r'^CoalERP_backup_(\d{8}_\d{6})_([A-Za-z0-9_-]+)\.cdeb\.enc$',
  );

  static const int retentionMaxFiles = 30;
  static const int retentionProtectedNewest = 3;

  bool _isRunning = false;
  bool get isRunning => _isRunning;

  /// Validates that [folderPath] exists and is writable by writing and
  /// deleting a small probe file.
  Future<BackupFolderValidationResult> validateFolder(String? folderPath) async {
    if (folderPath == null || folderPath.trim().isEmpty) {
      return const BackupFolderValidationResult(
        isValid: false,
        message: 'Folder not found or not writable',
      );
    }

    final dir = Directory(folderPath.trim());
    try {
      if (!await dir.exists()) {
        return const BackupFolderValidationResult(
          isValid: false,
          message: 'Folder not found or not writable',
        );
      }

      final probeName = '.cdeb_probe_${_now().microsecondsSinceEpoch}';
      final probeFile = File(p.join(dir.path, probeName));
      await probeFile.writeAsString('probe', flush: true);
      if (await probeFile.exists()) {
        await probeFile.delete();
      }

      return const BackupFolderValidationResult(
        isValid: true,
        message: 'OK',
      );
    } catch (_) {
      return const BackupFolderValidationResult(
        isValid: false,
        message: 'Folder not found or not writable',
      );
    }
  }

  /// Suggests common Google Drive for desktop locations if they exist on disk.
  /// Never auto-selects them.
  Future<List<String>> suggestGoogleDriveFolders() async {
    final candidates = <String>[];
    if (Platform.isWindows) {
      candidates.add(r'G:\My Drive');
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null && userProfile.isNotEmpty) {
        candidates.add(p.join(userProfile, 'My Drive'));
      }
    } else if (Platform.isMacOS) {
      final home = Platform.environment['HOME'];
      if (home != null && home.isNotEmpty) {
        candidates.add(p.join(home, 'Google Drive', 'My Drive'));
        final cloudStorage = Directory(p.join(home, 'Library', 'CloudStorage'));
        if (await cloudStorage.exists()) {
          await for (final entity in cloudStorage.list()) {
            if (entity is Directory &&
                p.basename(entity.path).startsWith('GoogleDrive-')) {
              candidates.add(p.join(entity.path, 'My Drive'));
            }
          }
        }
      }
    }

    final existing = <String>[];
    for (final path in candidates) {
      if (await Directory(path).exists()) {
        existing.add(path);
      }
    }
    return existing;
  }
}
