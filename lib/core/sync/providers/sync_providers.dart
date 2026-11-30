import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/authentication/providers/auth_state_provider.dart';
import '../../database/app_database.dart';
import '../../security/security_log_sanitizer.dart';
import '../../supabase_client/providers/supabase_providers.dart';
import '../services/cloud_pull_service.dart';
import '../services/network_connectivity_service.dart';
import '../services/outbox_dispatcher.dart';
import '../services/outbox_retry_policy.dart';
import '../services/outbox_retry_worker.dart';
import '../services/remote_financial_references.dart';

/// Runtime health states for background sync & connectivity monitors.
enum SyncRuntimeHealth { healthy, stalled, error }

/// Snapshot of the latest background sync / connectivity error state for UI display.
@immutable
class SyncRuntimeStatus {
  const SyncRuntimeStatus({
    this.health = SyncRuntimeHealth.healthy,
    this.errorMessage,
    this.updatedAt,
  });

  const SyncRuntimeStatus.healthy()
    : health = SyncRuntimeHealth.healthy,
      errorMessage = null,
      updatedAt = null;

  final SyncRuntimeHealth health;
  final String? errorMessage;
  final DateTime? updatedAt;

  bool get hasIssue => health != SyncRuntimeHealth.healthy;
}

/// Notifier tracking background sync and connectivity monitor failures.
class SyncRuntimeStatusNotifier extends Notifier<SyncRuntimeStatus> {
  @override
  SyncRuntimeStatus build() => const SyncRuntimeStatus.healthy();

  void reportHealthy() {
    if (state.hasIssue) {
      state = const SyncRuntimeStatus.healthy();
    }
  }

  void reportStalled(String message) {
    state = SyncRuntimeStatus(
      health: SyncRuntimeHealth.stalled,
      errorMessage: SecurityLogSanitizer.sanitize(message),
      updatedAt: DateTime.now(),
    );
  }

  void reportError(String message) {
    state = SyncRuntimeStatus(
      health: SyncRuntimeHealth.error,
      errorMessage: SecurityLogSanitizer.sanitize(message),
      updatedAt: DateTime.now(),
    );
  }
}

/// Provider exposing background sync health and last sanitized error for UI status indicators.
final syncRuntimeStatusProvider =
    NotifierProvider<SyncRuntimeStatusNotifier, SyncRuntimeStatus>(
      SyncRuntimeStatusNotifier.new,
    );

/// Provider for network connectivity detection (CT-078).
final connectivityServiceProvider = Provider<NetworkConnectivityService>((ref) {
  var disposed = false;
  final service = ProductionNetworkConnectivityService(
    onConnectivityError: (message) {
      if (disposed) return;
      Future.microtask(() {
        if (!disposed) {
          ref.read(syncRuntimeStatusProvider.notifier).reportStalled(message);
        }
      });
    },
    onConnectivityRecovered: () {
      if (disposed) return;
      Future.microtask(() {
        if (!disposed &&
            ref.read(syncRuntimeStatusProvider).health ==
                SyncRuntimeHealth.stalled) {
          ref.read(syncRuntimeStatusProvider.notifier).reportHealthy();
        }
      });
    },
  );
  ref.onDispose(() {
    disposed = true;
    service.dispose();
  });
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
  final db = ref.watch(appDatabaseProvider);
  final client = ref.watch(supabaseClientProvider);
  return SupabaseOutboxDispatcher(
    rpcService: rpcService,
    db: db,
    client: client,
    references: SupabaseRemoteFinancialReferences(db: db, client: client),
  );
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

/// Auto-activates periodic sync and initial pull whenever authenticated (CT-078 / CT-080).
final syncAutoStartProvider = Provider<void>((ref) {
  var disposed = false;
  ref.onDispose(() => disposed = true);

  void reportRuntimeIssue({required bool stalled, required String message}) {
    if (disposed) return;
    Future.microtask(() {
      if (disposed) return;
      final notifier = ref.read(syncRuntimeStatusProvider.notifier);
      if (stalled) {
        notifier.reportStalled(message);
      } else {
        notifier.reportError(message);
      }
    });
  }

  final authState = ref.watch(appAuthStateProvider);
  if (authState.isAuthenticated) {
    try {
      final worker = ref.watch(outboxRetryWorkerProvider);
      worker.startPeriodicSync();
      final user = authState.user;
      if (user != null) {
        final pullService = ref.read(cloudPullServiceProvider);
        var isPulling = false;
        Future<void> pull() async {
          if (disposed || isPulling || pullService.isPulling) return;
          isPulling = true;
          try {
            final result = await pullService.pullAndReplay(dealerId: user.id);
            if (disposed) return;
            if (result.isSuccess) {
              ref.read(syncRuntimeStatusProvider.notifier).reportHealthy();
            } else if (ref.read(connectivityServiceProvider).isOnline &&
                result.errorMessage != null) {
              developer.log(
                SecurityLogSanitizer.sanitize(
                  'Periodic cloud pull failed: ${result.errorMessage}',
                ),
                name: 'SyncProviders',
              );
              ref
                  .read(syncRuntimeStatusProvider.notifier)
                  .reportStalled(result.errorMessage!);
            }
          } catch (e, st) {
            final sanitized = SecurityLogSanitizer.sanitize(
              'Periodic cloud pull threw an unexpected error: $e',
            );
            developer.log(
              sanitized,
              name: 'SyncProviders',
              error: SecurityLogSanitizer.sanitize('$e'),
              stackTrace: st,
            );
            reportRuntimeIssue(stalled: false, message: sanitized);
          } finally {
            isPulling = false;
          }
        }

        unawaited(pull());
        final timer = Timer.periodic(
          const Duration(seconds: 30),
          (_) => unawaited(pull()),
        );
        ref.onDispose(timer.cancel);
      }
    } catch (e, st) {
      final sanitized = SecurityLogSanitizer.sanitize(
        'Failed to start background sync: $e',
      );
      developer.log(
        sanitized,
        name: 'SyncProviders',
        error: SecurityLogSanitizer.sanitize('$e'),
        stackTrace: st,
      );
      reportRuntimeIssue(stalled: true, message: sanitized);
    }
  } else {
    try {
      ref.read(outboxRetryWorkerProvider).stopPeriodicSync();
    } catch (e, st) {
      final sanitized = SecurityLogSanitizer.sanitize(
        'Failed to stop background sync: $e',
      );
      developer.log(
        sanitized,
        name: 'SyncProviders',
        error: SecurityLogSanitizer.sanitize('$e'),
        stackTrace: st,
      );
      reportRuntimeIssue(stalled: true, message: sanitized);
    }
  }
});
