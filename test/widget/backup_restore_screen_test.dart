import 'package:drift/drift.dart' show driftRuntimeOptions;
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
import 'package:afridicoaldealererp/features/backup_restore/providers/postgres_backup_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/postgres_backup_storage_adapter.dart';
import 'package:afridicoaldealererp/features/backup_restore/ui/backup_restore_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/settings/ui/settings_screen.dart';

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._profile);
  final DealerProfile _profile;

  @override
  Future<DealerProfile> build() async => _profile;
}

BackupPackage createMockBackupPackage({
  String dealerId = '11111111-1111-4111-8111-111111111111',
  int schemaVersion = 1,
}) {
  final payload = BackupPayload(
    dealerProfile: {
      'id': dealerId,
      'businessName': 'Afridi Coal Traders',
      'currency': 'PKR',
      'weightUnit': 'MT',
    },
    parties: [
      {'id': 'party-1', 'dealerId': dealerId, 'name': 'Quetta Pit Mines'},
    ],
    journalLines: [
      {
        'id': 'jl-1',
        'entryId': 'je-1',
        'debitPaisa': 50000000,
        'creditPaisa': 0,
      },
      {
        'id': 'jl-2',
        'entryId': 'je-1',
        'debitPaisa': 0,
        'creditPaisa': 50000000,
      },
    ],
  );

  final checksum = BackupPackage.calculatePayloadChecksum(payload);
  final manifest = BackupManifest(
    manifestVersion: 1,
    schemaVersion: schemaVersion,
    exportId: '99999999-9999-4999-8999-999999999999',
    exportedAt: DateTime.utc(2026, 1, 15, 12, 0, 0),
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;
  late InMemoryPostgresBackupStorageAdapter postgresStorage;

  const testDealerId = '11111111-1111-4111-8111-111111111111';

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

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    postgresStorage = InMemoryPostgresBackupStorageAdapter();
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildTestApp({List<Override> overrides = const [], Widget? home}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        postgresBackupStorageAdapterProvider.overrideWithValue(postgresStorage),
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(testProfile),
        ),
        currentDeviceProvider.overrideWith((ref) => Future.value(testDevice)),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: home ?? const BackupRestoreScreen(),
      ),
    );
  }

  group('BackupRestoreScreen Widget Tests (CT-084 / CT-087 / Screen 29)', () {
    testWidgets(
      'fresh-install recovery mode offers restore without creating backups',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(
          buildTestApp(home: const BackupRestoreScreen(recoveryOnly: true)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('generate_backup_button')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('upload_to_gdrive_button')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('create_postgres_snapshot_button')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('validate_backup_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('connect_gdrive_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets('renders Screen 29 with export and validation sections', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      expect(find.text('Backup & Recovery Center'), findsOneWidget);
      expect(find.text('Local Data Export'), findsOneWidget);
      expect(find.text('Backup Validation & Inspection'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('generate_backup_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('validate_backup_button')),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets(
      'exporting backup renders summary, checksum pill, and balanced ledger badge',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;

        final mockPackage = createMockBackupPackage();

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Set export state directly
        final container = ProviderScope.containerOf(
          tester.element(find.byType(BackupRestoreScreen)),
        );
        container.read(backupExportStateProvider.notifier).state = AsyncData(
          mockPackage,
        );

        await tester.pumpAndSettle();

        expect(
          find.textContaining('Export Complete: 99999999'),
          findsOneWidget,
        );
        expect(find.text('Afridi Coal Traders'), findsWidgets);
        expect(find.text('v1'), findsOneWidget);
        expect(find.textContaining('Payload SHA-256:'), findsOneWidget);
        expect(find.textContaining('General Ledger Balanced:'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets(
      'validating valid package renders VALID status and invariant checklist',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1800);
        tester.view.devicePixelRatio = 1.0;

        final mockPackage = createMockBackupPackage();

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Enter valid JSON
        final input = find.byKey(const ValueKey('backup_json_input'));
        await tester.enterText(input, mockPackage.toFormattedJson());
        await tester.pumpAndSettle();

        // Tap validate
        final validateBtn = find.byKey(
          const ValueKey('validate_backup_button'),
        );
        await tester.tap(validateBtn);
        await tester.pumpAndSettle();

        expect(find.text('VALID BACKUP PACKAGE'), findsOneWidget);
        expect(
          find.text('Cryptographic SHA-256 Checksum Match'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Double-Entry Ledger Invariant (Debits == Credits:',
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets(
      'validating altered/tampered package renders REJECTED status and error detail',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1800);
        tester.view.devicePixelRatio = 1.0;

        final mockPackage = createMockBackupPackage();
        final tamperedJson = mockPackage.toFormattedJson().replaceAll(
          'Quetta Pit Mines',
          'Corrupted Pit Mines',
        );

        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        // Enter tampered JSON
        final input = find.byKey(const ValueKey('backup_json_input'));
        await tester.enterText(input, tamperedJson);
        await tester.pumpAndSettle();

        // Tap validate
        final validateBtn = find.byKey(
          const ValueKey('validate_backup_button'),
        );
        await tester.tap(validateBtn);
        await tester.pumpAndSettle();

        expect(find.text('BACKUP VALIDATION REJECTED'), findsOneWidget);
        expect(
          find.textContaining('The backup payload was altered or corrupted.'),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets(
      'SettingsScreen has Backup & Recovery card that navigates to BackupRestoreScreen',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(buildTestApp(home: const SettingsScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Backup & Recovery'), findsOneWidget);
        final openButton = find.byKey(
          const ValueKey('open_backup_restore_button'),
        );
        await tester.scrollUntilVisible(openButton, 200);
        await tester.pumpAndSettle();

        await tester.tap(openButton);
        await tester.pumpAndSettle();

        expect(find.byType(BackupRestoreScreen), findsOneWidget);
        expect(find.text('Backup & Recovery Center'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });
}
