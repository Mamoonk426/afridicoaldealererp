import 'dart:io';

import 'package:afridicoaldealererp/features/backup_restore/models/backup_manifest.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_package.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_payload.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_validation_result.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_encryption_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_export_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_validation_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/desktop_auto_backup_coordinator.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/desktop_folder_backup_config_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/desktop_folder_backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryKeyValueStore implements SecureKeyValueStore {
  final Map<String, String> _data = {};

  @override
  Future<void> delete({required String key}) async => _data.remove(key);

  @override
  Future<String?> read({required String key}) async => _data[key];

  @override
  Future<void> write({required String key, required String? value}) async {
    if (value == null) {
      _data.remove(key);
    } else {
      _data[key] = value;
    }
  }
}

class _FakeBackupExportService implements BackupExportService {
  @override
  Future<BackupPackage> createBackupPackage({
    String appVersion = '1.0.0',
  }) async {
    return BackupPackage(
      manifest: BackupManifest(
        manifestVersion: 1,
        schemaVersion: 1,
        appVersion: appVersion,
        exportId: '12345678-1234-1234-1234-1234567890ab',
        exportedAt: DateTime.utc(2026, 12, 4, 10, 0, 0),
        dealerId: 'dealer-1',
        dealerBusinessName: 'Test Coal',
        deviceId: 'device-1',
        devicePrefix: 'WIN1',
        payloadChecksumSha256: 'dummy',
        entityCounts: const {},
      ),
      payload: BackupPayload.fromJson(const {}),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBackupValidationService implements BackupValidationService {
  @override
  BackupValidationResult validatePackage(
    BackupPackage package, {
    String? expectedDealerId,
    int maxSupportedSchemaVersion = 1,
  }) {
    return const BackupValidationResult(
      isValid: true,
      status: BackupValidationStatus.valid,
      issues: [],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory tempDir;
  late _InMemoryKeyValueStore store;
  late DesktopFolderBackupConfigService configService;
  late DateTime now;

  DesktopFolderBackupService buildService() {
    return DesktopFolderBackupService(
      configService: configService,
      exportService: _FakeBackupExportService(),
      encryptionService: const BackupEncryptionService(iterations: 1000),
      validationService: _FakeBackupValidationService(),
      nowProvider: () => now,
    );
  }

  DesktopAutoBackupCoordinator buildCoordinator({
    DesktopFolderBackupService? service,
    bool restoreInProgress = false,
  }) {
    return DesktopAutoBackupCoordinator(
      backupService: service ?? buildService(),
      configService: configService,
      isRestoreInProgress: () => restoreInProgress,
    );
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cdeb_auto_backup_test_');
    store = _InMemoryKeyValueStore();
    configService = DesktopFolderBackupConfigService(store: store);
    now = DateTime.utc(2026, 12, 4, 12, 0, 0);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'fires once when due and not again when already backed up today',
    () async {
      await configService.setPassphrase('MyStrongPassphrase2026!');
      await configService.setFolderPath(tempDir.path);

      final service = buildService();
      final coordinator = buildCoordinator(service: service);

      final first = await coordinator.runScheduledCheck();
      expect(first?.success, isTrue);

      final second = await coordinator.runScheduledCheck();
      expect(second, isNull);
      expect(await service.listBackupsInFolder(tempDir.path), hasLength(1));

      // Next day the coordinator runs again.
      now = now.add(const Duration(hours: 24));
      final third = await coordinator.runScheduledCheck();
      expect(third?.success, isTrue);
      expect(await service.listBackupsInFolder(tempDir.path), hasLength(2));
    },
  );

  test('does not run while a restore is in progress', () async {
    await configService.setPassphrase('MyStrongPassphrase2026!');
    await configService.setFolderPath(tempDir.path);

    final service = buildService();
    final coordinator = buildCoordinator(
      service: service,
      restoreInProgress: true,
    );

    final result = await coordinator.runScheduledCheck();

    expect(result, isNull);
    expect(await service.listBackupsInFolder(tempDir.path), isEmpty);
    final config = await configService.loadConfig();
    expect(config.lastAttemptAt, isNull);
  });

  test('respects autoBackupEnabled', () async {
    await configService.setPassphrase('MyStrongPassphrase2026!');
    await configService.setFolderPath(tempDir.path);
    await configService.setAutoBackupEnabled(false);

    final service = buildService();
    final coordinator = buildCoordinator(service: service);

    final result = await coordinator.runScheduledCheck();

    expect(result, isNull);
    expect(await service.listBackupsInFolder(tempDir.path), isEmpty);
  });

  test(
    'no passphrase records a visible not-configured status and never crashes',
    () async {
      await configService.setFolderPath(tempDir.path);

      final service = buildService();
      final coordinator = buildCoordinator(service: service);

      final result = await coordinator.runScheduledCheck();

      expect(result, isNotNull);
      expect(result!.success, isFalse);
      expect(
        result.errorMessage,
        DesktopFolderBackupConfigService.notConfiguredMessage,
      );
      expect(await service.listBackupsInFolder(tempDir.path), isEmpty);

      final config = await configService.loadConfig();
      expect(
        config.lastError,
        DesktopFolderBackupConfigService.notConfiguredMessage,
      );
      expect(config.lastSuccessAt, isNull);
    },
  );
}
