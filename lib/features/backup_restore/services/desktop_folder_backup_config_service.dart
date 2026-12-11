import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction over secure key-value storage for testability.
abstract class SecureKeyValueStore {
  Future<String?> read({required String key});
  Future<void> write({required String key, required String? value});
  Future<void> delete({required String key});
}

/// Default implementation backed by [FlutterSecureStorage].
class FlutterSecureStorageKeyValueStore implements SecureKeyValueStore {
  FlutterSecureStorageKeyValueStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String? value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

/// Persisted configuration and status for desktop folder backups.
class DesktopFolderBackupConfig {
  const DesktopFolderBackupConfig({
    this.hasPassphrase = false,
    this.folderPath,
    this.autoBackupEnabled = true,
    this.lastSuccessAt,
    this.lastAttemptAt,
    this.lastError,
    this.lastWarning,
  });

  final bool hasPassphrase;
  final String? folderPath;
  final bool autoBackupEnabled;
  final DateTime? lastSuccessAt;
  final DateTime? lastAttemptAt;
  final String? lastError;

  /// Non-fatal warning (for example a retention/cleanup failure) recorded after
  /// a backup was verified successfully.
  final String? lastWarning;

  DesktopFolderBackupConfig copyWith({
    bool? hasPassphrase,
    String? folderPath,
    bool clearFolderPath = false,
    bool? autoBackupEnabled,
    DateTime? lastSuccessAt,
    bool clearLastSuccessAt = false,
    DateTime? lastAttemptAt,
    bool clearLastAttemptAt = false,
    String? lastError,
    bool clearLastError = false,
    String? lastWarning,
    bool clearLastWarning = false,
  }) {
    return DesktopFolderBackupConfig(
      hasPassphrase: hasPassphrase ?? this.hasPassphrase,
      folderPath: clearFolderPath ? null : (folderPath ?? this.folderPath),
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      lastSuccessAt: clearLastSuccessAt
          ? null
          : (lastSuccessAt ?? this.lastSuccessAt),
      lastAttemptAt: clearLastAttemptAt
          ? null
          : (lastAttemptAt ?? this.lastAttemptAt),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      lastWarning: clearLastWarning
          ? null
          : (lastWarning ?? this.lastWarning),
    );
  }
}

/// Manages secure storage of the backup passphrase, folder path, and status.
///
/// Security:
/// - Passphrase is stored only in [SecureKeyValueStore] (`flutter_secure_storage`)
///   and is NEVER logged.
/// - Minimum passphrase length is 10 characters.
class DesktopFolderBackupConfigService {
  DesktopFolderBackupConfigService({SecureKeyValueStore? store})
    : _store = store ?? FlutterSecureStorageKeyValueStore();

  final SecureKeyValueStore _store;

  static const int minPassphraseLength = 10;

  /// User-visible status recorded when automatic backup is due but the
  /// passphrase has not been configured.
  static const String notConfiguredMessage =
      'Backup not configured: set a backup passphrase (minimum '
      '$minPassphraseLength characters).';

  static const String _keyPassphrase = 'desktop_backup_passphrase';
  static const String _keyFolderPath = 'desktop_backup_folder_path';
  static const String _keyAutoEnabled = 'desktop_backup_auto_enabled';
  static const String _keyLastSuccessAt = 'desktop_backup_last_success_at';
  static const String _keyLastAttemptAt = 'desktop_backup_last_attempt_at';
  static const String _keyLastError = 'desktop_backup_last_error';
  static const String _keyLastWarning = 'desktop_backup_last_warning';

  Future<void> setPassphrase(String passphrase) async {
    final trimmed = passphrase.trim();
    if (trimmed.length < minPassphraseLength) {
      throw ArgumentError(
        'Backup passphrase must be at least $minPassphraseLength characters.',
      );
    }
    await _store.write(key: _keyPassphrase, value: trimmed);
  }

  Future<String?> getPassphrase() async {
    final value = await _store.read(key: _keyPassphrase);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value.trim();
  }

  Future<bool> hasPassphrase() async {
    final p = await getPassphrase();
    return p != null && p.length >= minPassphraseLength;
  }

  Future<void> clearPassphrase() => _store.delete(key: _keyPassphrase);

  Future<void> setFolderPath(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      await _store.delete(key: _keyFolderPath);
      return;
    }
    await _store.write(key: _keyFolderPath, value: trimmed);
  }

  Future<String?> getFolderPath() async {
    final value = await _store.read(key: _keyFolderPath);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value.trim();
  }

  Future<void> setAutoBackupEnabled(bool enabled) =>
      _store.write(key: _keyAutoEnabled, value: enabled ? 'true' : 'false');

  Future<bool> isAutoBackupEnabled() async {
    final value = await _store.read(key: _keyAutoEnabled);
    if (value == null) return true;
    return value == 'true';
  }

  Future<void> recordAttempt(DateTime at) =>
      _store.write(key: _keyLastAttemptAt, value: at.toUtc().toIso8601String());

  Future<void> recordSuccess(DateTime at) async {
    await _store.write(
      key: _keyLastSuccessAt,
      value: at.toUtc().toIso8601String(),
    );
    await _store.delete(key: _keyLastError);
    await _store.delete(key: _keyLastWarning);
  }

  Future<void> recordFailure(String error) =>
      _store.write(key: _keyLastError, value: error);

  /// Records a non-fatal warning without clearing the last-success timestamp.
  Future<void> recordWarning(String warning) =>
      _store.write(key: _keyLastWarning, value: warning);

  /// Records the visible "not configured" status used by the auto-backup
  /// trigger when a passphrase has not been set yet.
  Future<void> recordNotConfigured() => recordFailure(notConfiguredMessage);

  Future<DesktopFolderBackupConfig> loadConfig() async {
    final hasPass = await hasPassphrase();
    final folder = await getFolderPath();
    final autoEnabled = await isAutoBackupEnabled();
    final lastSuccessRaw = await _store.read(key: _keyLastSuccessAt);
    final lastAttemptRaw = await _store.read(key: _keyLastAttemptAt);
    final lastError = await _store.read(key: _keyLastError);
    final lastWarning = await _store.read(key: _keyLastWarning);

    return DesktopFolderBackupConfig(
      hasPassphrase: hasPass,
      folderPath: folder,
      autoBackupEnabled: autoEnabled,
      lastSuccessAt: lastSuccessRaw != null
          ? DateTime.tryParse(lastSuccessRaw)
          : null,
      lastAttemptAt: lastAttemptRaw != null
          ? DateTime.tryParse(lastAttemptRaw)
          : null,
      lastError: (lastError != null && lastError.isNotEmpty) ? lastError : null,
      lastWarning: (lastWarning != null && lastWarning.isNotEmpty)
          ? lastWarning
          : null,
    );
  }
}
