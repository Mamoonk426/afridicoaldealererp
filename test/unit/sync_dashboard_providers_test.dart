import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/models/sync_conflict.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/sync/models/sync_summary_stats.dart';
import 'package:afridicoaldealererp/features/sync/providers/sync_dashboard_providers.dart';

class StubCloudPullClient implements CloudPullClient {
  final List<CloudSyncEvent> stream = [];

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    return stream;
  }
}

class FakeOutboxDispatcher implements OutboxDispatcher {
  int dispatchedCount = 0;
  bool shouldSucceed = true;

  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData entry) async {
    dispatchedCount++;
    if (shouldSucceed) {
      return OutboxDispatchResult.success(
        remoteCommitId: 'cmt_${entry.operationId}',
        rawResponse: {'status': 'applied', 'id': entry.operationId},
      );
    } else {
      return const OutboxDispatchResult.failure(
        'Network timeout',
        isTransient: true,
      );
    }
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
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Sync Dashboard Providers & Controls Tests (CT-082)', () {
    late AppDatabase db;
    late ControllableNetworkConnectivityService connectivity;
    late FakeOutboxDispatcher fakeDispatcher;
    late StubCloudPullClient stubPullClient;
    late ProviderContainer container;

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

      container = ProviderContainer(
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
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test('syncSummaryStatsProvider aggregates outbox, conflicts, and dependency queue accurately', () async {
      // Seed 2 pending, 1 synced, 1 failed in outbox
      final now = DateTime.now();
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'out-1',
              operationId: 'op-1',
              aggregateType: 'PAYMENT_VOUCHER',
              aggregateId: 'v-1',
              eventType: 'PAYMENT_RECORDED',
              payloadJson: '{}',
              status: const Value('pending'),
              createdAt: now,
            ),
          );
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'out-2',
              operationId: 'op-2',
              aggregateType: 'DEAL',
              aggregateId: 'd-1',
              eventType: 'DEAL_CREATED',
              payloadJson: '{}',
              status: const Value('pending'),
              createdAt: now,
            ),
          );
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'out-3',
              operationId: 'op-3',
              aggregateType: 'EXPENSE',
              aggregateId: 'e-1',
              eventType: 'DIRECT_EXPENSE_RECORDED',
              payloadJson: '{}',
              status: const Value('synced'),
              syncedAt: Value(now),
              createdAt: now,
            ),
          );
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'out-4',
              operationId: 'op-4',
              aggregateType: 'WEIGHMENT',
              aggregateId: 'w-1',
              eventType: 'WEIGHMENT_RECORDED',
              payloadJson: '{}',
              status: const Value('failed'),
              lastError: const Value('Timeout'),
              createdAt: now,
            ),
          );

      // Seed 1 open conflict
      await db
          .into(db.syncConflicts)
          .insert(
            SyncConflictsCompanion.insert(
              id: 'c-1',
              operationId: 'op-conflict-1',
              conflictType: ConflictType.postedFinancialDivergence.dbValue,
              detailsJson: '{"note":"divergence"}',
              status: const Value('open'),
              createdAt: now,
            ),
          );

      // Seed 1 item in dependency queue
      await db
          .into(db.syncDependencyQueue)
          .insert(
            SyncDependencyQueueCompanion.insert(
              id: 'dep-1',
              operationId: 'op-dep-1',
              missingAggregateType: 'DEAL',
              missingAggregateId: 'd-999',
              eventJson: '{}',
              createdAt: now,
            ),
          );

      // Read streams to allow initial emission
      await container.read(outboxEventsStreamProvider.future);
      await container.read(syncConflictsStreamProvider.future);
      await container.read(syncDependencyQueueStreamProvider.future);

      final stats = container.read(syncSummaryStatsProvider);

      expect(stats.pendingCount, equals(2));
      expect(stats.syncedCount, equals(1));
      expect(stats.failedCount, equals(1));
      expect(stats.openConflictsCount, equals(1));
      expect(stats.dependencyQueueCount, equals(1));
      expect(stats.totalUnsynced, equals(3)); // 2 pending + 1 failed
      expect(stats.hasConflicts, isTrue);
      expect(stats.hasErrors, isTrue);
      expect(stats.isClean, isFalse);
    });

    test('SyncIndicatorState and labels reflect real-time operational states (CT-082)', () {
      // Offline with queued items
      const offlineWithQueued = SyncSummaryStats(
        pendingCount: 2,
        inFlightCount: 0,
        syncedCount: 5,
        failedCount: 0,
        openConflictsCount: 0,
        dependencyQueueCount: 0,
        isOnline: false,
      );
      expect(
        offlineWithQueued.indicatorState,
        equals(SyncIndicatorState.offline),
      );
      expect(offlineWithQueued.indicatorLabel, equals('Offline (2 Queued)'));

      // Offline with 0 queued
      const offlineClean = SyncSummaryStats(
        pendingCount: 0,
        inFlightCount: 0,
        syncedCount: 5,
        failedCount: 0,
        openConflictsCount: 0,
        dependencyQueueCount: 0,
        isOnline: false,
      );
      expect(offlineClean.indicatorLabel, equals('Offline (Local DB)'));

      // Online with conflict
      const onlineConflict = SyncSummaryStats(
        pendingCount: 0,
        inFlightCount: 0,
        syncedCount: 5,
        failedCount: 0,
        openConflictsCount: 2,
        dependencyQueueCount: 0,
        isOnline: true,
      );
      expect(
        onlineConflict.indicatorState,
        equals(SyncIndicatorState.conflict),
      );
      expect(onlineConflict.indicatorLabel, equals('2 Conflicts'));

      // Online with failed items
      const onlineError = SyncSummaryStats(
        pendingCount: 1,
        inFlightCount: 0,
        syncedCount: 5,
        failedCount: 1,
        openConflictsCount: 0,
        dependencyQueueCount: 0,
        isOnline: true,
      );
      expect(onlineError.indicatorState, equals(SyncIndicatorState.error));
      expect(onlineError.indicatorLabel, equals('1 Failed (2 Queued)'));

      // Online all synced
      const onlineSynced = SyncSummaryStats(
        pendingCount: 0,
        inFlightCount: 0,
        syncedCount: 10,
        failedCount: 0,
        openConflictsCount: 0,
        dependencyQueueCount: 0,
        isOnline: true,
      );
      expect(onlineSynced.indicatorState, equals(SyncIndicatorState.synced));
      expect(onlineSynced.indicatorLabel, equals('Cloud Synced'));
    });

    test('ManualSyncController offline execution does not push and informs user without faking success', () async {
      connectivity.setOnline(false);

      final controller = container.read(manualSyncControllerProvider.notifier);
      final result = await controller.triggerSync();

      expect(result.isSuccess, isFalse);
      expect(result.isOnline, isFalse);
      expect(result.pushedCount, equals(0));
      expect(result.errorMessage, contains('currently offline'));
      expect(fakeDispatcher.dispatchedCount, equals(0));
    });

    test('ManualSyncController online execution pushes pending and returns actual pushed count', () async {
      connectivity.setOnline(true);

      // Seed 2 pending outbox entries
      final now = DateTime.now();
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'out-1',
              operationId: 'op-1',
              aggregateType: 'PAYMENT_VOUCHER',
              aggregateId: 'v-1',
              eventType: 'PAYMENT_RECORDED',
              payloadJson: '{}',
              status: const Value('pending'),
              createdAt: now,
            ),
          );
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              id: 'out-2',
              operationId: 'op-2',
              aggregateType: 'DEAL',
              aggregateId: 'd-1',
              eventType: 'DEAL_CREATED',
              payloadJson: '{}',
              status: const Value('pending'),
              createdAt: now,
            ),
          );

      final controller = container.read(manualSyncControllerProvider.notifier);
      final result = await controller.triggerSync(forceRetry: true);

      expect(result.isSuccess, isTrue, reason: result.errorMessage);
      expect(result.isOnline, isTrue);
      expect(result.pushedCount, equals(2));
      expect(fakeDispatcher.dispatchedCount, equals(2));

      // Verify records in DB updated to synced
      final allOutbox = await db.select(db.syncOutbox).get();
      expect(allOutbox.every((r) => r.status == 'synced'), isTrue);
    });

    test('resolveConflict marks conflict resolved without touching financial journals (SEC-FIN-04)', () async {
      final now = DateTime.now();
      await db
          .into(db.syncConflicts)
          .insert(
            SyncConflictsCompanion.insert(
              id: 'conflict-xyz',
              operationId: 'op-divergent-deal',
              conflictType: ConflictType.postedFinancialDivergence.dbValue,
              detailsJson: '{"discrepancy":"MT differs"}',
              status: const Value('open'),
              createdAt: now,
            ),
          );

      // Check initial conflict is open
      final before = await (db.select(
        db.syncConflicts,
      )..where((tbl) => tbl.id.equals('conflict-xyz'))).getSingle();
      expect(before.status, equals('open'));

      final controller = container.read(manualSyncControllerProvider.notifier);
      await controller.resolveConflict('conflict-xyz');

      final after = await (db.select(
        db.syncConflicts,
      )..where((tbl) => tbl.id.equals('conflict-xyz'))).getSingle();
      expect(after.status, equals('resolved'));
      expect(after.resolvedAt, isNotNull);

      // Invariant check: zero journal entries exist or were modified
      final journalEntries = await db.select(db.journalEntries).get();
      expect(journalEntries, isEmpty);
    });
  });
}
