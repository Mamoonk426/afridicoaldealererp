import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:afridicoaldealererp/features/backup_restore/models/backup_encryption_models.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_manifest.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_package.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_payload.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_validation_result.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_encryption_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_export_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_validation_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/desktop_folder_backup_config_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/desktop_folder_backup_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/google_drive_adapter.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/google_drive_backup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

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
  _FakeBackupExportService({this.delay = Duration.zero});

  final Duration delay;

  @override
  Future<BackupPackage> createBackupPackage({
    String appVersion = '1.0.0',
  }) async {
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    final payload = BackupPayload.fromJson(const {});
    final manifest = BackupManifest(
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
    );
    return BackupPackage(manifest: manifest, payload: payload);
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
  late BackupEncryptionService encryptionService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cdeb_desktop_test_');
    store = _InMemoryKeyValueStore();
    configService = DesktopFolderBackupConfigService(store: store);
    encryptionService = const BackupEncryptionService(iterations: 1000);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    '24-hour rule: due when never run or >= 24h old, skipped when < 24h',
    () async {
      final now = DateTime.utc(2026, 12, 4, 12, 0, 0);
      final service = DesktopFolderBackupService(
        configService: configService,
        exportService: _FakeBackupExportService(),
        encryptionService: encryptionService,
        validationService: _FakeBackupValidationService(),
        nowProvider: () => now,
      );

      expect(
        service.shouldRunDailyBackup(
          const DesktopFolderBackupConfig(autoBackupEnabled: true),
        ),
        isTrue,
      );

      expect(
        service.shouldRunDailyBackup(
          DesktopFolderBackupConfig(
            autoBackupEnabled: true,
            lastSuccessAt: now.subtract(const Duration(hours: 23)),
          ),
        ),
        isFalse,
      );

      expect(
        service.shouldRunDailyBackup(
          DesktopFolderBackupConfig(
            autoBackupEnabled: true,
            lastSuccessAt: now.subtract(const Duration(hours: 24)),
          ),
        ),
        isTrue,
      );
    },
  );

  test('in-flight guard prevents two concurrent backups', () async {
    await configService.setPassphrase('MyStrongPassphrase2026!');
    await configService.setFolderPath(tempDir.path);

    final service = DesktopFolderBackupService(
      configService: configService,
      exportService: _FakeBackupExportService(
        delay: const Duration(milliseconds: 150),
      ),
      encryptionService: encryptionService,
      validationService: _FakeBackupValidationService(),
    );

    final firstFuture = service.runBackup();
    final secondResult = await service.runBackup();

    expect(secondResult.skipped, isTrue);
    expect(secondResult.success, isFalse);

    final firstResult = await firstFuture;
    expect(firstResult.success, isTrue);
  });

  test(
    'atomic write & no plaintext file ever on disk + round-trip decrypt',
    () async {
      const passphrase = 'MyStrongPassphrase2026!';
      await configService.setPassphrase(passphrase);
      await configService.setFolderPath(tempDir.path);

      final service = DesktopFolderBackupService(
        configService: configService,
        exportService: _FakeBackupExportService(),
        encryptionService: encryptionService,
        validationService: _FakeBackupValidationService(),
      );

      final result = await service.runBackup();
      expect(result.success, isTrue);
      expect(result.filePath, isNotNull);

      final files = await tempDir
          .list()
          .where((e) => e is File)
          .cast<File>()
          .toList();
      expect(files.length, 1);
      expect(files.first.path, endsWith('.cdeb.enc'));
      expect(files.any((f) => f.path.endsWith('.json')), isFalse);
      expect(files.any((f) => f.path.endsWith('.tmp')), isFalse);

      // Round-trip decrypt with user passphrase
      final raw = await files.first.readAsString();
      final envelope = EncryptedBackupEnvelope.deserialize(raw);
      expect(envelope.iterations, 1000);
      final decryptedBytes = await encryptionService.decrypt(
        envelope: envelope,
        passphrase: passphrase,
      );
      final pkg = BackupPackage.fromJsonString(utf8.decode(decryptedBytes));
      expect(pkg.manifest.devicePrefix, 'WIN1');

      // Wrong passphrase throws BackupDecryptionException
      await expectLater(
        encryptionService.decrypt(
          envelope: envelope,
          passphrase: 'WrongPassphrase123!',
        ),
        throwsA(isA<BackupDecryptionException>()),
      );
    },
  );

  test(
    'retention keeps newest 30, protects newest 3, never touches foreign files',
    () async {
      final foreignFile = File(p.join(tempDir.path, 'notes.txt'));
      await foreignFile.writeAsString('keep me');

      for (var i = 0; i < 35; i++) {
        final ts = '20261201_${i.toString().padLeft(6, '0')}';
        final f = File(
          p.join(tempDir.path, 'CoalERP_backup_${ts}_WIN1.cdeb.enc'),
        );
        await f.writeAsString('enc-$i');
      }

      final service = DesktopFolderBackupService(
        configService: configService,
        exportService: _FakeBackupExportService(),
        encryptionService: encryptionService,
        validationService: _FakeBackupValidationService(),
      );

      final deleted = await service.applyRetentionPolicy(tempDir.path);
      expect(deleted, 5);
      expect(await foreignFile.exists(), isTrue);

      final remaining = await service.listBackupsInFolder(tempDir.path);
      expect(remaining.length, 30);
      // Newest 3 are definitely preserved
      expect(remaining.first.fileName, contains('000034'));
      expect(remaining[1].fileName, contains('000033'));
      expect(remaining[2].fileName, contains('000032'));
    },
  );

  test('folder unavailable state & status color thresholds', () async {
    final now = DateTime.utc(2026, 12, 4, 12, 0, 0);
    final service = DesktopFolderBackupService(
      configService: configService,
      exportService: _FakeBackupExportService(),
      encryptionService: encryptionService,
      validationService: _FakeBackupValidationService(),
      nowProvider: () => now,
    );

    final missingFolder = await service.validateFolder(
      p.join(tempDir.path, 'does_not_exist'),
    );
    expect(missingFolder.isValid, isFalse);

    expect(
      DesktopFolderBackupService.computeStatusLevel(
        DesktopFolderBackupConfig(lastSuccessAt: now),
        folderAvailable: false,
        now: now,
      ),
      BackupStatusLevel.red,
    );
    expect(
      DesktopFolderBackupService.computeStatusLevel(
        const DesktopFolderBackupConfig(lastSuccessAt: null),
        folderAvailable: true,
        now: now,
      ),
      BackupStatusLevel.red,
    );
    expect(
      DesktopFolderBackupService.computeStatusLevel(
        DesktopFolderBackupConfig(
          lastSuccessAt: now.subtract(const Duration(days: 2)),
        ),
        folderAvailable: true,
        now: now,
      ),
      BackupStatusLevel.green,
    );
    expect(
      DesktopFolderBackupService.computeStatusLevel(
        DesktopFolderBackupConfig(
          lastSuccessAt: now.subtract(const Duration(days: 5)),
        ),
        folderAvailable: true,
        now: now,
      ),
      BackupStatusLevel.amber,
    );
    expect(
      DesktopFolderBackupService.computeStatusLevel(
        DesktopFolderBackupConfig(
          lastSuccessAt: now.subtract(const Duration(days: 8)),
        ),
        folderAvailable: true,
        now: now,
      ),
      BackupStatusLevel.red,
    );
  });

  test('legacy default-passphrase backups still decrypt via GoogleDriveBackupService', () async {
    final pkg = await _FakeBackupExportService().createBackupPackage();
    final jsonBytes = Uint8List.fromList(utf8.encode(pkg.toFormattedJson()));
    final legacyEnvelope = await encryptionService.encrypt(
      plainBytes: jsonBytes,
      passphrase: GoogleDriveBackupService.legacyDefaultPassphrase,
    );
    final adapter = _SingleFileGoogleDriveAdapter(
      utf8.encode(legacyEnvelope.serialize()),
    );
    final gdriveService = GoogleDriveBackupService(
      adapter: adapter,
      exportService: _FakeBackupExportService(),
      encryptionService: encryptionService,
      localBackupsDirectory: tempDir,
    );

    final restored = await gdriveService.downloadAndDecryptBackup('file-1');
    expect(restored.manifest.devicePrefix, 'WIN1');
  });

  test(
    'retention applies per device and prunes legacy unknown group separately',
    () async {
      Future<void> writeBackups(String deviceSuffixOrEmpty, int count) async {
        for (var i = 0; i < count; i++) {
          final ts = '20261201_${i.toString().padLeft(6, '0')}';
          final device = deviceSuffixOrEmpty.isEmpty
              ? ''
              : '_$deviceSuffixOrEmpty';
          final f = File(
            p.join(tempDir.path, 'CoalERP_backup_$ts$device.cdeb.enc'),
          );
          await f.writeAsString('enc-$device-$i');
        }
      }

      await writeBackups('WIN1', 31);
      await writeBackups('WIN2', 31);
      await writeBackups('', 31); // legacy files without a device id

      final service = DesktopFolderBackupService(
        configService: configService,
        exportService: _FakeBackupExportService(),
        encryptionService: encryptionService,
        validationService: _FakeBackupValidationService(),
      );

      final deleted = await service.applyRetentionPolicy(tempDir.path);
      // One file removed from each of the three independent groups.
      expect(deleted, 3);

      final remaining = await service.listBackupsInFolder(tempDir.path);
      final byGroup = <String, int>{};
      for (final entry in remaining) {
        byGroup.update(entry.retentionGroup, (v) => v + 1, ifAbsent: () => 1);
      }
      expect(byGroup['WIN1'], 30);
      expect(byGroup['WIN2'], 30);
      expect(byGroup[DesktopFolderBackupService.unknownDeviceGroup], 30);
    },
  );

  test('stale temp files are removed and fresh ones kept', () async {
    final now = DateTime.utc(2026, 12, 4, 12, 0, 0);
    final oldTemp = File(
      p.join(tempDir.path, '.CoalERP_backup_20261204_100000_WIN1.cdeb.enc.tmp'),
    );
    await oldTemp.writeAsString('old');
    await oldTemp.setLastModified(now.subtract(const Duration(hours: 2)));

    final freshTemp = File(
      p.join(tempDir.path, '.CoalERP_backup_20261204_115900_WIN1.cdeb.enc.tmp'),
    );
    await freshTemp.writeAsString('fresh');
    await freshTemp.setLastModified(now.subtract(const Duration(minutes: 1)));

    final foreignTemp = File(p.join(tempDir.path, 'notes.tmp'));
    await foreignTemp.writeAsString('foreign');
    await foreignTemp.setLastModified(now.subtract(const Duration(hours: 2)));

    final service = DesktopFolderBackupService(
      configService: configService,
      exportService: _FakeBackupExportService(),
      encryptionService: encryptionService,
      validationService: _FakeBackupValidationService(),
      nowProvider: () => now,
    );

    final deleted = await service.cleanupStaleTempFiles(tempDir.path);

    expect(deleted, 1);
    expect(await oldTemp.exists(), isFalse);
    expect(await freshTemp.exists(), isTrue);
    expect(await foreignTemp.exists(), isTrue);
  });

  test('retention failure leaves verified backup marked successful', () async {
    const passphrase = 'MyStrongPassphrase2026!';
    await configService.setPassphrase(passphrase);
    await configService.setFolderPath(tempDir.path);
    final now = DateTime.utc(2026, 12, 4, 12, 0, 0);

    final service = _RetentionThrowingBackupService(
      configService: configService,
      exportService: _FakeBackupExportService(),
      encryptionService: encryptionService,
      validationService: _FakeBackupValidationService(),
      nowProvider: () => now,
    );

    final result = await service.runBackup();

    expect(result.success, isTrue);
    expect(result.filePath, isNotNull);
    expect(result.warningMessage, contains('retention'));
    expect(await File(result.filePath!).exists(), isTrue);

    final config = await configService.loadConfig();
    expect(config.lastSuccessAt, isNotNull);
    expect(config.lastWarning, contains('retention'));
    expect(config.lastError, isNull);
  });
}

class _RetentionThrowingBackupService extends DesktopFolderBackupService {
  _RetentionThrowingBackupService({
    required super.configService,
    required super.exportService,
    required super.encryptionService,
    required super.validationService,
    super.nowProvider,
  });

  @override
  Future<int> applyRetentionPolicy(
    String folderPath, {
    int maxFiles = DesktopFolderBackupService.retentionMaxFiles,
  }) async {
    throw FileSystemException('simulated retention failure', folderPath);
  }
}

class _SingleFileGoogleDriveAdapter implements GoogleDriveAdapter {
  _SingleFileGoogleDriveAdapter(this._bytes);
  final List<int> _bytes;

  @override
  Future<Uint8List> downloadFile(String fileId) async =>
      Uint8List.fromList(_bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
