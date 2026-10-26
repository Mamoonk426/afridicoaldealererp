import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_service.dart';

final supabaseServiceProvider = Provider<SupabaseService>(
  (ref) => SupabaseService(),
);

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => ref.watch(supabaseServiceProvider).client,
);
