import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/identity/identity_providers.dart';
import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../models/owned_account.dart';
import '../services/owned_account_service.dart';

const _fallbackDealerId = '00000000-0000-0000-0000-000000000001';

final ownedAccountServiceProvider = Provider<OwnedAccountService>((ref) {
  final userId =
      ref.watch(supabaseClientProvider).auth.currentUser?.id ??
      _fallbackDealerId;
  return OwnedAccountService(
    database: ref.watch(appDatabaseProvider),
    uuidService: ref.watch(uuidServiceProvider),
    dealerId: userId,
  );
});

final ownedAccountsStreamProvider = StreamProvider<List<OwnedAccount>>((ref) {
  return ref.watch(ownedAccountServiceProvider).watchAccounts();
});
