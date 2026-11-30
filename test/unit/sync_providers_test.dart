import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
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

    test(
      'syncAutoStartProvider records sanitized error in syncRuntimeStatusProvider instead of swallowing silently',
      () async {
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
      },
    );

    test(
      'ProductionNetworkConnectivityService reports connectivity init errors without crashing',
      () async {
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
        expect(errors.first, contains('Connectivity monitor initialization failed'));
        expect(recovered, isTrue);
        expect(service.isOnline, isTrue);
      },
    );
  });
}
