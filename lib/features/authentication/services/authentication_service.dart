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

  /// Exchanges a PKCE recovery code or URL token for a valid session (CT-017).
  Future<AuthSessionUrlResponse> exchangeRecoveryCode(
    String codeOrUrl, {
    String? email,
  }) {
    return _authService.exchangeRecoveryCode(codeOrUrl, email: email);
  }

  /// Updates the user's password in Supabase Auth (CT-017).
  Future<User> updatePassword({required String newPassword}) {
    return _authService.updatePassword(newPassword: newPassword);
  }

  /// Verifies 6-digit recovery OTP and updates password sequentially (CT-017).
  Future<User> verifyRecoveryOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) {
    return _authService.verifyRecoveryOtpAndUpdatePassword(
      email: email,
      token: token,
      newPassword: newPassword,
    );
  }

  Future<Session?> refreshSession() {
    return _authService.refreshSession();
  }
}
