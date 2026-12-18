import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/google_drive_models.dart';
import '../services/backup_encryption_service.dart';
import '../services/google_drive_backup_service.dart';
import 'backup_restore_providers.dart';

/// Controls visibility of the legacy Google Drive backup UI.
/// Disabled in production until OAuth configuration is ready; tests can
/// override this provider to exercise the UI with fake services.
final googleDriveBackupUiEnabledProvider = Provider<bool>((ref) => false);

export '../models/backup_encryption_models.dart';
export '../models/google_drive_models.dart';
export '../services/backup_encryption_service.dart';
export '../services/google_drive_adapter.dart';
export '../services/google_drive_backup_service.dart';

/// Controls visibility of the legacy Google Drive backup UI.
/// Disabled by default until OAuth configuration is ready; tests may override
/// this provider to exercise the UI with fake services.
final googleDriveBackupUiEnabledProvider = Provider<bool>((ref) => false);


/// Provider for [BackupEncryptionService].
final backupEncryptionServiceProvider = Provider<BackupEncryptionService>((
  ref,
) {
  return const BackupEncryptionService();
});

/// Provider for [GoogleDriveBackupService].
final googleDriveBackupServiceProvider = Provider<GoogleDriveBackupService>((
  ref,
) {
  final exportService = ref.watch(backupExportServiceProvider);
  final encryptionService = ref.watch(backupEncryptionServiceProvider);
  return GoogleDriveBackupService(
    exportService: exportService,
    encryptionService: encryptionService,
  );
});

/// Controller managing the live Google Drive connection and authorization status.
class GoogleDriveConnectionNotifier
    extends AsyncNotifier<GoogleDriveConnectionStatus> {
  @override
  FutureOr<GoogleDriveConnectionStatus> build() async {
    final service = ref.watch(googleDriveBackupServiceProvider);
    return service.getConnectionStatus();
  }

  /// Authorizes Google Drive with a verified local desktop folder.
  Future<bool> connectDesktopFolder(String folderPath) async {
    state = const AsyncLoading();
    try {
      final service = ref.read(googleDriveBackupServiceProvider);
      final success = await service.authorizeDesktopFolder(folderPath);
      final status = success
          ? GoogleDriveConnectionStatus.connected
          : GoogleDriveConnectionStatus.error;
      state = AsyncData(status);
      ref.invalidate(googleDriveBackupsListProvider);
      return success;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  /// Authorizes Google Drive direct cloud REST API credentials (CT-085).
  Future<bool> connectOAuth({
    required String accessToken,
    String? refreshToken,
    DateTime? expiry,
    String? clientId,
    String? clientSecret,
  }) async {
    state = const AsyncLoading();
    try {
      final service = ref.read(googleDriveBackupServiceProvider);
      final success = await service.authorizeOAuth(
        accessToken: accessToken,
        refreshToken: refreshToken,
        expiry: expiry,
        clientId: clientId,
        clientSecret: clientSecret,
      );
      final status = success
          ? GoogleDriveConnectionStatus.connected
          : GoogleDriveConnectionStatus.error;
      state = AsyncData(status);
      ref.invalidate(googleDriveBackupsListProvider);
      return success;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  /// Disconnects and revokes authorization.
  Future<void> disconnect() async {
    state = const AsyncLoading();
    try {
      final service = ref.read(googleDriveBackupServiceProvider);
      await service.disconnect();
      state = const AsyncData(GoogleDriveConnectionStatus.disconnected);
      ref.invalidate(googleDriveBackupsListProvider);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  /// Refreshes authorization state.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final service = ref.read(googleDriveBackupServiceProvider);
      return service.getConnectionStatus();
    });
  }
}

final googleDriveConnectionStateProvider =
    AsyncNotifierProvider<
      GoogleDriveConnectionNotifier,
      GoogleDriveConnectionStatus
    >(GoogleDriveConnectionNotifier.new);

/// Provider listing all backup files residing in Google Drive.
final googleDriveBackupsListProvider =
    FutureProvider<List<GoogleDriveBackupFile>>((ref) async {
      final status = ref.watch(googleDriveConnectionStateProvider).valueOrNull;
      if (status != GoogleDriveConnectionStatus.connected) {
        return const [];
      }
      final service = ref.watch(googleDriveBackupServiceProvider);
      return service.listCloudBackups();
    });

/// Controller managing upload execution to Google Drive.
class GoogleDriveUploadNotifier
    extends AsyncNotifier<GoogleDriveUploadResult?> {
  @override
  FutureOr<GoogleDriveUploadResult?> build() => null;

  /// Creates a local backup, encrypts it, and uploads to Google Drive.
  Future<GoogleDriveUploadResult> triggerUpload({String? passphrase}) async {
    state = const AsyncLoading();
    try {
      final service = ref.read(googleDriveBackupServiceProvider);
      final result = await service.createAndUploadBackup(
        passphrase: passphrase,
      );
      state = AsyncData(result);
      if (result.isSuccess) {
        ref.invalidate(googleDriveBackupsListProvider);
      }
      return result;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }

  void reset() {
    state = const AsyncData(null);
  }
}

final googleDriveUploadStateProvider =
    AsyncNotifierProvider<GoogleDriveUploadNotifier, GoogleDriveUploadResult?>(
      GoogleDriveUploadNotifier.new,
    );
