import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' as drift show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/backup_restore_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/google_drive_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/postgres_backup_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/restore_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/database_restore_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/postgres_backup_storage_adapter.dart';
import 'package:afridicoaldealererp/features/backup_restore/ui/backup_restore_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._profile);
  final DealerProfile _profile;

  @override
  FutureOr<DealerProfile> build() => _profile;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    FlutterSecureStorage.setMockInitialValues({});
  });

  late AppDatabase db;
  late UuidService uuidService;
  late DeviceEnrollmentService deviceService;
  late BackupExportService exportService;
  late GoogleDriveBackupService gdriveService;
  late InMemoryPostgresBackupStorageAdapter postgresStorage;
  late DatabaseRestoreService restoreService;
  late Directory tempLocalDir;

  const testDealerId = '11111111-1111-4111-8111-111111111111';
  const foreignDealerId = '88888888-8888-4888-8888-888888888888';

  final testProfile = DealerProfile(
    id: testDealerId,
    businessName: 'Afridi Coal Traders',
    currency: 'PKR',
    weightUnit: 'MT',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  final testDevice = DeviceInstallation(
    id: DeviceId('33333333-3333-4333-8333-333333333333'),
    deviceUuid: '22222222-2222-4222-8222-222222222222',
    devicePrefix: 'DSK1',
    nextDealSeq: 5,
    isActive: true,
    platform: DevicePlatform.desktop,
    createdAt: DateTime.utc(2026, 1, 1),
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

    tempLocalDir = await Directory.systemTemp.createTemp('ct087_widget_');

    gdriveService = GoogleDriveBackupService(
      exportService: exportService,
      encryptionService: const BackupEncryptionService(iterations: 1000),
      adapter: GoogleDriveFolderAdapter(),
      storage: InMemoryKeyValueStorage(),
      localBackupsDirectory: tempLocalDir,
    );

    postgresStorage = InMemoryPostgresBackupStorageAdapter();

    restoreService = DatabaseRestoreService(
      database: db,
      validationService: const BackupValidationService(),
      exportService: exportService,
      safetyBackupDirectory: tempLocalDir,
    );

    // 1. Seed Dealer Profile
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

    // 2. Seed Device
    await db
        .into(db.devices)
        .insert(
          DevicesCompanion.insert(
            id: '33333333-3333-4333-8333-333333333333',
            deviceUuid: '22222222-2222-4222-8222-222222222222',
            devicePrefix: 'DSK1',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        );

    // 3. Seed Initial Party
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: 'party_orig',
            dealerId: testDealerId,
            name: 'Original Pit 1',
            normalizedName: 'original pit 1',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );

    // 4. Initial Balanced Ledger
    await db
        .into(db.journalEntries)
        .insert(
          JournalEntriesCompanion.insert(
            id: 'je_orig',
            operationId: 'op_orig',
            accountingDate: '2026-01-01',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        );

    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: 'jl_orig_1',
            entryId: 'je_orig',
            accountType: 'asset',
            debitPaisa: const drift.Value(5000000),
            creditPaisa: const drift.Value(0),
          ),
        );

    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: 'jl_orig_2',
            entryId: 'je_orig',
            accountType: 'liability',
            debitPaisa: const drift.Value(0),
            creditPaisa: const drift.Value(5000000),
          ),
        );
  });

  tearDown(() async {
    await db.close();
    if (await tempLocalDir.exists()) await tempLocalDir.delete(recursive: true);
  });

  BackupPackage createTestPackage({
    String dealerId = testDealerId,
    String partyName = 'Restored Supplier Pit',
  }) {
    final payload = BackupPayload(
      dealerProfile: {'id': dealerId, 'businessName': 'Afridi Coal Traders'},
      parties: [
        {
          'id': 'party_restored_1',
          'dealerId': dealerId,
          'name': partyName,
          'normalizedName': partyName.toLowerCase(),
          'createdAt': '2026-01-10T00:00:00.000Z',
          'updatedAt': '2026-01-10T00:00:00.000Z',
        },
      ],
      journalEntries: [
        {
          'id': 'je_r_1',
          'operationId': 'op_r_1',
          'accountingDate': '2026-01-10',
          'createdAt': '2026-01-10T00:00:00.000Z',
        },
      ],
      journalLines: [
        {
          'id': 'jl_r_1',
          'entryId': 'je_r_1',
          'accountType': 'asset',
          'debitPaisa': 20000000,
          'creditPaisa': 0,
        },
        {
          'id': 'jl_r_2',
          'entryId': 'je_r_1',
          'accountType': 'liability',
          'debitPaisa': 0,
          'creditPaisa': 20000000,
        },
      ],
    );

    final checksum = BackupPackage.calculatePayloadChecksum(payload);
    final manifest = BackupManifest(
      manifestVersion: 1,
      schemaVersion: 1,
      exportId: '77777777-7777-4777-8777-777777777777',
      exportedAt: DateTime.utc(2026, 1, 15, 10, 0, 0),
      dealerId: dealerId,
      dealerBusinessName: 'Afridi Coal Traders',
      deviceId: '22222222-2222-4222-8222-222222222222',
      devicePrefix: 'DSK1',
      appVersion: '1.0.0+1',
      entityCounts: payload.getEntityCounts(),
      payloadChecksumSha256: checksum,
    ).withComputedChecksum();

    return BackupPackage(manifest: manifest, payload: payload);
  }

  Widget buildTestApp() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        uuidServiceProvider.overrideWithValue(uuidService),
        deviceEnrollmentServiceProvider.overrideWithValue(deviceService),
        googleDriveBackupServiceProvider.overrideWithValue(gdriveService),
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(testProfile),
        ),
        currentDeviceProvider.overrideWith((ref) => Future.value(testDevice)),
        postgresBackupStorageAdapterProvider.overrideWithValue(postgresStorage),
        databaseRestoreServiceProvider.overrideWithValue(restoreService),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const BackupRestoreScreen(),
      ),
    );
  }

  group('Screen 29 Restore Validation & Confirmation Workflow (CT-087)', () {
    testWidgets(
      'ACCEPTANCE: Entering/selecting file NEVER automatically restores (no auto-restore on select)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1800);
        tester.view.devicePixelRatio = 1.0;

        final package = createTestPackage();

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Enter backup JSON
        final inputFinder = find.byKey(const ValueKey('backup_json_input'));
        await tester.enterText(inputFinder, package.toFormattedJson());
        await tester.pumpAndSettle();

        // CRITICAL ACCEPTANCE: State remains completely original! No auto-restore on input/select!
        final parties = await db.select(db.parties).get();
        expect(parties.length, equals(1));
        expect(parties.first.name, equals('Original Pit 1'));
      },
    );

    testWidgets(
      'ACCEPTANCE: Corrupt/tampered package shows REJECTED status and hides restore button',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1800);
        tester.view.devicePixelRatio = 1.0;

        final package = createTestPackage();
        final tamperedJson = package.toFormattedJson().replaceAll(
          'Restored Supplier Pit',
          'Corrupted Supplier Pit',
        );

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Enter tampered JSON & validate
        final inputFinder = find.byKey(const ValueKey('backup_json_input'));
        await tester.enterText(inputFinder, tamperedJson);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('validate_backup_button')));
        await tester.pumpAndSettle();

        expect(find.text('BACKUP VALIDATION REJECTED'), findsOneWidget);
        // Restore button MUST NOT be present
        expect(
          find.byKey(const ValueKey('review_restore_impact_button')),
          findsNothing,
        );

        // Local state remains intact
        final parties = await db.select(db.parties).get();
        expect(parties.first.name, equals('Original Pit 1'));
      },
    );

    testWidgets(
      'ACCEPTANCE: Foreign dealer backup shows OWNER_MISMATCH and hides restore button',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1800);
        tester.view.devicePixelRatio = 1.0;

        final foreignPackage = createTestPackage(dealerId: foreignDealerId);

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Enter foreign dealer JSON & validate
        final inputFinder = find.byKey(const ValueKey('backup_json_input'));
        await tester.enterText(inputFinder, foreignPackage.toFormattedJson());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('validate_backup_button')));
        await tester.pumpAndSettle();

        expect(find.text('BACKUP VALIDATION REJECTED'), findsOneWidget);
        expect(
          find.textContaining('does not match active account'),
          findsOneWidget,
        );
        // Restore button MUST NOT be present
        expect(
          find.byKey(const ValueKey('review_restore_impact_button')),
          findsNothing,
        );

        // Local state remains intact
        final parties = await db.select(db.parties).get();
        expect(parties.first.name, equals('Original Pit 1'));
      },
    );

    testWidgets(
      'Valid backup opens impact dialog, confirms deliberate restore, and updates live database',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1800);
        tester.view.devicePixelRatio = 1.0;

        final package = createTestPackage(
          partyName: 'Newly Restored Pit Alpha',
        );

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Enter valid JSON & validate
        final inputFinder = find.byKey(const ValueKey('backup_json_input'));
        await tester.enterText(inputFinder, package.toFormattedJson());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('validate_backup_button')));
        await tester.pumpAndSettle();

        expect(find.text('VALID BACKUP PACKAGE'), findsOneWidget);

        // Review Impact button appears
        final reviewBtn = find.byKey(
          const ValueKey('review_restore_impact_button'),
        );
        expect(reviewBtn, findsOneWidget);

        // Tap Review Impact
        await tester.tap(reviewBtn);
        await tester.pumpAndSettle();

        // RestoreImpactDialog is now displayed
        expect(
          find.text('Database Restore Impact & Confirmation'),
          findsOneWidget,
        );

        // Confirm button is disabled
        final confirmBtnFinder = find.byKey(
          const ValueKey('confirm_restore_database_button'),
        );
        expect(
          tester.widget<ElevatedButton>(confirmBtnFinder).onPressed,
          isNull,
        );

        // Tap deliberate confirmation checkbox
        await tester.tap(
          find.byKey(const ValueKey('restore_confirmation_checkbox')),
        );
        await tester.pumpAndSettle();

        // Confirm button is enabled
        expect(
          tester.widget<ElevatedButton>(confirmBtnFinder).onPressed,
          isNotNull,
        );

        // Tap Confirm & Restore Database
        await tester.tap(confirmBtnFinder);
        await tester.pumpAndSettle();

        // Dialog is dismissed
        expect(
          find.text('Database Restore Impact & Confirmation'),
          findsNothing,
        );

        // Restored Success Banner is displayed
        expect(
          find.byKey(const ValueKey('database_restored_success_banner')),
          findsOneWidget,
        );
        expect(find.text('DATABASE RESTORED & VERIFIED'), findsOneWidget);

        // Live database was replaced with restored entity
        final parties = await db.select(db.parties).get();
        expect(parties.length, equals(1));
        expect(parties.first.name, equals('Newly Restored Pit Alpha'));
      },
    );
  });
}
