import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../../authentication/providers/auth_state_provider.dart';
import '../../settings/providers/settings_providers.dart';
import '../models/postgres_backup_models.dart';
import '../services/isolated_restore_service.dart';
import '../services/postgres_backup_service.dart';
import '../services/postgres_backup_storage_adapter.dart';

/// Provider for independent PostgreSQL backup storage adapter.
final postgresBackupStorageAdapterProvider =
    Provider<PostgresBackupStorageAdapter>((ref) {
      try {
        final client = ref.watch(supabaseClientProvider);
        return SupabaseStoragePostgresBackupAdapter(client: client);
      } catch (_) {
        return InMemoryPostgresBackupStorageAdapter();
      }
    });

/// Provider for independent PostgreSQL backup service (CT-086).
final postgresBackupServiceProvider = Provider<PostgresBackupService>((ref) {
  final storageAdapter = ref.watch(postgresBackupStorageAdapterProvider);
  final db = ref.watch(appDatabaseProvider);

  dynamic client;
  try {
    client = ref.watch(supabaseClientProvider);
  } catch (_) {
    client = null;
  }

  return PostgresBackupService(
    storageAdapter: storageAdapter,
    supabaseClient: client,
    appDatabase: db,
  );
});

/// Provider for isolated sandbox restore verification service (CT-086).
final isolatedRestoreServiceProvider = Provider<IsolatedRestoreService>((ref) {
  return const IsolatedRestoreService();
});

/// Provider for listing available independent PostgreSQL remote snapshots.
final postgresSnapshotsListProvider =
    AsyncNotifierProvider<
      PostgresSnapshotsNotifier,
      List<PostgresBackupSnapshot>
    >(PostgresSnapshotsNotifier.new);

class PostgresSnapshotsNotifier
    extends AsyncNotifier<List<PostgresBackupSnapshot>> {
  @override
  Future<List<PostgresBackupSnapshot>> build() async {
    final service = ref.watch(postgresBackupServiceProvider);
    final dealerId =
        ref.watch(appAuthStateProvider).user?.id ??
        ref.watch(dealerProfileProvider).valueOrNull?.id;
    if (dealerId == null) return [];

    return service.listSnapshots(dealerId: dealerId);
  }

  Future<void> refreshSnapshots() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final service = ref.read(postgresBackupServiceProvider);
      final dealerId =
          ref.read(appAuthStateProvider).user?.id ??
          ref.read(dealerProfileProvider).valueOrNull?.id;
      if (dealerId == null) throw StateError('Sign in to list cloud backups.');
      return service.listSnapshots(dealerId: dealerId);
    });
  }

  Future<PostgresBackupPackage> createSnapshot({
    String retentionTier = 'manual',
  }) async {
    state = const AsyncValue.loading();
    try {
      final service = ref.read(postgresBackupServiceProvider);
      final dealerId =
          ref.read(appAuthStateProvider).user?.id ??
          ref.read(dealerProfileProvider).valueOrNull?.id;
      if (dealerId == null) {
        throw StateError('Sign in to create a cloud backup.');
      }
      final db = ref.read(appDatabaseProvider);
      final profiles = await db.select(db.dealerProfiles).get();
      final businessName = profiles.isEmpty
          ? 'Dealer backup'
          : profiles.first.businessName;

      final package = await service.createSnapshot(
        dealerId: dealerId,
        dealerBusinessName: businessName,
        retentionTier: retentionTier,
      );
      final snapshots = await service.listSnapshots(dealerId: dealerId);
      state = AsyncValue.data(snapshots);
      return package;
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
      rethrow;
    }
  }
}

/// State notifier for isolated restore verification tests.
final isolatedRestoreExecutionProvider =
    StateNotifierProvider<
      IsolatedRestoreExecutionNotifier,
      AsyncValue<IsolatedRestoreVerificationResult?>
    >(IsolatedRestoreExecutionNotifier.new);

class IsolatedRestoreExecutionNotifier
    extends StateNotifier<AsyncValue<IsolatedRestoreVerificationResult?>> {
  IsolatedRestoreExecutionNotifier(this.ref)
    : super(const AsyncValue.data(null));

  final Ref ref;

  Future<IsolatedRestoreVerificationResult> testRestoreSnapshot(
    PostgresBackupSnapshot snapshot,
  ) async {
    state = const AsyncValue.loading();
    try {
      final service = ref.read(postgresBackupServiceProvider);
      final isolatedRestore = ref.read(isolatedRestoreServiceProvider);

      final package = await service.fetchSnapshot(
        dealerId: snapshot.dealerId,
        snapshotId: snapshot.snapshotId,
      );

      if (package == null) {
        throw StateError(
          'Snapshot package not found in independent remote storage.',
        );
      }

      final result = await isolatedRestore.testRestoreInIsolatedEnvironment(
        package: package,
      );
      state = AsyncValue.data(result);
      return result;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  void reset() {
    state = const AsyncValue.data(null);
  }
}
