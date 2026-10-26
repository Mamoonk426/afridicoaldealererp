import 'package:flutter_dotenv/flutter_dotenv.dart';

abstract final class SupabaseEnvironment {
  static Future<void> load() => dotenv.load(fileName: '.env');

  static String get url => dotenv.env['SUPABASE_URL'] ?? '';

  static String get publishableKey => dotenv.env['SUPABASE_PUBLISHABLE_KEY'] ?? dotenv.env['SUPABASE_ANON_KEY'] ?? '';

  /// Backward-compatible alias for Supabase client initialization APIs.
  static String get anonKey => publishableKey;
}
