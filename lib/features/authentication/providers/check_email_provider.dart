import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_state_provider.dart';
import 'forgot_password_provider.dart';
import 'login_provider.dart';

class CheckEmailState {
  const CheckEmailState({
    this.isResending = false,
    this.resendCount = 0,
    this.isVerifying = false,
    this.errorMessage,
  });

  final bool isResending;
  final int resendCount;
  final bool isVerifying;
  final String? errorMessage;

  CheckEmailState copyWith({
    bool? isResending,
    int? resendCount,
    bool? isVerifying,
    String? errorMessage,
    bool clearError = false,
  }) => CheckEmailState(
    isResending: isResending ?? this.isResending,
    resendCount: resendCount ?? this.resendCount,
    isVerifying: isVerifying ?? this.isVerifying,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
  );
}

class CheckEmailNotifier extends Notifier<CheckEmailState> {
  @override
  CheckEmailState build() => const CheckEmailState();

  Future<void> resend() async {
    if (state.isResending) return;
    state = state.copyWith(isResending: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    state = state.copyWith(
      isResending: false,
      resendCount: state.resendCount + 1,
    );
  }

  /// Exchanges manual PKCE recovery code or URL from email (CT-017).
  Future<bool> verifyRecoveryCode(String codeOrUrl) async {
    final trimmed = codeOrUrl.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Please enter a recovery code or URL.',
      );
      return false;
    }
    state = state.copyWith(isVerifying: true, clearError: true);
    try {
      final authService = ref.read(authenticationServiceProvider);
      final email = ref.read(forgotPasswordProvider).email;
      final response = await authService.exchangeRecoveryCode(
        trimmed,
        email: email.isNotEmpty ? email : null,
      );
      ref
          .read(appAuthStateProvider.notifier)
          .setPasswordRecovery(
            user: response.session.user,
            session: response.session,
          );
      state = state.copyWith(isVerifying: false);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(isVerifying: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isVerifying: false,
        errorMessage: 'Invalid recovery code: $e',
      );
      return false;
    }
  }
}

final checkEmailProvider =
    NotifierProvider<CheckEmailNotifier, CheckEmailState>(
      CheckEmailNotifier.new,
    );
