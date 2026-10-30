import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../../../core/utils/validators.dart';
import '../services/authentication_service.dart';

class LoginFormState {
  const LoginFormState({
    this.email = '',
    this.password = '',
    this.rememberDevice = true,
    this.passwordObscured = true,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final String email;
  final String password;
  final bool rememberDevice;
  final bool passwordObscured;
  final bool isSubmitting;
  final String? errorMessage;

  bool get isValid => Validators.isValidEmail(email) && password.isNotEmpty;

  LoginFormState copyWith({
    String? email,
    String? password,
    bool? rememberDevice,
    bool? passwordObscured,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LoginFormState(
      email: email ?? this.email,
      password: password ?? this.password,
      rememberDevice: rememberDevice ?? this.rememberDevice,
      passwordObscured: passwordObscured ?? this.passwordObscured,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

class LoginFormNotifier extends Notifier<LoginFormState> {
  @override
  LoginFormState build() => const LoginFormState();

  void setEmail(String value) =>
      state = state.copyWith(email: value, clearError: true);

  void setPassword(String value) =>
      state = state.copyWith(password: value, clearError: true);

  void setRememberDevice(bool value) =>
      state = state.copyWith(rememberDevice: value);

  void togglePasswordVisibility() =>
      state = state.copyWith(passwordObscured: !state.passwordObscured);

  Future<bool> submit() async {
    if (!state.isValid) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await ref
          .read(authenticationServiceProvider)
          .signIn(email: state.email, password: state.password);
      state = state.copyWith(isSubmitting: false);
      return true;
    } on AuthException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: _friendlyAuthError(error),
      );
      return false;
    } on SocketException catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage:
            'Network connection failed. Please check your internet connection.',
      );
      return false;
    } catch (error) {
      final str = error.toString().toLowerCase();
      if (str.contains('socketexception') ||
          str.contains('clientexception') ||
          str.contains('connection failed')) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'Network connection failed. Please check your internet connection.',
        );
      } else {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'Unable to sign in right now. Please try again.',
        );
      }
      return false;
    }
  }

  String _friendlyAuthError(AuthException error) {
    final message = error.message.toLowerCase();
    if (message.contains('invalid login credentials')) {
      return 'Email or password is incorrect.';
    }
    if (message.contains('email not confirmed')) {
      return 'Please confirm your email before signing in.';
    }
    return error.message;
  }
}

final loginFormProvider = NotifierProvider<LoginFormNotifier, LoginFormState>(
  LoginFormNotifier.new,
);

final authenticationServiceProvider = Provider<AuthenticationService>(
  (ref) => AuthenticationService(ref.watch(supabaseClientProvider)),
);
