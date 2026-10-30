import 'package:supabase_flutter/supabase_flutter.dart';

/// Service managing Supabase authentication, session persistence, and token lifecycle.
class SupabaseAuthService {
  const SupabaseAuthService(this._client);

  final SupabaseClient _client;

  /// Stream of Supabase authentication state changes.
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  /// The active authenticated user, or null if unauthenticated.
  User? get currentUser => _client.auth.currentUser;

  /// The active auth session, or null if no session is stored.
  Session? get currentSession => _client.auth.currentSession;

  /// Whether there is currently a valid, non-expired session.
  bool get hasValidSession {
    final session = currentSession;
    if (session == null) return false;
    return !session.isExpired;
  }

  /// Authenticates using email and password against Supabase Auth.
  /// Requires internet connectivity for first-time login.
  Future<User> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;
    if (user == null) {
      throw const AuthException('Unable to authenticate with provided credentials.');
    }
    return user;
  }

  /// Signs out of the current Supabase session.
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// Refreshes the active session token if possible.
  Future<Session?> refreshSession() async {
    final response = await _client.auth.refreshSession();
    return response.session;
  }
}
