import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/backup_encryption_models.dart';
import '../models/backup_package.dart';
import '../models/google_drive_models.dart';
import 'backup_encryption_service.dart';
import 'backup_export_service.dart';
import 'google_drive_adapter.dart';

abstract class KeyValueStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureKeyValueStorage implements KeyValueStorage {
  const SecureKeyValueStorage([this._storage = const FlutterSecureStorage()]);
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    await _storage.write(key: key, value: value);
  }

  @override
  Future<void> delete(String key) async {
    await _storage.delete(key: key);
  }
}

class InMemoryKeyValueStorage implements KeyValueStorage {
  final Map<String, String> _data = {};
  @override
  Future<String?> read(String key) async => _data[key];
  @override
  Future<void> write(String key, String value) async => _data[key] = value;
  @override
  Future<void> delete(String key) async => _data.remove(key);
}

/// Orchestrator for Google Drive cloud backup and encryption (CT-085).
///
/// Invariants (Architecture §11, SEC-AUTH-02, AGENTS.md):
/// - Acceptance: No provider connected status until genuine authorization is verified.
/// - Acceptance: Upload or cloud failures strictly preserve the local backup file intact.
/// - Encrypts backup packages using Authenticated Encryption before cloud upload.
class GoogleDriveBackupService {
  GoogleDriveBackupService({
    required this.exportService,
    required this.encryptionService,
    GoogleDriveAdapter? adapter,
    KeyValueStorage? storage,
    this.localBackupsDirectory,
  }) : _adapter = adapter ?? GoogleDriveFolderAdapter(),
       _storage = storage ?? const SecureKeyValueStorage();

  final BackupExportService exportService;
  final BackupEncryptionService encryptionService;
  GoogleDriveAdapter _adapter;
  final KeyValueStorage _storage;
  Directory? localBackupsDirectory;

  static const String _keyFolderPath = 'gdrive_desktop_folder_path';

  /// Active storage adapter.
  GoogleDriveAdapter get adapter => _adapter;

  /// Sets or swaps the active storage adapter (e.g. for testing).
  void setAdapter(GoogleDriveAdapter newAdapter) {
    _adapter = newAdapter;
  }

  /// Sets an explicit local storage directory for unit testing.
  void setLocalDirectory(Directory dir) {
    localBackupsDirectory = dir;
  }

  /// Verifies live authorization status (CT-085 Acceptance).
  ///
  /// Invariant: Must return [GoogleDriveConnectionStatus.disconnected] until real auth exists.
  Future<GoogleDriveConnectionStatus> getConnectionStatus() async {
    // If folder adapter, load saved path if not yet set
    if (_adapter is GoogleDriveFolderAdapter) {
      final folderAdapter = _adapter as GoogleDriveFolderAdapter;
      if (folderAdapter.currentFolderPath == null) {
        final saved = await _storage.read(_keyFolderPath);
        if (saved != null && saved.isNotEmpty) {
          folderAdapter.setFolderPath(saved);
        } else {
          // Check if OAuth tokens exist instead
          final oauthToken = await _storage.read(
            GoogleDriveRestAdapter.keyAccessToken,
          );
          if (oauthToken != null && oauthToken.isNotEmpty) {
            _adapter = GoogleDriveRestAdapter(storage: _storage);
          }
        }
      }
    }

    final isAuthorized = await _adapter.verifyAuthorization();
    return isAuthorized
        ? GoogleDriveConnectionStatus.connected
        : GoogleDriveConnectionStatus.disconnected;
  }

  /// Authorizes Google Drive direct cloud REST API credentials (CT-085).
  Future<bool> authorizeOAuth({
    required String accessToken,
    String? refreshToken,
    DateTime? expiry,
    String? clientId,
    String? clientSecret,
  }) async {
    final restAdapter = GoogleDriveRestAdapter(storage: _storage);
    await restAdapter.setOAuthTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiry: expiry,
      clientId: clientId,
      clientSecret: clientSecret,
    );
    final isValid = await restAdapter.verifyAuthorization();
    if (isValid) {
      _adapter = restAdapter;
    }
    return isValid;
  }

  /// Authorizes a local Google Drive for Desktop directory path.
  Future<bool> authorizeDesktopFolder(String folderPath) async {
    final cleanPath = folderPath.trim();
    if (cleanPath.isEmpty) return false;

    final dir = Directory(cleanPath);
    if (!dir.existsSync()) {
      return false;
    }

    if (_adapter is GoogleDriveFolderAdapter) {
      (_adapter as GoogleDriveFolderAdapter).setFolderPath(cleanPath);
    } else {
      _adapter = GoogleDriveFolderAdapter(folderPath: cleanPath);
    }

    final isValid = await _adapter.verifyAuthorization();
    if (isValid) {
      await _storage.write(_keyFolderPath, cleanPath);
    }
    return isValid;
  }

  /// Revokes authorization and returns to disconnected status.
  Future<void> disconnect() async {
    await _adapter.revoke();
    await _storage.delete(_keyFolderPath);
  }

  /// Resolves the local directory used to save and preserve local backups.
  Future<Directory> _getLocalBackupsDirectory() async {
    if (localBackupsDirectory != null) {
      return localBackupsDirectory!;
    }
    final appDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(
      p.join(appDir.path, 'AfridiCoalBackups', 'local'),
    );
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    return backupDir;
  }

  /// Legacy decrypt-only fallback passphrase for backups created before
  /// user-defined passphrases were required. NEVER use this to encrypt.
  static const String legacyDefaultPassphrase =
      'AfridiCoal-DefaultVaultKey-2026';

  static const int minPassphraseLength = 10;

  /// Creates a local point-in-time encrypted backup and uploads to Google Drive.
  ///
  /// Invariants:
  /// - Requires a user-set passphrase of at least 10 characters.
  /// - Never writes plaintext backup JSON to disk.
  /// - Writes encrypted envelope atomically (temp file in same folder + rename).
  /// - Failure during cloud upload MUST preserve the local encrypted backup file.
  Future<GoogleDriveUploadResult> createAndUploadBackup({
    String? passphrase,
  }) async {
    final trimmedPassphrase = passphrase?.trim() ?? '';
    if (trimmedPassphrase.length < minPassphraseLength) {
      throw ArgumentError(
        'Backup passphrase is required and must be at least '
        '$minPassphraseLength characters.',
      );
    }

    // 1. Generate consistent point-in-time backup package (CT-084)
    final package = await exportService.createBackupPackage();
    final jsonString = package.toFormattedJson(pretty: true);
    final jsonBytes = Uint8List.fromList(utf8.encode(jsonString));

    // 2. Encrypt backup payload in memory using authenticated encryption (SEC-AUTH-02)
    final envelope = await encryptionService.encrypt(
      plainBytes: jsonBytes,
      passphrase: trimmedPassphrase,
    );
    final encryptedEnvelopeJson = envelope.serialize(pretty: true);
    final encryptedBytes = Uint8List.fromList(
      utf8.encode(encryptedEnvelopeJson),
    );

    // 3. Safely preserve local encrypted backup file atomically (no plaintext on disk)
    final localDir = await _getLocalBackupsDirectory();
    final fileNameBase =
        'backup_${package.manifest.devicePrefix}_${package.manifest.exportId.substring(0, 8)}_${package.manifest.exportedAt.millisecondsSinceEpoch}';
    final localFilePath = p.join(localDir.path, '$fileNameBase.cdeb.enc');
    final tempFilePath = p.join(localDir.path, '.$fileNameBase.cdeb.enc.tmp');
    final tempFile = File(tempFilePath);
    await tempFile.writeAsBytes(encryptedBytes, flush: true);
    await tempFile.rename(localFilePath);

    // 4. Attempt upload via authorized Google Drive adapter
    try {
      final isAuthorized = await _adapter.verifyAuthorization();
      if (!isAuthorized) {
        return GoogleDriveUploadResult.failure(
          errorMessage:
              'Google Drive is not authorized. Please connect provider first.',
          localBackupPath: localFilePath,
        );
      }

      final uploadedFile = await _adapter.uploadFile(
        fileName: '$fileNameBase.cdeb.enc',
        fileBytes: encryptedBytes,
        isEncrypted: true,
      );

      return GoogleDriveUploadResult.success(
        uploadedFile: uploadedFile,
        localBackupPath: localFilePath,
      );
    } catch (e) {
      // Cloud upload failed! The local backup file at `localFilePath` remains preserved.
      return GoogleDriveUploadResult.failure(
        errorMessage:
            'Cloud upload failed: $e. Local backup was preserved successfully.',
        localBackupPath: localFilePath,
      );
    }
  }

  /// Lists all backup snapshots currently residing in Google Drive.
  Future<List<GoogleDriveBackupFile>> listCloudBackups() async {
    return _adapter.listBackupFiles();
  }

  /// Downloads and decrypts an encrypted backup from Google Drive.
  ///
  /// Falls back to [legacyDefaultPassphrase] ONLY for decryption of legacy
  /// backups when no passphrase is provided or when decryption with the
  /// provided passphrase fails.
  Future<BackupPackage> downloadAndDecryptBackup(
    String fileId, {
    String? passphrase,
  }) async {
    final trimmed = passphrase?.trim();
    final bytes = await _adapter.downloadFile(fileId);
    final rawString = utf8.decode(bytes);

    // If it's an encrypted envelope, decrypt it
    if (rawString.contains('cdeb-encrypted-v1')) {
      final envelope = EncryptedBackupEnvelope.deserialize(rawString);
      Uint8List decryptedBytes;
      if (trimmed != null && trimmed.isNotEmpty) {
        try {
          decryptedBytes = await encryptionService.decrypt(
            envelope: envelope,
            passphrase: trimmed,
          );
        } catch (_) {
          // Legacy decrypt-only fallback
          decryptedBytes = await encryptionService.decrypt(
            envelope: envelope,
            passphrase: legacyDefaultPassphrase,
          );
        }
      } else {
        // Legacy decrypt-only fallback
        decryptedBytes = await encryptionService.decrypt(
          envelope: envelope,
          passphrase: legacyDefaultPassphrase,
        );
      }
      final decryptedJson = utf8.decode(decryptedBytes);
      return BackupPackage.fromJsonString(decryptedJson);
    } else {
      // Unencrypted backup JSON
      return BackupPackage.fromJsonString(rawString);
    }
  }
}
