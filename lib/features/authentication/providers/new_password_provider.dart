import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login_provider.dart';

class NewPasswordState {
  const NewPasswordState({
    this.password = '',
    this.confirmPassword = '',
    this.isSubmitting = false,
    this.errorMessage,
    this.isSuccess = false,
  });

  final String password;
  final String confirmPassword;
  final bool isSubmitting;
  final String? errorMessage;
  final bool isSuccess;

  bool get isValid => password.length >= 8 && password == confirmPassword;

  NewPasswordState copyWith({
    String? password,
    String? confirmPassword,
    bool? isSubmitting,
    String? errorMessage,
    bool? isSuccess,
    bool clearError = false,
  }) =>
      NewPasswordState(
        password: password ?? this.password,
        confirmPassword: confirmPassword ?? this.confirmPassword,
        isSubmitting: isSubmitting ?? this.isSubmitting,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        isSuccess: isSuccess ?? this.isSuccess,
      );
}

class NewPasswordNotifier extends Notifier<NewPasswordState> {
  @override
  NewPasswordState build() => const NewPasswordState();

  void setPassword(String value) => state = state.copyWith(password: value, clearError: true);

  void setConfirmPassword(String value) => state = state.copyWith(confirmPassword: value, clearError: true);

  /// Submits genuine password update request to Supabase Auth (CT-017).
  Future<bool> submit() async {
    if (!state.isValid) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final authService = ref.read(authenticationServiceProvider);
      await authService.updatePassword(newPassword: state.password);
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
        errorMessage: 'Unable to update password: $e',
      );
      return false;
    }
  }
}

final newPasswordProvider = NotifierProvider<NewPasswordNotifier, NewPasswordState>(NewPasswordNotifier.new);
final newPasswordObscuredProvider = StateProvider<bool>((ref) => true);
final confirmPasswordObscuredProvider = StateProvider<bool>((ref) => true);
