import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/accounting/period_management_service.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/unit_of_work.dart';
import '../../../core/identity/identity_providers.dart';
import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../../../core/types/business_date.dart';
import '../services/opening_balance_service.dart';

export '../models/opening_balance_models.dart';
export '../services/opening_balance_service.dart';

/// Provider for OpeningBalanceService (CT-054).
final openingBalanceServiceProvider = Provider<OpeningBalanceService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final uuid = ref.watch(uuidServiceProvider);
  final uow = ref.watch(unitOfWorkProvider);
  final period = ref.watch(periodManagementServiceProvider);
  final supabase = ref.watch(supabaseClientProvider);

  return OpeningBalanceService(
    db: db,
    unitOfWork: uow,
    uuidService: uuid,
    periodService: period,
    dealerId: supabase.auth.currentUser?.id,
  );
});

/// Reactive provider checking whether go-live opening balances are established.
final isGoLiveConfiguredProvider = FutureProvider<bool>((ref) {
  return ref.watch(openingBalanceServiceProvider).isGoLiveConfigured();
});

/// Reactive provider retrieving the global go-live cutoff date.
final goLiveDateProvider = FutureProvider<BusinessDate?>((ref) {
  return ref.watch(openingBalanceServiceProvider).getGoLiveDate();
});
