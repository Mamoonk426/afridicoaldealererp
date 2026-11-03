import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/validators.dart';
import 'login_provider.dart';

class ForgotPasswordState {
  const ForgotPasswordState({
    this.email = '',
    this.isSubmitting = false,
    this.errorMessage,
    this.isSuccess = false,
  });

  final String email;
  final bool isSubmitting;
  final String? errorMessage;
  final bool isSuccess;

  bool get isValid => Validators.isValidEmail(email);

  ForgotPasswordState copyWith({
    String? email,
    bool? isSubmitting,
    String? errorMessage,
    bool? isSuccess,
    bool clearError = false,
  }) => ForgotPasswordState(
    email: email ?? this.email,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    isSuccess: isSuccess ?? this.isSuccess,
  );
}

class ForgotPasswordNotifier extends Notifier<ForgotPasswordState> {
  @override
  ForgotPasswordState build() => const ForgotPasswordState();

  void setEmail(String value) =>
      state = state.copyWith(email: value, clearError: true);

  /// Submits genuine password reset request to Supabase Auth (CT-017).
  Future<bool> submit({String? redirectTo}) async {
    if (!state.isValid) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final authService = ref.read(authenticationServiceProvider);
      final redirectUrl = redirectTo ??
          (kIsWeb
              ? null
              : 'io.supabase.afridicoaldealererp://reset-callback/');
      await authService.sendPasswordResetEmail(
        email: state.email,
        redirectTo: redirectUrl,
      );
      state = state.copyWith(isSubmitting: false, isSuccess: true);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        isSuccess: false,
        errorMessage: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        isSuccess: false,
        errorMessage: 'Unable to send password reset email: $e',
      );
      return false;
    }
  }
}

final forgotPasswordProvider =
    NotifierProvider<ForgotPasswordNotifier, ForgotPasswordState>(
      ForgotPasswordNotifier.new,
    );
