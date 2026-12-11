import 'dart:convert';
import 'dart:developer' as developer;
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
    this.deviceId,
  });

  final String filePath;
  final String fileName;
  final DateTime modifiedAt;
  final int sizeBytes;

  /// Device prefix parsed from the filename, or `null` for legacy backups that
  /// do not carry one.
  final String? deviceId;

  /// Retention grouping key: the device id, or [DesktopFolderBackupService.unknownDeviceGroup].
  String get retentionGroup =>
      deviceId ?? DesktopFolderBackupService.unknownDeviceGroup;
}

/// Result of a desktop folder backup run.
class DesktopBackupRunResult {
  const DesktopBackupRunResult({
    required this.success,
    this.filePath,
    this.errorMessage,
    this.warningMessage,
    this.skipped = false,
  });

  final bool success;
  final String? filePath;
  final String? errorMessage;

  /// Non-fatal problem (e.g. retention cleanup) that did not invalidate a
  /// verified backup.
  final String? warningMessage;
  final bool skipped;
}

/// Status color levels for the last-backup status chip.
enum BackupStatusLevel { green, amber, red }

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

  /// Matches `CoalERP_backup_<yyyyMMdd_HHmmss>_<devicePrefix>.cdeb.enc` and
  /// legacy `CoalERP_backup_<yyyyMMdd_HHmmss>.cdeb.enc` (no device prefix).
  static final RegExp backupFileNamePattern = RegExp(
    r'^CoalERP_backup_(\d{8}_\d{6})(?:_([A-Za-z0-9_-]+))?\.cdeb\.enc$',
  );

  /// Matches this app's hidden atomic-write temp files, e.g.
  /// `.CoalERP_backup_<yyyyMMdd_HHmmss>_<devicePrefix>.cdeb.enc.tmp`.
  static final RegExp tempFileNamePattern = RegExp(
    r'^\..+\.cdeb\.enc\.tmp$',
  );

  /// Retention group for backups with no device prefix (old formats).
  static const String unknownDeviceGroup = 'unknown';

  /// Temp files older than this are removed at the start of each backup run.
  static const Duration staleTempMaxAge = Duration(hours: 1);

  static const int retentionMaxFiles = 30;
  static const int retentionProtectedNewest = 3;

  bool _isRunning = false;
  bool get isRunning => _isRunning;

  /// Validates that [folderPath] exists and is writable by writing and
  /// deleting a small probe file.
  Future<BackupFolderValidationResult> validateFolder(
    String? folderPath,
  ) async {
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

      return const BackupFolderValidationResult(isValid: true, message: 'OK');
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

  /// Returns true if automatic daily backup is enabled and the last successful
  /// backup is missing or older than 24 hours.
  bool shouldRunDailyBackup(DesktopFolderBackupConfig config) {
    if (!config.autoBackupEnabled) return false;
    final lastSuccess = config.lastSuccessAt;
    if (lastSuccess == null) return true;
    return _now().toUtc().difference(lastSuccess.toUtc()) >=
        const Duration(hours: 24);
  }

  /// Runs a daily backup only if [shouldRunDailyBackup] is true.
  Future<DesktopBackupRunResult> runDailyBackupIfDue() async {
    final config = await configService.loadConfig();
    if (!shouldRunDailyBackup(config)) {
      return const DesktopBackupRunResult(success: true, skipped: true);
    }
    return runBackup();
  }

  /// Formats a timestamp as `yyyyMMdd_HHmmss`.
  static String formatTimestamp(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$y$m${d}_$h$min$s';
  }

  /// Runs an encrypted atomic backup to the configured desktop folder.
  ///
  /// - Protected by an in-flight guard so two backups never run at once.
  /// - Never writes plaintext JSON to disk.
  /// - Re-reads, decrypts, and validates the written file before marking success.
  Future<DesktopBackupRunResult> runBackup() async {
    if (_isRunning) {
      return const DesktopBackupRunResult(
        success: false,
        skipped: true,
        errorMessage: 'Backup already in progress.',
      );
    }

    _isRunning = true;
    String? tempFilePath;
    String? warning;
    try {
      final attemptAt = _now();
      await configService.recordAttempt(attemptAt);

      final passphrase = await configService.getPassphrase();
      if (passphrase == null ||
          passphrase.length <
              DesktopFolderBackupConfigService.minPassphraseLength) {
        await configService.recordNotConfigured();
        return const DesktopBackupRunResult(
          success: false,
          errorMessage: DesktopFolderBackupConfigService.notConfiguredMessage,
        );
      }

      final folderPath = await configService.getFolderPath();
      final folderValidation = await validateFolder(folderPath);
      if (!folderValidation.isValid || folderPath == null) {
        const msg = 'Backup folder not found or not writable.';
        await configService.recordFailure(msg);
        return const DesktopBackupRunResult(success: false, errorMessage: msg);
      }

      // 0. Remove stale atomic-write temp files left by a previous crash.
      //    A failure here must never abort the backup.
      try {
        await cleanupStaleTempFiles(folderPath);
      } catch (e) {
        developer.log(
          'Stale temp cleanup failed (non-fatal): $e',
          name: 'DesktopFolderBackupService',
        );
        warning = 'Backup saved, but stale temp cleanup failed: $e';
      }

      // 1. Export consistent point-in-time package
      final package = await exportService.createBackupPackage();
      final jsonString = package.toFormattedJson(pretty: true);
      final jsonBytes = Uint8List.fromList(utf8.encode(jsonString));

      // 2. Encrypt off the UI thread (PBKDF2 runs on an isolate internally).
      final envelope = await encryptionService.encrypt(
        plainBytes: jsonBytes,
        passphrase: passphrase,
      );
      final encryptedBytes = Uint8List.fromList(
        utf8.encode(envelope.serialize(pretty: true)),
      );

      // 3. Atomic write: temp file in same folder -> rename
      final timestamp = formatTimestamp(attemptAt);
      final sanitizedPrefix = package.manifest.devicePrefix.replaceAll(
        RegExp(r'[^A-Za-z0-9_-]'),
        '_',
      );
      final safeDevicePrefix = sanitizedPrefix.isEmpty
          ? unknownDeviceGroup
          : sanitizedPrefix;
      final fileName = 'CoalERP_backup_${timestamp}_$safeDevicePrefix.cdeb.enc';
      final finalFilePath = p.join(folderPath, fileName);
      tempFilePath = p.join(folderPath, '.$fileName.tmp');

      final tempFile = File(tempFilePath);
      await tempFile.writeAsBytes(encryptedBytes, flush: true);
      await tempFile.rename(finalFilePath);
      tempFilePath = null;

      // 4. Re-read, decrypt, and validate checksum before marking success
      final writtenBytes = await File(finalFilePath).readAsBytes();
      final writtenEnvelope = EncryptedBackupEnvelope.deserialize(
        utf8.decode(writtenBytes),
      );
      final decryptedBytes = await encryptionService.decrypt(
        envelope: writtenEnvelope,
        passphrase: passphrase,
      );
      final decryptedPackage = await Isolate.run(
        () => BackupPackage.fromJsonString(utf8.decode(decryptedBytes)),
      );

      final validationResult = validationService.validatePackage(
        decryptedPackage,
      );
      if (!validationResult.isValid) {
        final msg =
            'Backup verification failed: ${validationResult.issues.map((e) => e.message).join(', ')}';
        await configService.recordFailure(msg);
        return DesktopBackupRunResult(success: false, errorMessage: msg);
      }

      // 5. Mark success BEFORE retention. Retention/cleanup failures are
      //    non-fatal and must never downgrade a verified backup.
      await configService.recordSuccess(_now());
      if (warning != null) {
        await configService.recordWarning(warning);
      }
      try {
        await applyRetentionPolicy(folderPath);
      } catch (e) {
        developer.log(
          'Backup retention failed after verified success (non-fatal): $e',
          name: 'DesktopFolderBackupService',
        );
        final retentionWarning =
            'Backup saved and verified, but retention cleanup failed: $e';
        warning = warning == null
            ? retentionWarning
            : '$warning; $retentionWarning';
        await configService.recordWarning(warning);
      }
      return DesktopBackupRunResult(
        success: true,
        filePath: finalFilePath,
        warningMessage: warning,
      );
    } catch (e) {
      final msg = 'Backup failed: $e';
      await configService.recordFailure(msg);
      return DesktopBackupRunResult(success: false, errorMessage: msg);
    } finally {
      if (tempFilePath != null) {
        try {
          final leftover = File(tempFilePath);
          if (await leftover.exists()) {
            await leftover.delete();
          }
        } catch (_) {}
      }
      _isRunning = false;
    }
  }

  /// Deletes this app's atomic-write temp files (`.…cdeb.enc.tmp`) in
  /// [folderPath] that are older than [maxAge].
  Future<int> cleanupStaleTempFiles(
    String folderPath, {
    Duration maxAge = staleTempMaxAge,
  }) async {
    final dir = Directory(folderPath);
    if (!await dir.exists()) return 0;

    final now = _now();
    var deleted = 0;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!tempFileNamePattern.hasMatch(name)) continue;
      try {
        final stat = await entity.stat();
        if (now.difference(stat.modified) <= maxAge) continue;
        await entity.delete();
        deleted++;
      } catch (_) {
        // Ignore individual files that cannot be inspected/deleted.
      }
    }
    return deleted;
  }

  /// Lists backup files in [folderPath] matching [backupFileNamePattern],
  /// sorted newest first (by filename timestamp, then modified time).
  Future<List<DesktopBackupFileEntry>> listBackupsInFolder(
    String folderPath,
  ) async {
    final dir = Directory(folderPath);
    if (!await dir.exists()) return const [];

    final entries = <DesktopBackupFileEntry>[];
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      final match = backupFileNamePattern.firstMatch(name);
      if (match == null) continue;
      final stat = await entity.stat();
      entries.add(
        DesktopBackupFileEntry(
          filePath: entity.path,
          fileName: name,
          modifiedAt: stat.modified,
          sizeBytes: stat.size,
          deviceId: match.group(2),
        ),
      );
    }

    entries.sort((a, b) {
      final byName = b.fileName.compareTo(a.fileName);
      if (byName != 0) return byName;
      return b.modifiedAt.compareTo(a.modifiedAt);
    });
    return entries;
  }

  /// Enforces retention on [folderPath], per device group:
  /// - Keeps the newest [maxFiles] (default 30) matching [backupFileNamePattern]
  ///   for each device.
  /// - Never deletes the newest [retentionProtectedNewest] (3) files per device.
  /// - Backups without a device id form an [unknownDeviceGroup] group and are
  ///   only pruned within that group, so one machine never deletes another
  ///   machine's backups in a shared folder (e.g. Google Drive).
  /// - Never touches files that do not match [backupFileNamePattern].
  Future<int> applyRetentionPolicy(
    String folderPath, {
    int maxFiles = retentionMaxFiles,
  }) async {
    final effectiveKeep = maxFiles < retentionProtectedNewest
        ? retentionProtectedNewest
        : maxFiles;
    final matching = await listBackupsInFolder(folderPath);
    if (matching.isEmpty) return 0;

    final groups = <String, List<DesktopBackupFileEntry>>{};
    for (final entry in matching) {
      groups.putIfAbsent(entry.retentionGroup, () => []).add(entry);
    }

    var deletedCount = 0;
    for (final group in groups.values) {
      if (group.length <= effectiveKeep) continue;
      // Group preserves the global newest-first ordering.
      for (var i = effectiveKeep; i < group.length; i++) {
        final file = File(group[i].filePath);
        if (await file.exists()) {
          await file.delete();
          deletedCount++;
        }
      }
    }
    return deletedCount;
  }

  /// Computes the status color level for the last-backup status chip:
  /// - [BackupStatusLevel.red] if [folderAvailable] is false, or
  ///   [config.lastSuccessAt] is null, or older than 7 days.
  /// - [BackupStatusLevel.green] if within 2 days.
  /// - [BackupStatusLevel.amber] if 3-7 days old.
  static BackupStatusLevel computeStatusLevel(
    DesktopFolderBackupConfig config, {
    required bool folderAvailable,
    DateTime? now,
  }) {
    if (!folderAvailable || config.lastSuccessAt == null) {
      return BackupStatusLevel.red;
    }
    final age = (now ?? DateTime.now()).toUtc().difference(
      config.lastSuccessAt!.toUtc(),
    );
    if (age <= const Duration(days: 2)) {
      return BackupStatusLevel.green;
    }
    if (age <= const Duration(days: 7)) {
      return BackupStatusLevel.amber;
    }
    return BackupStatusLevel.red;
  }
}
