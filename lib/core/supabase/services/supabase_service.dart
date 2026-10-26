import 'package:supabase_flutter/supabase_flutter.dart';

import '../client/supabase_environment.dart';

import 'dart:developer' as dev;

class SupabaseService {
  Future<SupabaseClient> initialize() async {
    // if (Supabase.instance.isInitialized) return Supabase.instance.client;
    final url = SupabaseEnvironment.url;
    final publishableKey = SupabaseEnvironment.publishableKey;
    if (url.isEmpty || publishableKey.isEmpty) {
      throw StateError(
        'SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY are required.',
      );
    }

    try {
      await Supabase.initialize(url: url, publishableKey: publishableKey);
    } catch (e) {
      dev.log(e.toString());
    }
    return Supabase.instance.client;
  }

  SupabaseClient get client {
    if (!Supabase.instance.isInitialized) {
      throw StateError(
        'SupabaseService.initialize() must be called before accessing the client.',
      );
    }
    return Supabase.instance.client;
  }
}
