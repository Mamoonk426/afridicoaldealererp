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
      throw const AuthException(
        'Unable to authenticate with provided credentials.',
      );
    }
    return user;
  }

  /// Signs out of the current Supabase session.
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// Sends a password reset email to [email] via Supabase Auth (CT-017).
  Future<void> resetPasswordForEmail({
    required String email,
    String? redirectTo,
  }) async {
    await _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: redirectTo,
    );
  }

  /// Exchanges a PKCE recovery code or URL token for a valid session (CT-017).
  Future<AuthSessionUrlResponse> exchangeRecoveryCode(
    String codeOrUrl, {
    String? email,
  }) async {
    final trimmed = codeOrUrl.trim();
    String code = trimmed;
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.queryParameters.containsKey('code')) {
      code = uri.queryParameters['code']!;
    }

    try {
      return await _client.auth.exchangeCodeForSession(code);
    } catch (_) {
      if (email != null && email.isNotEmpty) {
        final otpResponse = await _client.auth.verifyOTP(
          email: email.trim(),
          token: code,
          type: OtpType.recovery,
        );
        if (otpResponse.session == null) {
          throw const AuthException(
            'No active session returned after recovery verification',
          );
        }
        return AuthSessionUrlResponse(
          session: otpResponse.session!,
          redirectType: 'recovery',
        );
      }
      rethrow;
    }
  }

  /// Updates the current authenticated user's password in Supabase Auth (CT-017).
  Future<User> updatePassword({required String newPassword}) async {
    final response = await _client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
    final user = response.user;
    if (user == null) {
      throw const AuthException('Failed to update password on Supabase Auth.');
    }
    return user;
  }

  /// Verifies a recovery OTP or token and updates user's password sequentially (CT-017).
  Future<User> verifyRecoveryOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    final cleanToken = token.trim();
    final cleanEmail = email.trim();

    AuthResponse? res;
    // Try verifyOTP with OtpType.recovery
    try {
      res = await _client.auth.verifyOTP(
        email: cleanEmail,
        token: cleanToken,
        type: OtpType.recovery,
      );
    } catch (_) {
      // If recovery type failed, try with OtpType.email as fallback
      try {
        res = await _client.auth.verifyOTP(
          email: cleanEmail,
          token: cleanToken,
          type: OtpType.email,
        );
      } catch (_) {
        // Fallback to exchangeCodeForSession if token is a PKCE auth code
        try {
          final urlRes = await _client.auth.exchangeCodeForSession(cleanToken);
          res = AuthResponse(
            session: urlRes.session,
            user: urlRes.session.user,
          );
        } catch (_) {
          rethrow;
        }
      }
    }

    if (res.session == null) {
      throw const AuthException('Invalid or expired recovery code.');
    }

    final updateRes = await _client.auth.updateUser(
      UserAttributes(password: newPassword.trim()),
    );
    final user = updateRes.user;
    if (user == null) {
      throw const AuthException('Failed to update password on Supabase Auth.');
    }
    return user;
  }

  /// Refreshes the active session token if possible.
  Future<Session?> refreshSession() async {
    final response = await _client.auth.refreshSession();
    return response.session;
  }
}
