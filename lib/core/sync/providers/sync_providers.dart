import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../supabase_client/providers/supabase_providers.dart';
import '../services/network_connectivity_service.dart';
import '../services/outbox_dispatcher.dart';
import '../services/outbox_retry_policy.dart';
import '../services/outbox_retry_worker.dart';

/// Provider for network connectivity detection (CT-078).
final connectivityServiceProvider = Provider<NetworkConnectivityService>((ref) {
  final service = ControllableNetworkConnectivityService(initialOnline: true);
  ref.onDispose(() => service.dispose());
  return service;
});

/// Stream provider of the current online/offline status.
final isOnlineProvider = StreamProvider<bool>((ref) {
  final connectivity = ref.watch(connectivityServiceProvider);
  return Stream<bool>.value(connectivity.isOnline)
      .concatWith([connectivity.onConnectivityChanged]);
});

/// Extension helper to prepend initial value to a stream
extension _StreamConcat<T> on Stream<T> {
  Stream<T> concatWith(Iterable<Stream<T>> others) async* {
    yield* this;
    for (final s in others) {
      yield* s;
    }
  }
}

/// Provider for remote outbox dispatcher (CT-078 / CT-079).
final outboxDispatcherProvider = Provider<OutboxDispatcher>((ref) {
  final rpcService = ref.watch(financialOperationRpcServiceProvider);
  return SupabaseOutboxDispatcher(rpcService: rpcService);
});

/// Provider for configurable bounded exponential backoff policy (CT-078).
final outboxRetryPolicyProvider = Provider<OutboxRetryPolicy>((ref) {
  return const OutboxRetryPolicy();
});

/// Provider for the OutboxRetryWorker instance.
final outboxRetryWorkerProvider = Provider<OutboxRetryWorker>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final dispatcher = ref.watch(outboxDispatcherProvider);
  final connectivity = ref.watch(connectivityServiceProvider);
  final policy = ref.watch(outboxRetryPolicyProvider);

  final worker = OutboxRetryWorker(
    db: db,
    dispatcher: dispatcher,
    connectivityService: connectivity,
    retryPolicy: policy,
  );

  ref.onDispose(() {
    worker.stopPeriodicSync();
  });

  return worker;
});

/// Stream provider for monitoring all outbox events in real-time.
final outboxEventsStreamProvider = StreamProvider<List<SyncOutboxData>>((ref) {
  final worker = ref.watch(outboxRetryWorkerProvider);
  return worker.watchOutboxEvents();
});

/// Future provider for the count of pending outbox events.
final outboxPendingCountProvider = FutureProvider<int>((ref) async {
  final worker = ref.watch(outboxRetryWorkerProvider);
  return worker.getPendingCount();
});
