import 'dart:io';

import 'package:drift/drift.dart' as drift show Value, driftRuntimeOptions;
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
import 'package:afridicoaldealererp/features/backup_restore/providers/desktop_folder_backup_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/google_drive_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/postgres_backup_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/desktop_folder_backup_config_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/desktop_folder_backup_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/postgres_backup_storage_adapter.dart';
import 'package:afridicoaldealererp/features/backup_restore/ui/backup_restore_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._profile);
  final DealerProfile _profile;

  @override
  Future<DealerProfile> build() async => _profile;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late UuidService uuidService;
  late DeviceEnrollmentService deviceService;
  late BackupExportService exportService;
  late GoogleDriveBackupService gdriveService;
  late InMemoryPostgresBackupStorageAdapter postgresStorage;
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

    tempLocalDir = await Directory.systemTemp.createTemp(
      'widget_postgres_local_',
    );

    gdriveService = GoogleDriveBackupService(
      exportService: exportService,
      encryptionService: const BackupEncryptionService(iterations: 1000),
      adapter: GoogleDriveFolderAdapter(),
      storage: InMemoryKeyValueStorage(),
      localBackupsDirectory: tempLocalDir,
    );

    postgresStorage = InMemoryPostgresBackupStorageAdapter();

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
            id: 'dev_1',
            deviceUuid: '33333333-3333-4333-8333-333333333333',
            devicePrefix: 'DSK1',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        );

    // 3. Seed Master Data (Party)
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: 'party_1',
            dealerId: testDealerId,
            name: 'Baloch Mining Pit',
            normalizedName: 'baloch mining pit',
            phone: const drift.Value('03001234567'),
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );

    // 4. Seed Balanced Journal Entries
    await db
        .into(db.journalEntries)
        .insert(
          JournalEntriesCompanion.insert(
            id: 'je_1',
            operationId: 'op_1',
            accountingDate: '2026-02-01',
            memo: const drift.Value('Balanced opening voucher'),
            createdAt: DateTime.utc(2026, 2, 1),
          ),
        );

    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: 'jl_1',
            entryId: 'je_1',
            accountType: 'asset',
            debitPaisa: const drift.Value(10000000),
            creditPaisa: const drift.Value(0),
          ),
        );

    await db
        .into(db.journalLines)
        .insert(
          JournalLinesCompanion.insert(
            id: 'jl_2',
            entryId: 'je_1',
            accountType: 'liability',
            debitPaisa: const drift.Value(0),
            creditPaisa: const drift.Value(10000000),
          ),
        );
  });

  tearDown(() async {
    await db.close();
    if (await tempLocalDir.exists()) await tempLocalDir.delete(recursive: true);
  });

  Widget buildTestApp({List<Override> overrides = const []}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        uuidServiceProvider.overrideWithValue(uuidService),
        deviceEnrollmentServiceProvider.overrideWithValue(deviceService),
        googleDriveBackupServiceProvider.overrideWithValue(gdriveService),
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(testProfile),
        ),
        postgresBackupStorageAdapterProvider.overrideWithValue(postgresStorage),
        desktopBackupStatusProvider.overrideWith(
          (ref) => Future.value(
            const DesktopBackupStatusSnapshot(
              config: DesktopFolderBackupConfig(),
              folderAvailable: false,
              level: BackupStatusLevel.red,
            ),
          ),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const BackupRestoreScreen(),
      ),
    );
  }

  group('PostgreSQL Remote Snapshot & Isolated Restore UI Tests (CT-086)', () {
    testWidgets(
      'renders Card 3 with policy banner and empty snapshots list initially',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Verify Card 3 header and policy
        expect(find.text('Cloud Backup'), findsOneWidget);
        expect(find.text('Sync is not a backup'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('create_postgres_snapshot_button')),
          findsOneWidget,
        );

        // Verify empty list banner
        expect(
          find.byKey(const ValueKey('empty_remote_snapshots_banner')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'tapping Create Remote Snapshot generates snapshot and updates list',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Tap create snapshot button
        await tester.tap(
          find.byKey(const ValueKey('create_postgres_snapshot_button')),
        );
        await tester.pumpAndSettle();

        // Verify SnackBar appears
        expect(
          find.textContaining('Independent remote snapshot created'),
          findsOneWidget,
        );

        // Verify empty banner is gone and snapshot tile appears
        expect(
          find.byKey(const ValueKey('empty_remote_snapshots_banner')),
          findsNothing,
        );
        expect(find.text('GL Balanced'), findsOneWidget);
        expect(find.text('MANUAL'), findsOneWidget);
        expect(find.text('Test Isolated Restore'), findsOneWidget);
      },
    );

    testWidgets(
      'ACCEPTANCE: tapping Test Isolated Restore runs sandbox restore and verifies GL balance',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // First create a snapshot
        await tester.tap(
          find.byKey(const ValueKey('create_postgres_snapshot_button')),
        );
        await tester.pumpAndSettle();

        // Tap Test Isolated Restore
        final testRestoreBtn = find.text('Test Isolated Restore');
        expect(testRestoreBtn, findsOneWidget);
        await tester.tap(testRestoreBtn);
        await tester.pumpAndSettle();

        // Verify isolated sandbox result banner rendered in Card 3
        expect(
          find.byKey(const ValueKey('isolated_restore_result_banner')),
          findsOneWidget,
        );
        expect(find.text('Test Restore: Verified'), findsOneWidget);
        expect(find.text('Current records unchanged'), findsOneWidget);
        expect(find.text('isolated_sqlite_sandbox'), findsNothing);
        expect(find.text('100% Balanced'), findsOneWidget);
      },
    );
  });
}
