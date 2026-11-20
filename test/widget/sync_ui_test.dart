import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/models/sync_conflict.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/settings/ui/settings_screen.dart';
import 'package:afridicoaldealererp/features/sync/models/sync_summary_stats.dart';
import 'package:afridicoaldealererp/features/sync/providers/sync_dashboard_providers.dart';
import 'package:afridicoaldealererp/features/sync/ui/data_synchronization_screen.dart';
import 'package:afridicoaldealererp/features/sync/ui/widgets/sync_indicator.dart';

class StubCloudPullClient implements CloudPullClient {
  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async => [];
}

class FakeOutboxDispatcher implements OutboxDispatcher {
  int dispatchedCount = 0;

  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData entry) async {
    dispatchedCount++;
    return OutboxDispatchResult.success(
      remoteCommitId: 'cmt_${entry.operationId}',
      rawResponse: {'status': 'applied', 'id': entry.operationId},
    );
  }
}

class FakeAuthenticatedNotifier extends AppAuthNotifier {
  @override
  AppAuthState build() => const AppAuthState(
    status: AuthStatus.authenticated,
    user: User(
      id: 'dealer-111',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-10-01T00:00:00Z',
    ),
  );
}

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._profile);
  final DealerProfile _profile;

  @override
  Future<DealerProfile> build() async => _profile;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('SyncIndicator Widget Tests (CT-082 / Frontend Spec §5)', () {
    Widget buildTestIndicator({
      required SyncSummaryStats stats,
      VoidCallback? onTap,
    }) {
      return ProviderScope(
        overrides: [syncSummaryStatsProvider.overrideWithValue(stats)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(child: SyncIndicator(onTap: onTap)),
          ),
        ),
      );
    }

    testWidgets(
      'renders "Offline" when offline with zero queued operations',
      (tester) async {
        await tester.pumpWidget(
          buildTestIndicator(
            stats: const SyncSummaryStats.empty(isOnline: false),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Offline'), findsOneWidget);
      },
    );

    testWidgets(
      'renders "Offline (3 Queued)" when offline with pending outbox records',
      (tester) async {
        await tester.pumpWidget(
          buildTestIndicator(
            stats: const SyncSummaryStats(
              pendingCount: 2,
              inFlightCount: 0,
              syncedCount: 10,
              failedCount: 1,
              openConflictsCount: 0,
              dependencyQueueCount: 0,
              isOnline: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Offline (3 Queued)'), findsOneWidget);
      },
    );

    testWidgets('renders "Cloud Synced" when online and queue is clean', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestIndicator(
          stats: const SyncSummaryStats(
            pendingCount: 0,
            inFlightCount: 0,
            syncedCount: 15,
            failedCount: 0,
            openConflictsCount: 0,
            dependencyQueueCount: 0,
            isOnline: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cloud Synced'), findsOneWidget);
    });

    testWidgets(
      'renders "2 Conflicts" with warning indicator when open conflicts exist',
      (tester) async {
        await tester.pumpWidget(
          buildTestIndicator(
            stats: const SyncSummaryStats(
              pendingCount: 0,
              inFlightCount: 0,
              syncedCount: 15,
              failedCount: 0,
              openConflictsCount: 2,
              dependencyQueueCount: 0,
              isOnline: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('2 Conflicts'), findsOneWidget);
      },
    );

    testWidgets('tapping indicator invokes callback or navigates', (
      tester,
    ) async {
      bool tapped = false;
      await tester.pumpWidget(
        buildTestIndicator(
          stats: const SyncSummaryStats.empty(isOnline: true),
          onTap: () => tapped = true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(SyncIndicator));
      expect(tapped, isTrue);
    });
  });

  group('DataSynchronizationScreen Widget Tests (CT-082 / Screen 30)', () {
    late AppDatabase db;
    late ControllableNetworkConnectivityService connectivity;
    late FakeOutboxDispatcher fakeDispatcher;
    late StubCloudPullClient stubPullClient;

    final testProfile = DealerProfile(
      id: 'dealer-111',
      businessName: 'Afridi Coal Traders',
      contactPhone: '+92 300 1234567',
      address: 'Peshawar',
      currency: 'PKR',
      weightUnit: 'MT',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      connectivity = ControllableNetworkConnectivityService(
        initialOnline: true,
      );
      fakeDispatcher = FakeOutboxDispatcher();
      stubPullClient = StubCloudPullClient();
    });

    tearDown(() async {
      await db.close();
    });

    Widget createScreen({bool isOnline = true}) {
      connectivity.setOnline(isOnline);

      return ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          connectivityServiceProvider.overrideWithValue(connectivity),
          outboxDispatcherProvider.overrideWithValue(fakeDispatcher),
          cloudPullClientProvider.overrideWithValue(stubPullClient),
          cloudPullServiceProvider.overrideWithValue(
            CloudPullService(
              db: db,
              pullClient: stubPullClient,
              projectionsService: ProjectionsService(db),
              connectivityService: connectivity,
            ),
          ),
          appAuthStateProvider.overrideWith(FakeAuthenticatedNotifier.new),
          dealerProfileProvider.overrideWith(
            () => FakeDealerProfileNotifier(testProfile),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DataSynchronizationScreen(),
        ),
      );
    }

    testWidgets(
      'renders header, live KPI stats, and offline guarantee banner',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final now = DateTime.now();

        // Seed 1 pending, 1 synced, 1 conflict in database
        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'out-1',
                operationId: 'op-101',
                aggregateType: 'PAYMENT_VOUCHER',
                aggregateId: 'v-101',
                eventType: 'PAYMENT_RECORDED',
                payloadJson: '{"amount":50000}',
                status: const Value('pending'),
                createdAt: now,
              ),
            );
        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'out-2',
                operationId: 'op-102',
                aggregateType: 'DEAL',
                aggregateId: 'd-102',
                eventType: 'DEAL_CREATED',
                payloadJson: '{"dealRef":"D-DSK-000001"}',
                status: const Value('synced'),
                syncedAt: Value(now),
                createdAt: now,
              ),
            );
        await db
            .into(db.syncConflicts)
            .insert(
              SyncConflictsCompanion.insert(
                id: 'conf-1',
                operationId: 'op-103',
                conflictType: ConflictType.postedFinancialDivergence.dbValue,
                detailsJson: '{"discrepancy":"MT differs"}',
                status: const Value('open'),
                createdAt: now,
              ),
            );

        await tester.pumpWidget(createScreen(isOnline: true));
        await tester.pumpAndSettle();

        expect(find.text('Data Synchronization'), findsAtLeast(1));
        expect(find.text('Online (Connected)'), findsOneWidget);
        expect(find.text('Sync Now'), findsOneWidget);

        // Verify real SQLite KPI counters
        expect(find.byKey(const ValueKey('kpi_stat_Queued')), findsOneWidget);
        expect(
          find.text('1'),
          findsAtLeast(1),
        ); // 1 queued, 1 synced, 1 conflict

        // Verify outbox list shows seeded items
        expect(find.text('Payment voucher'), findsOneWidget);
        expect(find.text('PENDING'), findsOneWidget);
        expect(find.text('Coal deal'), findsOneWidget);
        expect(find.text('SYNCED'), findsOneWidget);
        expect(find.textContaining('Op: '), findsNothing);
        expect(find.byTooltip('View Event Payload'), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets(
      'manual sync when offline displays offline banner without fake success',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(createScreen(isOnline: false));
        await tester.pumpAndSettle();

        expect(find.text('Offline Mode'), findsOneWidget);

        final syncNowButton = find.byKey(const ValueKey('manual_sync_button'));
        await tester.tap(syncNowButton);
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Device is currently offline'),
          findsOneWidget,
        );
        expect(fakeDispatcher.dispatchedCount, equals(0));

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets(
      'manual sync when online executes outbox push and updates success banner',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final now = DateTime.now();
        await db
            .into(db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: 'out-1',
                operationId: 'op-201',
                aggregateType: 'PAYMENT_VOUCHER',
                aggregateId: 'v-201',
                eventType: 'PAYMENT_RECORDED',
                payloadJson: '{"amount":75000}',
                status: const Value('pending'),
                createdAt: now,
              ),
            );

        await tester.pumpWidget(createScreen(isOnline: true));
        await tester.pumpAndSettle();

        final syncNowButton = find.byKey(const ValueKey('manual_sync_button'));
        await tester.tap(syncNowButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('sync_success_banner_text')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Sync successful: 1 changes sent'),
          findsOneWidget,
        );
        expect(fakeDispatcher.dispatchedCount, equals(1));

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets(
      'conflicts tab displays audit notice and allows resolving conflict without ledger mutation',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final now = DateTime.now();
        await db
            .into(db.syncConflicts)
            .insert(
              SyncConflictsCompanion.insert(
                id: 'conflict-test-1',
                operationId: 'op-301',
                conflictType: ConflictType.postedFinancialDivergence.dbValue,
                detailsJson: '{"reason":"Remote sale rate changed"}',
                status: const Value('open'),
                createdAt: now,
              ),
            );

        await tester.pumpWidget(createScreen(isOnline: true));
        await tester.pumpAndSettle();

        // Switch to Conflicts tab
        await tester.tap(find.text('Conflicts (1)'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Review conflicting changes carefully'),
          findsOneWidget,
        );
        expect(find.text('Financial record mismatch'), findsOneWidget);
        expect(find.text('OPEN'), findsOneWidget);

        final resolveButton = find.byKey(
          const ValueKey('resolve_conflict_conflict-test-1'),
        );
        expect(resolveButton, findsOneWidget);

        await tester.tap(resolveButton);
        await tester.pumpAndSettle();

        // Confirmation dialog opens
        expect(find.text('Acknowledge & Resolve Conflict'), findsOneWidget);
        expect(
          find.textContaining(
            'The existing posted transaction records remain unchanged',
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('Confirm Resolution'));
        await tester.pumpAndSettle();

        // Verify status in DB updated to resolved
        final updated = await (db.select(
          db.syncConflicts,
        )..where((tbl) => tbl.id.equals('conflict-test-1'))).getSingle();
        expect(updated.status, equals('resolved'));

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });

  group('SettingsScreen Data Synchronization Card Tests (CT-082)', () {
    late AppDatabase db;
    late ControllableNetworkConnectivityService connectivity;

    final testProfile = DealerProfile(
      id: 'dealer-111',
      businessName: 'Afridi Coal Traders',
      contactPhone: '+92 300 1234567',
      address: 'Peshawar',
      currency: 'PKR',
      weightUnit: 'MT',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final testDevice = DeviceInstallation(
      id: DeviceId('33333333-3333-4333-8333-333333333333'),
      deviceUuid: '22222222-2222-4222-8222-222222222222',
      devicePrefix: 'DSK',
      platform: DevicePlatform.desktop,
      nextDealSeq: 1,
      isActive: true,
      createdAt: DateTime.now(),
    );

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      connectivity = ControllableNetworkConnectivityService(
        initialOnline: true,
      );
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets(
      'SettingsScreen displays Data Synchronization card with live counts and actions',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              connectivityServiceProvider.overrideWithValue(connectivity),
              dealerProfileProvider.overrideWith(
                () => FakeDealerProfileNotifier(testProfile),
              ),
              currentDeviceProvider.overrideWith((ref) async => testDevice),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: SettingsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Data Synchronization'), findsOneWidget);
        expect(find.text('Open Sync Center'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('settings_sync_now_button')),
          findsOneWidget,
        );
        expect(find.textContaining('Queued: 0'), findsOneWidget);
        expect(find.textContaining('Synced: 0'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });
}
