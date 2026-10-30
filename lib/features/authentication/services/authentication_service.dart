import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_client/auth/supabase_auth_service.dart';

/// Application authentication service coordinating Supabase session and owner authentication.
class AuthenticationService {
  AuthenticationService(SupabaseClient client)
    : _authService = SupabaseAuthService(client);
  AuthenticationService.withAuthService(this._authService);

  final SupabaseAuthService _authService;

  Stream<AuthState> get onAuthStateChange => _authService.authStateChanges;

  User? get currentUser => _authService.currentUser;

  Session? get currentSession => _authService.currentSession;

  bool get isAuthenticated => _authService.hasValidSession;

  Future<User> signIn({required String email, required String password}) {
    return _authService.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() {
    return _authService.signOut();
  }

  /// Sends a password reset email via Supabase Auth (CT-017).
  Future<void> sendPasswordResetEmail({
    required String email,
    String? redirectTo,
  }) {
    return _authService.resetPasswordForEmail(
      email: email,
      redirectTo: redirectTo,
    );
  }

  /// Updates the user's password in Supabase Auth (CT-017).
  Future<User> updatePassword({required String newPassword}) {
    return _authService.updatePassword(newPassword: newPassword);
  }

  Future<Session?> refreshSession() {
    return _authService.refreshSession();
  }
}
