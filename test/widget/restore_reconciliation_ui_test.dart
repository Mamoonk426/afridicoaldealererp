import 'dart:async';
import 'dart:convert';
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
  late RestoreReconciliationService reconService;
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
    reconService = RestoreReconciliationService(
      database: db,
      uuidService: uuidService,
    );
    restoreService = DatabaseRestoreService(
      database: db,
      validationService: validationService,
      exportService: exportService,
      safetyBackupDirectory: Directory.systemTemp,
      reconciliationService: reconService,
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
            nextDealSeq: const drift.Value(8),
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
        {
          'id': 'party_quetta_1',
          'dealerId': testDealerId,
          'name': 'Quetta Pit 1',
        },
      ],
      bankAccounts: [
        {
          'id': 'bank_meezan_1',
          'dealerId': testDealerId,
          'accountLabel': 'Meezan Bank Quetta',
          'accountType': 'BANK',
        },
      ],
      journalEntries: [
        {
          'id': 'je_pkg_1',
          'operationId': 'op_pkg_1',
          'accountingDate': '2026-01-10',
          'createdAt': '2026-01-10T00:00:00.000Z',
        },
      ],
      journalLines: [
        {
          'id': 'jl_1',
          'entryId': 'je_pkg_1',
          'accountType': 'asset',
          'debitPaisa': 5000000,
          'creditPaisa': 0,
        },
        {
          'id': 'jl_2',
          'entryId': 'je_pkg_1',
          'accountType': 'liability',
          'debitPaisa': 0,
          'creditPaisa': 5000000,
        },
      ],
    );

    final checksum = BackupPackage.calculatePayloadChecksum(payload);
    final manifest = BackupManifest(
      manifestVersion: 1,
      schemaVersion: 1,
      exportId: '77777777-7777-4777-8777-777777777777',
      exportedAt: DateTime.utc(2026, 1, 10, 10, 0, 0),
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

  group('Restore Reconciliation UI Workflow Tests (CT-088)', () {
    testWidgets(
      'deliberate restore coordinates unpushed changes: re-enqueues compatible and preserves broken in sync_conflicts',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;

        // 1. Setup pre-restore unpushed outbox operations:
        // Op A: compatible with restored parties & bankAccounts
        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'outbox_compat',
                operationId: 'op_unpushed_compat',
                aggregateType: 'PAYMENT_VOUCHER',
                aggregateId: 'pv_compat',
                eventType: 'PAYMENT_MADE',
                payloadJson: jsonEncode({
                  'party_id': 'party_quetta_1',
                  'account_id': 'bank_meezan_1',
                  'amount_paisa': 150000,
                }),
                status: const drift.Value('pending'),
                createdAt: DateTime.utc(2026, 1, 15),
              ),
            );

        // Op B: references party_missing which does NOT exist in restored package
        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'outbox_missing',
                operationId: 'op_unpushed_missing',
                aggregateType: 'PAYMENT_VOUCHER',
                aggregateId: 'pv_missing',
                eventType: 'PAYMENT_MADE',
                payloadJson: jsonEncode({
                  'party_id': 'party_missing_999',
                  'amount_paisa': 250000,
                }),
                status: const drift.Value('pending'),
                createdAt: DateTime.utc(2026, 1, 15),
              ),
            );

        final package = createTestPackage();
        final impact = RestoreImpactPreview(
          incomingManifest: package.manifest,
          currentDealerId: testDealerId,
          currentDealerBusinessName: 'Afridi Coal Traders',
          currentTotalRecords: 2,
          incomingTotalRecords: 5,
          tableDeltas: const [],
          unsyncedOutboxCount: 2,
          lastLocalTransactionDate: DateTime.utc(2026, 1, 15),
          backupTimestamp: DateTime.utc(2026, 1, 10),
          hasDataLossRisk: true,
          warningMessages: const [
            '2 pending offline operation(s) in outbox will be re-evaluated and preserved without silent loss.',
          ],
        );

        await tester.pumpWidget(
          buildTestDialog(package: package, impact: impact),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('open_test_dialog_button')));
        await tester.pumpAndSettle();

        // Check deliberate confirmation checkbox
        await tester.tap(
          find.byKey(const ValueKey('restore_confirmation_checkbox')),
        );
        await tester.pumpAndSettle();

        // Tap Confirm & Restore
        final confirmBtn = find.byKey(
          const ValueKey('confirm_restore_database_button'),
        );
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();

        // Dialog dismisses
        expect(find.byType(RestoreImpactDialog), findsNothing);

        // Verify post-restore reconciliation:
        // 1. Compatible operation was safely re-enqueued to sync_outbox
        final outboxItems = await db.select(db.syncOutbox).get();
        expect(outboxItems.length, equals(1));
        expect(outboxItems.first.operationId, equals('op_unpushed_compat'));
        expect(outboxItems.first.status, equals('pending'));

        // 2. Broken operation was preserved in sync_conflicts (zero silent data loss!)
        final conflictItems = await db.select(db.syncConflicts).get();
        expect(conflictItems.length, equals(1));
        expect(conflictItems.first.operationId, equals('op_unpushed_missing'));
        expect(
          conflictItems.first.conflictType,
          equals('RESTORE_UNSYNCED_MUTATION'),
        );
        expect(conflictItems.first.status, equals('open'));

        // 3. inbox_dedup seeded with restored operation IDs
        final dedupItems = await db.select(db.inboxDedup).get();
        expect(dedupItems.map((r) => r.operationId), contains('op_pkg_1'));

        // 4. Device deal sequence high-water mark protected (remains >= 8)
        final device = await db.select(db.devices).getSingle();
        expect(device.nextDealSeq, equals(8));
      },
    );
  });
}
