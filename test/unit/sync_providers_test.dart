import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_retry_worker.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/sync/models/sync_summary_stats.dart';
import 'package:afridicoaldealererp/features/sync/providers/sync_dashboard_providers.dart';
import 'package:drift/native.dart';

class _ThrowingConnectivity implements Connectivity {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async {
    throw StateError('Connectivity channel fault with Bearer secret-jwt');
  }

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

class _FakeAuthNotifier extends AppAuthNotifier {
  _FakeAuthNotifier(this._state);
  final AppAuthState _state;

  @override
  AppAuthState build() => _state;
}

class _CountingPullService extends CloudPullService {
  _CountingPullService({
    required super.db,
    required super.pullClient,
    required super.projectionsService,
    super.connectivityService,
  });

  int callCount = 0;
  Completer<CloudPullResult>? activeCompleter;

  @override
  bool get isPulling =>
      activeCompleter != null && !activeCompleter!.isCompleted;

  @override
  Future<CloudPullResult> pullAndReplay({
    required String dealerId,
    int limit = 100,
    int maxPages = 50,
  }) {
    callCount++;
    final completer = Completer<CloudPullResult>();
    activeCompleter = completer;
    return completer.future;
  }
}

class _NoopPullClient implements CloudPullClient {
  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async => const [];
}

class _NoopOutboxWorker extends OutboxRetryWorker {
  _NoopOutboxWorker(AppDatabase db)
    : super(
        db: db,
        dispatcher: const SupabaseOutboxDispatcher(),
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );

  @override
  void startPeriodicSync({Duration interval = const Duration(seconds: 30)}) {}

  @override
  void stopPeriodicSync() {}
}

void main() {
  group('Sync Providers Unit Tests (CT-078)', () {
    late ProviderContainer container;
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          connectivityServiceProvider.overrideWithValue(
            ControllableNetworkConnectivityService(initialOnline: true),
          ),
          outboxDispatcherProvider.overrideWithValue(
            const SupabaseOutboxDispatcher(),
          ),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test(
      'initializes outbox worker and reports initial 0 pending count',
      () async {
        final worker = container.read(outboxRetryWorkerProvider);
        expect(worker, isNotNull);

        final count = await container.read(outboxPendingCountProvider.future);
        expect(count, equals(0));
      },
    );

    test('network connectivity provider toggles online/offline correctly', () {
      final connectivity = container.read(
        connectivityServiceProvider,
      ) as ControllableNetworkConnectivityService;
      expect(connectivity.isOnline, isTrue);

      connectivity.setOnline(false);
      expect(connectivity.isOnline, isFalse);

      connectivity.setOnline(true);
      expect(connectivity.isOnline, isTrue);
    });

    test('syncAutoStartProvider records sanitized error in syncRuntimeStatusProvider instead of swallowing silently', () async {
      final errorContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          connectivityServiceProvider.overrideWithValue(
            ControllableNetworkConnectivityService(initialOnline: true),
          ),
          outboxRetryWorkerProvider.overrideWith(
            (ref) => throw StateError(
              'Worker init failed with Bearer test-token-123',
            ),
          ),
          appAuthStateProvider.overrideWith(
            () => _FakeAuthNotifier(
              const AppAuthState(
                status: AuthStatus.authenticated,
                user: User(
                  id: 'dealer-1',
                  appMetadata: {},
                  userMetadata: {},
                  aud: 'authenticated',
                  createdAt: '2026-10-01T00:00:00Z',
                ),
              ),
            ),
          ),
        ],
      );
      addTearDown(errorContainer.dispose);

      expect(() => errorContainer.read(syncAutoStartProvider), returnsNormally);
      await Future<void>.delayed(Duration.zero);

      final runtimeStatus = errorContainer.read(syncRuntimeStatusProvider);
      expect(runtimeStatus.health, equals(SyncRuntimeHealth.stalled));
      expect(runtimeStatus.errorMessage, isNotNull);
      expect(runtimeStatus.errorMessage, isNot(contains('test-token-123')));
      expect(runtimeStatus.errorMessage, contains('[REDACTED_TOKEN]'));

      final stats = errorContainer.read(syncSummaryStatsProvider);
      expect(stats.indicatorState, equals(SyncIndicatorState.error));
      expect(stats.indicatorLabel, equals('Sync Stalled'));
    });

    test('ProductionNetworkConnectivityService reports connectivity init errors without crashing', () async {
      final errors = <String>[];
      var recovered = false;
      final service = ProductionNetworkConnectivityService(
        connectivity: _ThrowingConnectivity(),
        periodicCheckInterval: const Duration(hours: 1),
        dnsLookup: (_) async => [InternetAddress('1.1.1.1')],
        onConnectivityError: errors.add,
        onConnectivityRecovered: () => recovered = true,
      );
      addTearDown(service.dispose);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(errors, isNotEmpty);
      expect(
        errors.first,
        contains('Connectivity monitor initialization failed'),
      );
      expect(recovered, isTrue);
      expect(service.isOnline, isTrue);
    });

    test('syncAutoStartProvider records sanitized error in syncRuntimeStatusProvider instead of swallowing silently', () async {
      final errorContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          connectivityServiceProvider.overrideWithValue(
            ControllableNetworkConnectivityService(initialOnline: true),
          ),
          outboxRetryWorkerProvider.overrideWith(
            (ref) => throw StateError(
              'Worker init failed with Bearer test-token-123',
            ),
          ),
          appAuthStateProvider.overrideWith(
            () => _FakeAuthNotifier(
              const AppAuthState(
                status: AuthStatus.authenticated,
                user: User(
                  id: 'dealer-1',
                  appMetadata: {},
                  userMetadata: {},
                  aud: 'authenticated',
                  createdAt: '2026-10-01T00:00:00Z',
                ),
              ),
            ),
          ),
        ],
      );
      addTearDown(errorContainer.dispose);

      expect(() => errorContainer.read(syncAutoStartProvider), returnsNormally);
      await Future<void>.delayed(Duration.zero);

      final runtimeStatus = errorContainer.read(syncRuntimeStatusProvider);
      expect(runtimeStatus.health, equals(SyncRuntimeHealth.stalled));
      expect(runtimeStatus.errorMessage, isNotNull);
      expect(runtimeStatus.errorMessage, isNot(contains('test-token-123')));
      expect(runtimeStatus.errorMessage, contains('[REDACTED_TOKEN]'));

      final stats = errorContainer.read(syncSummaryStatsProvider);
      expect(stats.indicatorState, equals(SyncIndicatorState.error));
      expect(stats.indicatorLabel, equals('Sync Stalled'));
    });

    test('ProductionNetworkConnectivityService reports connectivity init errors without crashing', () async {
      final errors = <String>[];
      var recovered = false;
      final service = ProductionNetworkConnectivityService(
        connectivity: _ThrowingConnectivity(),
        periodicCheckInterval: const Duration(hours: 1),
        dnsLookup: (_) async => [InternetAddress('1.1.1.1')],
        onConnectivityError: errors.add,
        onConnectivityRecovered: () => recovered = true,
      );
      addTearDown(service.dispose);

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(errors, isNotEmpty);
      expect(
        errors.first,
        contains('Connectivity monitor initialization failed'),
      );
      expect(recovered, isTrue);
      expect(service.isOnline, isTrue);
    });
  });

  testWidgets(
    '30-second periodic pull skips overlapping pullAndReplay while one is in flight',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final connectivity = ControllableNetworkConnectivityService(
        initialOnline: true,
      );
      final countingPull = _CountingPullService(
        db: db,
        pullClient: _NoopPullClient(),
        projectionsService: ProjectionsService(db),
        connectivityService: connectivity,
      );
      final worker = _NoopOutboxWorker(db);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          connectivityServiceProvider.overrideWithValue(connectivity),
          outboxRetryWorkerProvider.overrideWithValue(worker),
          cloudPullServiceProvider.overrideWithValue(countingPull),
          appAuthStateProvider.overrideWith(
            () => _FakeAuthNotifier(
              const AppAuthState(
                status: AuthStatus.authenticated,
                user: User(
                  id: 'dealer-1',
                  appMetadata: {},
                  userMetadata: {},
                  aud: 'authenticated',
                  createdAt: '2026-10-01T00:00:00Z',
                ),
              ),
            ),
          ),
        ],
      );

      // Start initial pull and periodic 30s timer
      container.read(syncAutoStartProvider);
      await tester.pump();
      expect(countingPull.callCount, equals(1));

      // Advance 30s and 60s while initial pull is still in flight -> must skip
      await tester.pump(const Duration(seconds: 30));
      expect(countingPull.callCount, equals(1));
      await tester.pump(const Duration(seconds: 30));
      expect(countingPull.callCount, equals(1));

      // Complete the in-flight pull
      countingPull.activeCompleter!.complete(
        const CloudPullResult(
          eventsPulled: 0,
          eventsApplied: 0,
          eventsSkippedDuplicate: 0,
        ),
      );
      await tester.pump();

      // Next 30s tick now runs a fresh pull
      await tester.pump(const Duration(seconds: 30));
      expect(countingPull.callCount, equals(2));

      // Clean up active timer and complete the second in-flight pull
      countingPull.activeCompleter!.complete(
        const CloudPullResult(
          eventsPulled: 0,
          eventsApplied: 0,
          eventsSkippedDuplicate: 0,
        ),
      );
      container.dispose();
      await tester.pump();
      await db.close();
    },
  );
}
