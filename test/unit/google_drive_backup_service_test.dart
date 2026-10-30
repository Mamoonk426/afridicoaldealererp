import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:afridicoaldealererp/core/identity/device_installation.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/google_drive_models.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_encryption_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_export_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/google_drive_adapter.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/google_drive_backup_service.dart';

/// Mock failing adapter to test cloud upload failure handling.
class FailingGoogleDriveAdapter implements GoogleDriveAdapter {
  @override
  GoogleDriveAuthType get authType => GoogleDriveAuthType.desktopFolder;

  @override
  Future<bool> verifyAuthorization() async => true;

  @override
  Future<GoogleDriveBackupFile> uploadFile({
    required String fileName,
    required Uint8List fileBytes,
    required bool isEncrypted,
  }) async {
    throw const FileSystemException(
      'Cloud disk quota exceeded or network pipe broken.',
    );
  }

  @override
  Future<List<GoogleDriveBackupFile>> listBackupFiles() async => [];

  @override
  Future<Uint8List> downloadFile(String fileId) async =>
      throw UnimplementedError();

  @override
  Future<void> revoke() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late UuidService uuidService;
  late DeviceEnrollmentService deviceEnrollmentService;
  late BackupExportService exportService;
  late BackupEncryptionService encryptionService;
  late GoogleDriveFolderAdapter folderAdapter;
  late GoogleDriveBackupService gdriveService;

  late Directory tempLocalDir;
  late Directory tempCloudDir;

  const testDealerId = '11111111-1111-4111-8111-111111111111';

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    uuidService = const UuidService();
    deviceEnrollmentService = DeviceEnrollmentService(
      database: db,
      uuidService: uuidService,
      defaultPlatform: DevicePlatform.desktop,
    );
    exportService = BackupExportService(
      database: db,
      uuidService: uuidService,
      deviceEnrollmentService: deviceEnrollmentService,
    );
    encryptionService = const BackupEncryptionService(iterations: 100);

    tempLocalDir = await Directory.systemTemp.createTemp(
      'afridi_local_backups_',
    );
    tempCloudDir = await Directory.systemTemp.createTemp(
      'afridi_gdrive_cloud_',
    );

    folderAdapter = GoogleDriveFolderAdapter();
    gdriveService = GoogleDriveBackupService(
      exportService: exportService,
      encryptionService: encryptionService,
      adapter: folderAdapter,
      storage: InMemoryKeyValueStorage(),
      localBackupsDirectory: tempLocalDir,
    );

    // Seed Dealer Profile
    await db
        .into(db.dealerProfiles)
        .insert(
          DealerProfilesCompanion.insert(
            id: testDealerId,
            businessName: 'Afridi Coal Traders',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
  });

  tearDown(() async {
    await db.close();
    if (await tempLocalDir.exists()) {
      await tempLocalDir.delete(recursive: true);
    }
    if (await tempCloudDir.exists()) {
      await tempCloudDir.delete(recursive: true);
    }
  });

  group('GoogleDriveBackupService (CT-085)', () {
    test(
      'ACCEPTANCE: No provider connected status until real auth exists',
      () async {
        // 1. Initial status MUST be disconnected
        final initialStatus = await gdriveService.getConnectionStatus();
        expect(initialStatus, equals(GoogleDriveConnectionStatus.disconnected));

        // 2. Authorizing with empty or non-existent path must fail and remain disconnected
        final badResult = await gdriveService.authorizeDesktopFolder(
          '/non_existent_folder_xyz_123',
        );
        expect(badResult, isFalse);
        expect(
          await gdriveService.getConnectionStatus(),
          equals(GoogleDriveConnectionStatus.disconnected),
        );

        // 3. Authorizing with real, existing directory succeeds and transitions to connected
        final goodResult = await gdriveService.authorizeDesktopFolder(
          tempCloudDir.path,
        );
        expect(goodResult, isTrue);
        expect(
          await gdriveService.getConnectionStatus(),
          equals(GoogleDriveConnectionStatus.connected),
        );
      },
    );

    test('ACCEPTANCE: Cloud upload failure strictly preserves local backup file intact', () async {
      // Configure failing adapter that simulates cloud failure
      gdriveService.setAdapter(FailingGoogleDriveAdapter());

      // Trigger upload
      final result = await gdriveService.createAndUploadBackup(
        passphrase: 'TestPassphrase-123',
      );

      // Verify cloud upload reported failure
      expect(result.isSuccess, isFalse);
      expect(
        result.errorMessage,
        contains('Cloud disk quota exceeded or network pipe broken'),
      );
      expect(result.localBackupPreservedPath, isNotNull);

      // Invariant Check: The local backup file MUST exist on disk and be readable
      final preservedFile = File(result.localBackupPreservedPath!);
      expect(await preservedFile.exists(), isTrue);

      final contents = await preservedFile.readAsString();
      expect(contents, contains('"manifest"'));
      expect(contents, contains('"payload"'));
      expect(contents, contains(testDealerId));
    });

    test('successful upload writes encrypted package to Google Drive and preserves local backup', () async {
      await gdriveService.authorizeDesktopFolder(tempCloudDir.path);

      final result = await gdriveService.createAndUploadBackup(
        passphrase: 'TestSecretKey-999',
      );

      expect(result.isSuccess, isTrue);
      expect(result.uploadedFile, isNotNull);
      expect(result.uploadedFile!.fileName, endsWith('.cdeb.enc'));
      expect(result.uploadedFile!.isEncrypted, isTrue);

      // Verify file exists in cloud directory and is encrypted
      final cloudFile = File(result.uploadedFile!.fileId);
      expect(await cloudFile.exists(), isTrue);

      final cloudRawContent = await cloudFile.readAsString();
      expect(cloudRawContent, contains('cdeb-encrypted-v1'));
      expect(cloudRawContent, contains('PBKDF2-HMAC-SHA256-CTR'));
      expect(cloudRawContent, contains('authTagHex'));

      // Verify local file also exists
      final localFile = File(result.localBackupPreservedPath!);
      expect(await localFile.exists(), isTrue);

      // Test downloading and decrypting remote file
      final restoredPackage = await gdriveService.downloadAndDecryptBackup(
        result.uploadedFile!.fileId,
        passphrase: 'TestSecretKey-999',
      );

      expect(restoredPackage.manifest.dealerId, equals(testDealerId));
      expect(
        restoredPackage.manifest.dealerBusinessName,
        equals('Afridi Coal Traders'),
      );
    });

    test('listCloudBackups enumerates files in authorized directory', () async {
      await gdriveService.authorizeDesktopFolder(tempCloudDir.path);

      await gdriveService.createAndUploadBackup(passphrase: 'Key-1');
      await gdriveService.createAndUploadBackup(passphrase: 'Key-2');

      final backups = await gdriveService.listCloudBackups();
      expect(backups.length, equals(2));
      expect(backups.every((b) => b.isEncrypted), isTrue);
    });

    test(
      'disconnect revokes authorization and resets status to disconnected',
      () async {
        await gdriveService.authorizeDesktopFolder(tempCloudDir.path);
        expect(
          await gdriveService.getConnectionStatus(),
          equals(GoogleDriveConnectionStatus.connected),
        );

        await gdriveService.disconnect();
        expect(
          await gdriveService.getConnectionStatus(),
          equals(GoogleDriveConnectionStatus.disconnected),
        );
      },
    );
  });
}
