import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/authentication/providers/auth_state_provider.dart';
import '../../database/app_database.dart';
import '../../identity/identity_providers.dart';
import '../../supabase_client/providers/supabase_providers.dart';
import '../services/cloud_pull_service.dart';
import '../services/fresh_install_recovery_service.dart';

final recoveryProgressProvider = StateProvider<int>((ref) => 0);

final freshInstallRecoveryServiceProvider =
    Provider<FreshInstallRecoveryService>((ref) {
      final db = ref.watch(appDatabaseProvider);
      return FreshInstallRecoveryService(
        db: db,
        cloudSource: SupabaseRecoveryCloudSource(
          ref.watch(supabaseClientProvider),
        ),
        pullService: ref.watch(cloudPullServiceProvider),
        pullClient: ref.watch(cloudPullClientProvider),
        enrollmentService: ref.watch(deviceEnrollmentServiceProvider),
      );
    });

final freshInstallRecoveryProvider = FutureProvider<FreshInstallRecoveryResult>(
  (ref) async {
    final dealerId = ref.watch(appAuthStateProvider).user?.id;
    if (dealerId == null) {
      final db = ref.watch(appDatabaseProvider);
      final hasLocalData =
          (await db.select(db.dealerProfiles).get()).isNotEmpty ||
          (await db.select(db.deals).get()).isNotEmpty ||
          (await db.select(db.syncOutbox).get()).isNotEmpty;
      if (!hasLocalData) {
        throw StateError('Sign in online to recover this installation.');
      }
      return const FreshInstallRecoveryResult(
        RecoveryDisposition.existingLocalData,
        0,
      );
    }
    return ref
        .watch(freshInstallRecoveryServiceProvider)
        .recover(
          dealerId: dealerId,
          onProgress: (applied) =>
              ref.read(recoveryProgressProvider.notifier).state = applied,
        );
  },
);
