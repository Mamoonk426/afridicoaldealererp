import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/identity/identity_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../../authentication/providers/auth_state_provider.dart';
import '../models/backup_package.dart';
import '../models/backup_validation_result.dart';
import '../services/backup_export_service.dart';
import '../services/backup_validation_service.dart';

export '../models/backup_manifest.dart';
export '../models/backup_package.dart';
export '../models/backup_payload.dart';
export '../models/backup_validation_result.dart';
export '../services/backup_export_service.dart';
export '../services/backup_validation_service.dart';

/// Provider for [BackupExportService].
final backupExportServiceProvider = Provider<BackupExportService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final uuid = ref.watch(uuidServiceProvider);
  final deviceEnrollment = ref.watch(deviceEnrollmentServiceProvider);
  return BackupExportService(
    database: db,
    uuidService: uuid,
    deviceEnrollmentService: deviceEnrollment,
  );
});

/// Provider for [BackupValidationService].
final backupValidationServiceProvider = Provider<BackupValidationService>((
  ref,
) {
  return const BackupValidationService();
});

/// Controller managing backup generation state.
class BackupExportNotifier extends AsyncNotifier<BackupPackage?> {
  @override
  BackupPackage? build() => null;

  /// Creates a fresh consistent point-in-time backup snapshot.
  Future<BackupPackage> triggerExport() async {
    state = const AsyncLoading();
    try {
      final service = ref.read(backupExportServiceProvider);
      final package = await service.createBackupPackage();
      state = AsyncData(package);
      return package;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }

  void reset() {
    state = const AsyncData(null);
  }
}

final backupExportStateProvider =
    AsyncNotifierProvider<BackupExportNotifier, BackupPackage?>(
      BackupExportNotifier.new,
    );

/// Controller managing backup validation inspection state.
class BackupValidationNotifier extends Notifier<BackupValidationResult?> {
  @override
  BackupValidationResult? build() => null;

  /// Performs dry-run validation against raw backup JSON string.
  BackupValidationResult validateRawJson(
    String rawJson, {
    bool enforceCurrentDealer = true,
  }) {
    final validator = ref.read(backupValidationServiceProvider);
    String? expectedDealerId;
    if (enforceCurrentDealer) {
      expectedDealerId =
          ref.read(appAuthStateProvider).user?.id ??
          ref.read(dealerProfileProvider).valueOrNull?.id;
    }

    final result = validator.validateJsonString(
      rawJson,
      expectedDealerId: expectedDealerId,
    );
    state = result;
    return result;
  }

  /// Performs dry-run validation on an existing [BackupPackage].
  BackupValidationResult validatePackage(
    BackupPackage package, {
    bool enforceCurrentDealer = true,
  }) {
    final validator = ref.read(backupValidationServiceProvider);
    String? expectedDealerId;
    if (enforceCurrentDealer) {
      expectedDealerId =
          ref.read(appAuthStateProvider).user?.id ??
          ref.read(dealerProfileProvider).valueOrNull?.id;
    }

    final result = validator.validatePackage(
      package,
      expectedDealerId: expectedDealerId,
    );
    state = result;
    return result;
  }

  void reset() {
    state = null;
  }
}

final backupValidationStateProvider =
    NotifierProvider<BackupValidationNotifier, BackupValidationResult?>(
      BackupValidationNotifier.new,
    );
