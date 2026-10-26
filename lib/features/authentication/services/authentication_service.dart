import 'package:supabase_flutter/supabase_flutter.dart';

class AuthenticationService {
  const AuthenticationService(this._client);

  final SupabaseClient _client;

  Future<User> signIn({required String email, required String password}) async {
    final response = await _client.auth.signInWithPassword(email: email.trim(), password: password);
    final user = response.user;
    if (user == null) throw const AuthException('Unable to sign in with these credentials.');
    return user;
  }
}
