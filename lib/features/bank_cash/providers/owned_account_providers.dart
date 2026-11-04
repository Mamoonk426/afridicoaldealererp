import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/identity/identity_providers.dart';
import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../models/owned_account.dart';
import '../services/owned_account_service.dart';

final ownedAccountServiceProvider = Provider<OwnedAccountService>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return OwnedAccountService(
    database: ref.watch(appDatabaseProvider),
    uuidService: ref.watch(uuidServiceProvider),
    supabaseClient: supabase,
  );
});

final ownedAccountsStreamProvider = StreamProvider<List<OwnedAccount>>((ref) {
  return ref.watch(ownedAccountServiceProvider).watchAccounts();
});
