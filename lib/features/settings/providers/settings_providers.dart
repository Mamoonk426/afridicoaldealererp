import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart' hide DealerProfile;
import '../../../core/identity/identity_providers.dart';
import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../models/dealer_profile.dart';
import '../services/dealer_profile_service.dart';

export '../models/dealer_profile.dart';
export '../services/dealer_profile_service.dart';

/// Provider for [DealerProfileService].
final dealerProfileServiceProvider = Provider<DealerProfileService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final uuidService = ref.watch(uuidServiceProvider);
  final supabase = ref.watch(supabaseClientProvider);
  return DealerProfileService(
    database: db,
    uuidService: uuidService,
    supabaseClient: supabase,
  );
});

/// Async notifier managing the active [DealerProfile].
class DealerProfileNotifier extends AsyncNotifier<DealerProfile> {
  @override
  FutureOr<DealerProfile> build() {
    return ref.watch(dealerProfileServiceProvider).getProfile();
  }

  Future<void> updateProfile({
    required String businessName,
    String? contactPhone,
    String? address,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final service = ref.read(dealerProfileServiceProvider);
      return service.updateProfile(
        businessName: businessName,
        contactPhone: contactPhone,
        address: address,
      );
    });
  }
}

/// Provider exposing the reactive dealer business profile state.
final dealerProfileProvider =
    AsyncNotifierProvider<DealerProfileNotifier, DealerProfile>(
      DealerProfileNotifier.new,
    );
