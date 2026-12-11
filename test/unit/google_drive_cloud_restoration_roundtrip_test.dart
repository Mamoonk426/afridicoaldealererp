import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:afridicoaldealererp/core/identity/device_installation.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/google_drive_models.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_encryption_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_export_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_validation_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/database_restore_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/google_drive_adapter.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/google_drive_backup_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/restore_reconciliation_service.dart';

class RemoteCloudStorageMock implements GoogleDriveTransport {
  final Map<String, Uint8List> remoteBlobs = {};
  int uploadCount = 0;
  int downloadCount = 0;

  @override
  Future<GoogleDriveTransportResponse> send(
    GoogleDriveTransportRequest request,
  ) async {
    final path = request.uri.path;

    if (path.contains('/about')) {
      return GoogleDriveTransportResponse(
        statusCode: 200,
        bodyBytes: Uint8List.fromList(
          utf8.encode('{"user":{"emailAddress":"dealer@afridicoal.com"}}'),
        ),
      );
    } else if (path.contains('/upload/drive/v3/files')) {
      uploadCount++;
      final fileId = 'gdrive-file-${DateTime.now().millisecondsSinceEpoch}';
      // Store the uploaded body
      if (request.bodyBytes != null) {
        remoteBlobs[fileId] = request.bodyBytes!;
      }

      final responseJson = jsonEncode({
        'id': fileId,
        'name': 'afridi_backup.cdeb.enc',
        'size': request.bodyBytes?.length.toString() ?? '100',
        'modifiedTime': DateTime.now().toUtc().toIso8601String(),
      });

      return GoogleDriveTransportResponse(
        statusCode: 200,
        bodyBytes: Uint8List.fromList(utf8.encode(responseJson)),
      );
    } else if (path.contains('/files/') &&
        request.uri.queryParameters['alt'] == 'media') {
      downloadCount++;
      final segments = request.uri.pathSegments;
      final fileId = segments.last;
      final data = remoteBlobs[fileId];

      if (data != null) {
        // Extract raw payload from multipart body
        final str = utf8.decode(data);
        const boundary = '-------AfridiCoalBackupBoundary';
        const marker = 'Content-Type: application/octet-stream\r\n\r\n';
        final startIdx = str.indexOf(marker);
        if (startIdx != -1) {
          final afterMarker = str.substring(startIdx + marker.length);
          final endIdx = afterMarker.indexOf('\r\n--$boundary');
          final payload = endIdx != -1
              ? afterMarker.substring(0, endIdx)
              : afterMarker;
          return GoogleDriveTransportResponse(
            statusCode: 200,
            bodyBytes: Uint8List.fromList(utf8.encode(payload.trim())),
          );
        }

        return GoogleDriveTransportResponse(statusCode: 200, bodyBytes: data);
      }

      return GoogleDriveTransportResponse(
        statusCode: 404,
        bodyBytes: Uint8List(0),
      );
    }

    return GoogleDriveTransportResponse(
      statusCode: 404,
      bodyBytes: Uint8List(0),
    );
  }
}

void main() {
  setUpAll(() {
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Google Drive Cloud Backup and Remote Restoration Roundtrip (CT-085 & CT-086)', () {
    late AppDatabase primaryDb;
    late AppDatabase targetRestoreDb;
    late UuidService uuidService;
    late DeviceEnrollmentService enrollmentService;
    late BackupExportService exportService;
    late BackupEncryptionService encryptionService;
    late Directory tempLocalDir;
    late Directory tempSafetyDir;

    const dealerId = '11111111-1111-4111-8111-111111111111';

    setUp(() async {
      primaryDb = AppDatabase.forTesting(NativeDatabase.memory());
      targetRestoreDb = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      enrollmentService = DeviceEnrollmentService(
        database: primaryDb,
        uuidService: uuidService,
        defaultPlatform: DevicePlatform.desktop,
      );
      exportService = BackupExportService(
        database: primaryDb,
        uuidService: uuidService,
        deviceEnrollmentService: enrollmentService,
      );
      encryptionService = const BackupEncryptionService(iterations: 1000);

      tempLocalDir = await Directory.systemTemp.createTemp(
        'gdrive_roundtrip_local_',
      );
      tempSafetyDir = await Directory.systemTemp.createTemp(
        'gdrive_safety_backup_',
      );

      // Seed primary database
      await primaryDb
          .into(primaryDb.dealerProfiles)
          .insert(
            DealerProfilesCompanion.insert(
              id: dealerId,
              businessName: 'Afridi Coal Traders Quetta',
              contactPhone: const drift.Value('03001234567'),
              currency: const drift.Value('PKR'),
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      await primaryDb
          .into(primaryDb.parties)
          .insert(
            PartiesCompanion.insert(
              id: 'party-miner-1',
              dealerId: dealerId,
              name: 'Duki Coal Mines Ltd',
              normalizedName: 'duki coal mines ltd',
              isSupplier: const drift.Value(true),
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      await primaryDb
          .into(primaryDb.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: 'acc-hbl-1',
              dealerId: dealerId,
              accountType: 'BANK',
              accountLabel: 'HBL Quetta Branch',
              bankName: const drift.Value('Habib Bank Limited'),
              accountNumber: const drift.Value('1234567890'),
              createdAt: DateTime.now(),
            ),
          );

      await primaryDb
          .into(primaryDb.deals)
          .insert(
            DealsCompanion.insert(
              id: 'deal-001',
              dealerId: dealerId,
              dealNumber: 'D-KHI-0001',
              devicePrefix: 'KHI',
              localSequence: 1,
              status: 'active',
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );
    });

    tearDown(() async {
      await primaryDb.close();
      await targetRestoreDb.close();
      if (tempLocalDir.existsSync()) tempLocalDir.deleteSync(recursive: true);
      if (tempSafetyDir.existsSync()) tempSafetyDir.deleteSync(recursive: true);
    });

    test('Cloud Backup -> REST Upload -> Download & Decrypt -> Full Atomic Restoration Round-trip', () async {
      final mockTransport = RemoteCloudStorageMock();
      final storage = InMemoryKeyValueStorage();
      final restAdapter = GoogleDriveRestAdapter(
        storage: storage,
        transport: mockTransport,
      );

      await restAdapter.setOAuthTokens(
        accessToken: 'ya29.auth-valid-token',
        expiry: DateTime.now().add(const Duration(hours: 2)),
      );

      final gdriveService = GoogleDriveBackupService(
        exportService: exportService,
        encryptionService: encryptionService,
        adapter: restAdapter,
        storage: storage,
        localBackupsDirectory: tempLocalDir,
      );

      // 1. Verify live authorization
      final status = await gdriveService.getConnectionStatus();
      expect(status, equals(GoogleDriveConnectionStatus.connected));

      // 2. Create point-in-time backup, encrypt, and upload via REST
      final uploadResult = await gdriveService.createAndUploadBackup(
        passphrase: 'VaultPassword-2026',
      );

      expect(uploadResult.isSuccess, isTrue);
      expect(uploadResult.uploadedFile, isNotNull);
      expect(uploadResult.localBackupPreservedPath, isNotNull);
      expect(File(uploadResult.localBackupPreservedPath!).existsSync(), isTrue);
      expect(mockTransport.uploadCount, equals(1));

      final uploadedCloudFile = uploadResult.uploadedFile!;
      expect(uploadedCloudFile.source, equals(GoogleDriveAuthType.oauthRest));

      // 3. Download and decrypt from remote cloud mock
      final restoredPackage = await gdriveService.downloadAndDecryptBackup(
        uploadedCloudFile.fileId,
        passphrase: 'VaultPassword-2026',
      );

      expect(restoredPackage.manifest.dealerId, equals(dealerId));
      expect(restoredPackage.payload.parties.length, equals(1));
      expect(restoredPackage.payload.bankAccounts.length, equals(1));
      expect(restoredPackage.payload.deals.length, equals(1));

      // 4. Safely restore into clean target database using DatabaseRestoreService
      final targetExport = BackupExportService(
        database: targetRestoreDb,
        uuidService: uuidService,
        deviceEnrollmentService: DeviceEnrollmentService(
          database: targetRestoreDb,
          uuidService: uuidService,
          defaultPlatform: DevicePlatform.desktop,
        ),
      );

      final restoreService = DatabaseRestoreService(
        database: targetRestoreDb,
        validationService: const BackupValidationService(),
        exportService: targetExport,
        safetyBackupDirectory: tempSafetyDir,
        reconciliationService: RestoreReconciliationService(
          database: targetRestoreDb,
          uuidService: uuidService,
        ),
      );

      // Calculate impact preview
      final impact = await restoreService.calculateImpact(
        package: restoredPackage,
        currentDealerId: dealerId,
      );
      expect(impact.currentDealerId, equals(dealerId));

      // Execute atomic database restoration
      final execResult = await restoreService.executeRestore(
        package: restoredPackage,
        currentDealerId: dealerId,
        userConfirmed: true,
        allowSafetyBackupFailure: true,
      );

      expect(execResult.isSuccess, isTrue);

      // 5. Verify target database now contains all data identical to source
      final restoredParties = await targetRestoreDb
          .select(targetRestoreDb.parties)
          .get();
      expect(restoredParties.length, equals(1));
      expect(restoredParties.first.name, equals('Duki Coal Mines Ltd'));

      final restoredAccounts = await targetRestoreDb
          .select(targetRestoreDb.bankAccounts)
          .get();
      expect(restoredAccounts.length, equals(1));
      expect(restoredAccounts.first.accountLabel, equals('HBL Quetta Branch'));

      final restoredDeals = await targetRestoreDb
          .select(targetRestoreDb.deals)
          .get();
      expect(restoredDeals.length, equals(1));
      expect(restoredDeals.first.dealNumber, equals('D-KHI-0001'));
    });
  });
}
