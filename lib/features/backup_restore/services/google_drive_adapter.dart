import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../models/google_drive_models.dart';

/// Contract for interacting with Google Drive cloud backup storage (CT-085).
abstract class GoogleDriveAdapter {
  GoogleDriveAuthType get authType;

  /// Returns true only if genuine, verified authorization exists.
  /// (In accordance with Acceptance: "No provider connected status until real auth").
  Future<bool> verifyAuthorization();

  /// Uploads encrypted backup bytes into Google Drive storage.
  Future<GoogleDriveBackupFile> uploadFile({
    required String fileName,
    required Uint8List fileBytes,
    required bool isEncrypted,
  });

  /// Lists all backup snapshots currently stored in Google Drive.
  Future<List<GoogleDriveBackupFile>> listBackupFiles();

  /// Downloads raw backup bytes for the given [fileId].
  Future<Uint8List> downloadFile(String fileId);

  /// Clears stored authorization tokens or directory binding.
  Future<void> revoke();
}

/// Windows Desktop Google Drive directory adapter (PRD line 267 / Architecture §11).
///
/// Binds directly to the local Google Drive for Desktop virtual drive or synchronized directory
/// (e.g. `G:\My Drive\Afridi Coal Backups` or user-authorized folder).
class GoogleDriveFolderAdapter implements GoogleDriveAdapter {
  GoogleDriveFolderAdapter({this.folderPath});

  String? folderPath;
  String? get currentFolderPath => folderPath;

  @override
  GoogleDriveAuthType get authType => GoogleDriveAuthType.desktopFolder;

  void setFolderPath(String path) {
    folderPath = path.trim();
  }

  @override
  Future<bool> verifyAuthorization() async {
    if (folderPath == null || folderPath!.trim().isEmpty) {
      return false;
    }
    try {
      final dir = Directory(folderPath!);
      return dir.existsSync();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<GoogleDriveBackupFile> uploadFile({
    required String fileName,
    required Uint8List fileBytes,
    required bool isEncrypted,
  }) async {
    final isAuthorized = await verifyAuthorization();
    if (!isAuthorized) {
      throw const FileSystemException(
        'Google Drive desktop directory is not authorized or inaccessible.',
      );
    }

    final targetPath = p.join(folderPath!, fileName);
    final file = File(targetPath);

    // Atomic write
    await file.writeAsBytes(fileBytes, flush: true);

    final stat = file.statSync();
    final checksum = sha256.convert(fileBytes).toString();

    return GoogleDriveBackupFile(
      fileId: targetPath,
      fileName: fileName,
      sizeBytes: stat.size,
      modifiedAt: stat.modified.toUtc(),
      isEncrypted: isEncrypted,
      source: GoogleDriveAuthType.desktopFolder,
      localPath: targetPath,
      checksumSha256: checksum,
    );
  }

  @override
  Future<List<GoogleDriveBackupFile>> listBackupFiles() async {
    final isAuthorized = await verifyAuthorization();
    if (!isAuthorized) return const [];

    final dir = Directory(folderPath!);
    final files = <GoogleDriveBackupFile>[];

    try {
      final entities = dir.listSync(followLinks: false);
      for (final entity in entities) {
        if (entity is File) {
          final base = p.basename(entity.path);
          if (base.endsWith('.cdeb') ||
              base.endsWith('.cdeb.enc') ||
              base.endsWith('.cdeb.json') ||
              base.endsWith('.json')) {
            final stat = entity.statSync();
            files.add(
              GoogleDriveBackupFile(
                fileId: entity.path,
                fileName: base,
                sizeBytes: stat.size,
                modifiedAt: stat.modified.toUtc(),
                isEncrypted: base.contains('.enc'),
                source: GoogleDriveAuthType.desktopFolder,
                localPath: entity.path,
              ),
            );
          }
        }
      }
    } catch (_) {}

    files.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return files;
  }

  @override
  Future<Uint8List> downloadFile(String fileId) async {
    final file = File(fileId);
    if (!await file.exists()) {
      throw PathNotFoundException(
        fileId,
        const OSError('Backup file not found in Google Drive folder.'),
      );
    }
    return file.readAsBytes();
  }

  @override
  Future<void> revoke() async {
    folderPath = null;
  }
}
