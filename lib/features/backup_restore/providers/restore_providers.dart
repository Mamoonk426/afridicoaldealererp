import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/identity/identity_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../models/restore_models.dart';
import '../services/database_restore_service.dart';
import '../services/restore_reconciliation_service.dart';
import 'backup_restore_providers.dart';

export '../models/restore_reconciliation_models.dart';
export '../services/restore_reconciliation_service.dart';

/// Provider for RestoreReconciliationService (CT-088).
final restoreReconciliationServiceProvider =
    Provider<RestoreReconciliationService>((ref) {
      final db = ref.watch(appDatabaseProvider);
      final uuid = ref.watch(uuidServiceProvider);
      return RestoreReconciliationService(database: db, uuidService: uuid);
    });

/// Provider for DatabaseRestoreService (CT-087 / CT-088).
final databaseRestoreServiceProvider = Provider<DatabaseRestoreService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final validation = ref.watch(backupValidationServiceProvider);
  final export = ref.watch(backupExportServiceProvider);
  final reconciliation = ref.watch(restoreReconciliationServiceProvider);

  return DatabaseRestoreService(
    database: db,
    validationService: validation,
    exportService: export,
    reconciliationService: reconciliation,
  );
});

/// Computes impact preview for a given validated backup package.
final restoreImpactProvider =
    FutureProvider.family<RestoreImpactPreview, BackupPackage>((
      ref,
      package,
    ) async {
      final service = ref.watch(databaseRestoreServiceProvider);
      final profileAsync = ref.watch(dealerProfileProvider);
      final dealerProfile =
          profileAsync.valueOrNull ??
          await ref.watch(dealerProfileProvider.future);
      final currentDealerId =
          dealerProfile?.id ?? '00000000-0000-4000-8000-000000000001';
      final currentBusinessName =
          dealerProfile?.businessName ?? 'Afridi Coal Traders';

      return service.calculateImpact(
        package: package,
        currentDealerId: currentDealerId,
        currentDealerBusinessName: currentBusinessName,
      );
    });

/// StateNotifier managing atomic database restore execution.
final restoreExecutionStateProvider =
    StateNotifierProvider<
      RestoreExecutionNotifier,
      AsyncValue<RestoreExecutionResult?>
    >(RestoreExecutionNotifier.new);

class RestoreExecutionNotifier
    extends StateNotifier<AsyncValue<RestoreExecutionResult?>> {
  RestoreExecutionNotifier(this.ref) : super(const AsyncValue.data(null));

  final Ref ref;

  Future<RestoreExecutionResult> executeRestore({
    required BackupPackage package,
    required bool userConfirmed,
  }) async {
    state = const AsyncValue.loading();
    try {
      final service = ref.read(databaseRestoreServiceProvider);
      final dealerProfile = ref.read(dealerProfileProvider).valueOrNull;
      final currentDealerId =
          dealerProfile?.id ?? '00000000-0000-4000-8000-000000000001';

      final result = await service.executeRestore(
        package: package,
        currentDealerId: currentDealerId,
        userConfirmed: userConfirmed,
      );

      // Invalidate relevant providers after database replacement
      ref.invalidate(dealerProfileProvider);
      ref.invalidate(backupExportStateProvider);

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
