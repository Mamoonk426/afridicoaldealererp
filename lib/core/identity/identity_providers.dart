import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../supabase_client/providers/supabase_providers.dart';
import 'device_enrollment_service.dart';
import 'device_installation.dart';
import 'operation_dedup_service.dart';
import 'uuid_service.dart';

export 'deal_number.dart';
export 'device_enrollment_service.dart';
export 'device_installation.dart';
export 'identifiers.dart';
export 'operation_dedup_service.dart';
export 'uuid_service.dart';

/// Provider for generating and validating RFC 4122 v4 UUIDs.
final uuidServiceProvider = Provider<UuidService>((ref) {
  return const UuidService();
});

/// Provider for operation deduplication and idempotency verification.
final operationDedupServiceProvider = Provider<OperationDedupService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return OperationDedupService(db);
});

/// Provider for device enrollment, provisioning, and deal sequence allocation.
final deviceEnrollmentServiceProvider = Provider<DeviceEnrollmentService>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  final uuidService = ref.watch(uuidServiceProvider);
  return DeviceEnrollmentService(
    database: db,
    uuidService: uuidService,
    supabaseClient: ref.watch(supabaseClientProvider),
  );
});

/// Future provider resolving the active device installation.
final currentDeviceProvider = FutureProvider<DeviceInstallation>((ref) async {
  final service = ref.watch(deviceEnrollmentServiceProvider);
  return service.getOrEnrollDevice();
});
