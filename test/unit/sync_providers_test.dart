import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
import 'package:drift/native.dart';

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
  });
}
