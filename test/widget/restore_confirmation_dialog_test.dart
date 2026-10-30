import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' as drift show driftRuntimeOptions;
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
import 'package:afridicoaldealererp/features/backup_restore/models/backup_manifest.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_package.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/backup_payload.dart';
import 'package:afridicoaldealererp/features/backup_restore/models/restore_models.dart';
import 'package:afridicoaldealererp/features/backup_restore/providers/restore_providers.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_export_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_validation_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/database_restore_service.dart';
import 'package:afridicoaldealererp/features/backup_restore/ui/widgets/restore_impact_dialog.dart';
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
  late BackupValidationService validationService;
  late DatabaseRestoreService restoreService;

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
    validationService = const BackupValidationService();
    restoreService = DatabaseRestoreService(
      database: db,
      validationService: validationService,
      exportService: exportService,
      safetyBackupDirectory: Directory.systemTemp,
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

    // Seed Device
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
  });

  tearDown(() async {
    await db.close();
  });

  BackupPackage createTestPackage() {
    final payload = BackupPayload(
      dealerProfile: {
        'id': testDealerId,
        'businessName': 'Afridi Coal Traders',
      },
      parties: [
        {'id': 'party_1', 'dealerId': testDealerId, 'name': 'Quetta Pit 1'},
      ],
      journalEntries: [
        {
          'id': 'je_1',
          'operationId': 'op_1',
          'accountingDate': '2026-01-10',
          'createdAt': '2026-01-10T00:00:00.000Z',
        },
      ],
      journalLines: [
        {
          'id': 'jl_1',
          'entryId': 'je_1',
          'debitPaisa': 1000000,
          'creditPaisa': 0,
        },
        {
          'id': 'jl_2',
          'entryId': 'je_1',
          'debitPaisa': 0,
          'creditPaisa': 1000000,
        },
      ],
    );

    final checksum = BackupPackage.calculatePayloadChecksum(payload);
    final manifest = BackupManifest(
      manifestVersion: 1,
      schemaVersion: 1,
      exportId: '77777777-7777-4777-8777-777777777777',
      exportedAt: DateTime.utc(2026, 1, 15, 10, 0, 0),
      dealerId: testDealerId,
      dealerBusinessName: 'Afridi Coal Traders',
      deviceId: '22222222-2222-4222-8222-222222222222',
      devicePrefix: 'DSK1',
      appVersion: '1.0.0+1',
      entityCounts: payload.getEntityCounts(),
      payloadChecksumSha256: checksum,
    ).withComputedChecksum();

    return BackupPackage(manifest: manifest, payload: payload);
  }

  Widget buildTestDialog({
    required BackupPackage package,
    required RestoreImpactPreview impact,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(testProfile),
        ),
        databaseRestoreServiceProvider.overrideWithValue(restoreService),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (ctx) => ElevatedButton(
                key: const ValueKey('open_test_dialog_button'),
                onPressed: () {
                  showDialog<bool>(
                    context: ctx,
                    barrierDismissible: false,
                    builder: (dialogCtx) =>
                        RestoreImpactDialog(package: package, impact: impact),
                  );
                },
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('RestoreImpactDialog Widget Tests (CT-087)', () {
    testWidgets(
      'renders impact preview, table deltas, and data-loss warning banner',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;

        final package = createTestPackage();
        final impact = RestoreImpactPreview(
          incomingManifest: package.manifest,
          currentDealerId: testDealerId,
          currentDealerBusinessName: 'Afridi Coal Traders',
          currentTotalRecords: 5,
          incomingTotalRecords: 10,
          tableDeltas: const [
            TableDelta(tableName: 'parties', currentCount: 1, incomingCount: 2),
            TableDelta(tableName: 'deals', currentCount: 0, incomingCount: 3),
          ],
          unsyncedOutboxCount: 2,
          lastLocalTransactionDate: DateTime.utc(2026, 1, 20),
          backupTimestamp: DateTime.utc(2026, 1, 15),
          hasDataLossRisk: true,
          warningMessages: const [
            '2 pending offline operation(s) in outbox will be replaced.',
          ],
        );

        await tester.pumpWidget(
          buildTestDialog(package: package, impact: impact),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('open_test_dialog_button')));
        await tester.pumpAndSettle();

        expect(
          find.text('Database Restore Impact & Confirmation'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('data_loss_warning_banner')),
          findsOneWidget,
        );
        expect(
          find.textContaining('2 pending offline operation(s)'),
          findsOneWidget,
        );
        expect(find.text('Record Impact Breakdown'), findsOneWidget);
        expect(find.text('parties'), findsOneWidget);
        expect(find.text('deals'), findsOneWidget);
        expect(find.text('+1'), findsOneWidget);
        expect(find.text('+3'), findsOneWidget);
        expect(find.text('SHA-256 VERIFIED'), findsOneWidget);
        expect(
          find.textContaining(
            'safety backup copy of your current local database',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Confirm button is disabled until deliberate confirmation checkbox is checked',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;

        final package = createTestPackage();
        final impact = RestoreImpactPreview(
          incomingManifest: package.manifest,
          currentDealerId: testDealerId,
          currentDealerBusinessName: 'Afridi Coal Traders',
          currentTotalRecords: 2,
          incomingTotalRecords: 5,
          tableDeltas: const [],
          unsyncedOutboxCount: 0,
          lastLocalTransactionDate: null,
          backupTimestamp: DateTime.utc(2026, 1, 15),
          hasDataLossRisk: false,
          warningMessages: const [],
        );

        await tester.pumpWidget(
          buildTestDialog(package: package, impact: impact),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('open_test_dialog_button')));
        await tester.pumpAndSettle();

        final confirmBtnFinder = find.byKey(
          const ValueKey('confirm_restore_database_button'),
        );
        expect(confirmBtnFinder, findsOneWidget);

        // Confirm button must initially be DISABLED (null onPressed)
        final confirmBtn = tester.widget<ElevatedButton>(confirmBtnFinder);
        expect(confirmBtn.onPressed, isNull);

        // Tap confirmation checkbox
        final checkboxFinder = find.byKey(
          const ValueKey('restore_confirmation_checkbox'),
        );
        await tester.tap(checkboxFinder);
        await tester.pumpAndSettle();

        // Confirm button is now ENABLED
        final enabledBtn = tester.widget<ElevatedButton>(confirmBtnFinder);
        expect(enabledBtn.onPressed, isNotNull);

        // Tap confirm button to execute restore
        await tester.tap(confirmBtnFinder);
        await tester.pumpAndSettle();

        // Dialog dismisses upon successful restore
        expect(find.byType(RestoreImpactDialog), findsNothing);
      },
    );

    testWidgets('Tapping Cancel closes dialog without executing restore', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;

      final package = createTestPackage();
      final impact = RestoreImpactPreview(
        incomingManifest: package.manifest,
        currentDealerId: testDealerId,
        currentDealerBusinessName: 'Afridi Coal Traders',
        currentTotalRecords: 2,
        incomingTotalRecords: 5,
        tableDeltas: const [],
        unsyncedOutboxCount: 0,
        lastLocalTransactionDate: null,
        backupTimestamp: DateTime.utc(2026, 1, 15),
        hasDataLossRisk: false,
        warningMessages: const [],
      );

      await tester.pumpWidget(
        buildTestDialog(package: package, impact: impact),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open_test_dialog_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.byType(RestoreImpactDialog), findsNothing);
    });
  });
}
