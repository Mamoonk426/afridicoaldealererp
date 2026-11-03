import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/utils/validators.dart';
import 'login_provider.dart';

enum PasswordResetStep {
  requestCode,
  verifyCodeAndSetPassword,
}

class CustomPasswordResetState {
  const CustomPasswordResetState({
    this.email = '',
    this.token = '',
    this.newPassword = '',
    this.confirmPassword = '',
    this.step = PasswordResetStep.requestCode,
    this.isLoading = false,
    this.errorMessage,
    this.successMessage,
    this.cooldownSeconds = 0,
    this.isCompleted = false,
  });

  final String email;
  final String token;
  final String newPassword;
  final String confirmPassword;
  final PasswordResetStep step;
  final bool isLoading;
  final String? errorMessage;
  final String? successMessage;
  final int cooldownSeconds;
  final bool isCompleted;

  bool get isEmailValid => Validators.isValidEmail(email);

  bool get isOtpValid =>
      token.trim().length >= 6 && token.trim().length <= 8;

  bool get isPasswordValid =>
      newPassword.length >= 6 && newPassword == confirmPassword;

  bool get canResend => cooldownSeconds == 0 && !isLoading;

  CustomPasswordResetState copyWith({
    String? email,
    String? token,
    String? newPassword,
    String? confirmPassword,
    PasswordResetStep? step,
    bool? isLoading,
    String? errorMessage,
    String? successMessage,
    int? cooldownSeconds,
    bool? isCompleted,
    bool clearError = false,
    bool clearSuccess = false,
  }) {
    return CustomPasswordResetState(
      email: email ?? this.email,
      token: token ?? this.token,
      newPassword: newPassword ?? this.newPassword,
      confirmPassword: confirmPassword ?? this.confirmPassword,
      step: step ?? this.step,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
      cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

class CustomPasswordResetNotifier extends Notifier<CustomPasswordResetState> {
  Timer? _cooldownTimer;

  @override
  CustomPasswordResetState build() {
    ref.onDispose(() {
      _cooldownTimer?.cancel();
    });
    return const CustomPasswordResetState();
  }

  void setEmail(String value) {
    state = state.copyWith(email: value, clearError: true, clearSuccess: true);
  }

  void setToken(String value) {
    state = state.copyWith(token: value, clearError: true, clearSuccess: true);
  }

  void setNewPassword(String value) {
    state = state.copyWith(
      newPassword: value,
      clearError: true,
      clearSuccess: true,
    );
  }

  void setConfirmPassword(String value) {
    state = state.copyWith(
      confirmPassword: value,
      clearError: true,
      clearSuccess: true,
    );
  }

  void setStep(PasswordResetStep step) {
    state = state.copyWith(step: step, clearError: true, clearSuccess: true);
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    state = state.copyWith(cooldownSeconds: seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.cooldownSeconds <= 1) {
        timer.cancel();
        state = state.copyWith(cooldownSeconds: 0);
      } else {
        state = state.copyWith(cooldownSeconds: state.cooldownSeconds - 1);
      }
    });
  }

  /// Sends 6-digit recovery OTP natively via Supabase Auth (CT-017).
  Future<bool> sendOtp() async {
    if (!state.isEmailValid) {
      state = state.copyWith(
        errorMessage: 'Please enter a valid email address.',
      );
      return false;
    }

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final authService = ref.read(authenticationServiceProvider);
      // Native Supabase Auth reset password call without deep-link redirect
      await authService.sendPasswordResetEmail(email: state.email);
      _startCooldown(60);
      state = state.copyWith(
        isLoading: false,
        step: PasswordResetStep.verifyCodeAndSetPassword,
        successMessage:
            'A recovery code has been sent to ${state.email}.',
      );
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to send recovery code: $e',
      );
      return false;
    }
  }

  /// Resends the recovery OTP code if cooldown has expired.
  Future<bool> resendOtp() async {
    if (!state.canResend) return false;
    return sendOtp();
  }

  /// Verifies recovery OTP and immediately updates password sequentially.
  Future<bool> verifyAndResetPassword() async {
    if (!state.isOtpValid) {
      state = state.copyWith(
        errorMessage: 'Please enter a valid numeric recovery code.',
      );
      return false;
    }
    if (state.newPassword.length < 6) {
      state = state.copyWith(
        errorMessage: 'Password must be at least 6 characters long.',
      );
      return false;
    }
    if (state.newPassword != state.confirmPassword) {
      state = state.copyWith(errorMessage: 'Passwords do not match.');
      return false;
    }

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final authService = ref.read(authenticationServiceProvider);
      await authService.verifyRecoveryOtpAndUpdatePassword(
        email: state.email,
        token: state.token,
        newPassword: state.newPassword,
      );
      // Clean up session if signed in so user logs in cleanly with new credentials
      try {
        await authService.signOut();
      } catch (_) {}

      state = state.copyWith(
        isLoading: false,
        isCompleted: true,
        successMessage: 'Password updated successfully. Please log in.',
      );
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to reset password: $e',
      );
      return false;
    }
  }
}

final customPasswordResetProvider =
    NotifierProvider<CustomPasswordResetNotifier, CustomPasswordResetState>(
      CustomPasswordResetNotifier.new,
    );
