import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/financial_operation_rpc_service.dart';
import '../services/supabase_service.dart';

final supabaseServiceProvider = Provider<SupabaseService>(
  (ref) => SupabaseService(),
);

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => ref.watch(supabaseServiceProvider).client,
);

final financialOperationRpcServiceProvider =
    Provider<FinancialOperationRpcService?>((ref) {
      try {
        final client = ref.watch(supabaseClientProvider);
        return FinancialOperationRpcService(client);
      } catch (_) {
        return null;
      }
    });
