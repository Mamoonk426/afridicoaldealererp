import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/backup_restore_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/google_drive_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/ui/backup_restore_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._profile);
  final DealerProfile _profile;

  @override
  Future<DealerProfile> build() async => _profile;
}

Future<void> _pumpUi(WidgetTester tester) async {
  // The backup screen may contain indeterminate progress indicators. Pump a
  // bounded number of frames instead of waiting for every animation to stop.
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  late AppDatabase db;
  late UuidService uuidService;
  late DeviceEnrollmentService deviceService;
  late BackupExportService exportService;
  late GoogleDriveBackupService gdriveService;
  late Directory tempCloudDir;
  late Directory tempLocalDir;

  const testDealerId = '11111111-1111-4111-8111-111111111111';

  final testProfile = DealerProfile(
    id: testDealerId,
    businessName: 'Afridi Coal Traders',
    currency: 'PKR',
    weightUnit: 'MT',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    uuidService = const UuidService();
    deviceService = DeviceEnrollmentService(
      database: db,
      uuidService: uuidService,
      defaultPlatform: DevicePlatform.desktop,
    );
    exportService = BackupExportService(
      database: db,
      uuidService: uuidService,
      deviceEnrollmentService: deviceService,
    );

    tempCloudDir = await Directory.systemTemp.createTemp(
      'widget_gdrive_cloud_',
    );
    tempLocalDir = await Directory.systemTemp.createTemp(
      'widget_local_backups_',
    );

    gdriveService = GoogleDriveBackupService(
      exportService: exportService,
      encryptionService: const BackupEncryptionService(iterations: 1000),
      adapter: GoogleDriveFolderAdapter(),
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
    if (await tempCloudDir.exists()) await tempCloudDir.delete(recursive: true);
    if (await tempLocalDir.exists()) await tempLocalDir.delete(recursive: true);
  });

  Widget buildTestApp({List<Override> overrides = const []}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        uuidServiceProvider.overrideWithValue(uuidService),
        deviceEnrollmentServiceProvider.overrideWithValue(deviceService),
        googleDriveBackupServiceProvider.overrideWithValue(gdriveService),
        googleDriveBackupUiEnabledProvider.overrideWithValue(true),
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(testProfile),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const BackupRestoreScreen(),
      ),
    );
  }

  group(
    'Google Drive Cloud Backup UI Tests (CT-085)',
    () {
      testWidgets(
        'ACCEPTANCE: displays DISCONNECTED status badge initially until real authorization',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(buildTestApp());
          await _pumpUi(tester);

          expect(find.text('Google Drive Cloud Backup'), findsOneWidget);
          expect(find.text('DISCONNECTED'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('connect_gdrive_button')),
            findsOneWidget,
          );

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(milliseconds: 100));
        },
      );

      testWidgets(
        'authorizing desktop folder transitions status to CONNECTED',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(buildTestApp());
          await _pumpUi(tester);

          // Tap Authorize Google Drive button
          await tester.tap(find.byKey(const ValueKey('connect_gdrive_button')));
          await _pumpUi(tester);

          // Enter real valid directory path into dialog
          expect(find.text('Connect Google Drive'), findsOneWidget);
          final input = find.byKey(const ValueKey('gdrive_folder_input'));
          await tester.enterText(input, tempCloudDir.path);
          await _pumpUi(tester);

          // Confirm
          await tester.tap(
            find.byKey(const ValueKey('confirm_connect_gdrive_button')),
          );
          await _pumpUi(tester);

          expect(find.text('CONNECTED'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('upload_to_gdrive_button')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('disconnect_gdrive_button')),
            findsOneWidget,
          );

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(milliseconds: 100));
        },
      );

      testWidgets(
        'shows success banner with remote file and preserved local path on upload',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            buildTestApp(
              overrides: [
                googleDriveConnectionStateProvider.overrideWith(
                  () => _FakeConnectedNotifier(
                    GoogleDriveConnectionStatus.connected,
                  ),
                ),
                googleDriveUploadStateProvider.overrideWith(
                  () => _FakeUploadNotifier(
                    GoogleDriveUploadResult.success(
                      uploadedFile: GoogleDriveBackupFile(
                        fileId: '/cloud/backup_DSK1_12345.cdeb.enc',
                        fileName: 'backup_DSK1_12345.cdeb.enc',
                        sizeBytes: 8192,
                        modifiedAt: DateTime.utc(2026, 1, 15),
                        isEncrypted: true,
                        source: GoogleDriveAuthType.desktopFolder,
                      ),
                      localBackupPath: '/local/AfridiCoalBackups/backup_DSK1_12345.cdeb.json',
                    ),
                  ),
                ),
              ],
            ),
          );
          await _pumpUi(tester);

          expect(
            find.text('Backup Encrypted & Uploaded Successfully'),
            findsOneWidget,
          );
          expect(
            find.textContaining('Remote File: backup_DSK1_12345.cdeb.enc'),
            findsOneWidget,
          );
          expect(
            find.textContaining(
              'Local Preserved Copy: /local/AfridiCoalBackups/',
            ),
            findsOneWidget,
          );

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(milliseconds: 100));
        },
      );

      testWidgets(
        'ACCEPTANCE: shows failure banner and confirms local backup was preserved',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            buildTestApp(
              overrides: [
                googleDriveConnectionStateProvider.overrideWith(
                  () => _FakeConnectedNotifier(
                    GoogleDriveConnectionStatus.connected,
                  ),
                ),
                googleDriveUploadStateProvider.overrideWith(
                  () => _FakeUploadNotifier(
                    GoogleDriveUploadResult.failure(
                      errorMessage: 'Network pipe closed unexpectedly during Google Drive upload.',
                      localBackupPath: '/local/AfridiCoalBackups/backup_DSK1_safe_copy.cdeb.json',
                    ),
                  ),
                ),
              ],
            ),
          );
          await _pumpUi(tester);

          expect(
            find.text('Cloud Upload Failed — Local Backup Safely Preserved'),
            findsOneWidget,
          );
          expect(
            find.textContaining('Network pipe closed unexpectedly'),
            findsOneWidget,
          );
          expect(
            find.textContaining(
              'Local Preserved Copy: /local/AfridiCoalBackups/backup_DSK1_safe_copy.cdeb.json',
            ),
            findsOneWidget,
          );

          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(milliseconds: 100));
        },
      );
    },
  );
}

class _FakeConnectedNotifier extends GoogleDriveConnectionNotifier {
  _FakeConnectedNotifier(this._status);
  final GoogleDriveConnectionStatus _status;

  @override
  Future<GoogleDriveConnectionStatus> build() async => _status;
}

class _FakeUploadNotifier extends GoogleDriveUploadNotifier {
  _FakeUploadNotifier(this._result);
  final GoogleDriveUploadResult? _result;

  @override
  GoogleDriveUploadResult? build() => _result;
}
