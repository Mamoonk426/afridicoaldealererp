import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Environment and credentials loader for Supabase client connection.
abstract final class SupabaseEnvironment {
  static Future<void> load({String fileName = '.env'}) async {
    try {
      await dotenv.load(fileName: fileName);
    } catch (e) {
      if (e is SecurityException) rethrow;
      // Allow running in test or container environments without physical .env file
    }
    validateSecurityInvariants();
  }

  static String get url => dotenv.env['SUPABASE_URL']?.trim() ?? '';

  static String get publishableKey =>
      dotenv.env['SUPABASE_PUBLISHABLE_KEY']?.trim() ??
      dotenv.env['SUPABASE_ANON_KEY']?.trim() ??
      '';

  /// Backward-compatible alias for Supabase client initialization APIs.
  static String get anonKey => publishableKey;

  /// Returns true if valid Supabase connection credentials are configured.
  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  /// Invariant: Never allow service_role keys to be loaded or bundled in the client.
  static void validateSecurityInvariants() {
    final serviceRole =
        dotenv.env['SUPABASE_SERVICE_ROLE_KEY'] ??
        dotenv.env['SERVICE_ROLE_KEY'];
    if (serviceRole != null && serviceRole.trim().isNotEmpty) {
      throw SecurityException(
        'SECURITY VIOLATION: SUPABASE_SERVICE_ROLE_KEY must NEVER be supplied to client application.',
      );
    }

    for (final entry in dotenv.env.entries) {
      if (entry.key.toLowerCase().contains('service_role') ||
          entry.value.toLowerCase().contains('service_role')) {
        throw SecurityException(
          'SECURITY VIOLATION: Service role credentials must NEVER be supplied to client application (${entry.key}).',
        );
      }
    }
  }
}

class SecurityException implements Exception {
  final String message;
  SecurityException(this.message);

  @override
  String toString() => message;
}
