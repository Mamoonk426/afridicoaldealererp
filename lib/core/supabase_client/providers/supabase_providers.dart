import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../security/security_log_sanitizer.dart';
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
      } catch (e, st) {
        developer.log(
          SecurityLogSanitizer.sanitize(
            'Supabase client unavailable for FinancialOperationRpcService: $e',
          ),
          name: 'SupabaseProviders',
          error: SecurityLogSanitizer.sanitize('$e'),
          stackTrace: st,
        );
        return null;
      }
    });
