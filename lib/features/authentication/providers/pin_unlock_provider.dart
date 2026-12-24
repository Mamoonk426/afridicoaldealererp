import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/security/pin_storage_service.dart';
import 'auth_state_provider.dart';
import 'login_provider.dart';
import 'pin_setup_provider.dart';

class PinUnlockState {
  const PinUnlockState({
    this.enteredPin = '',
    this.lockoutRemaining = Duration.zero,
    this.failedAttempts = 0,
    this.errorMessage,
    this.isVerifying = false,
    this.needsRecovery = false,
  });

  final String enteredPin;
  final Duration lockoutRemaining;
  final int failedAttempts;
  final String? errorMessage;
  final bool isVerifying;
  final bool needsRecovery;

  bool get isLockedOut => lockoutRemaining > Duration.zero;

  PinUnlockState copyWith({
    String? enteredPin,
    Duration? lockoutRemaining,
    int? failedAttempts,
    String? errorMessage,
    bool? isVerifying,
    bool? needsRecovery,
    bool clearError = false,
  }) => PinUnlockState(
    enteredPin: enteredPin ?? this.enteredPin,
    lockoutRemaining: lockoutRemaining ?? this.lockoutRemaining,
    failedAttempts: failedAttempts ?? this.failedAttempts,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    isVerifying: isVerifying ?? this.isVerifying,
    needsRecovery: needsRecovery ?? this.needsRecovery,
  );
}

class PinUnlockNotifier extends Notifier<PinUnlockState> {
  Timer? _countdownTimer;

  @override
  PinUnlockState build() {
    ref.onDispose(() {
      _countdownTimer?.cancel();
    });
    // Check initial lockout state
    Future.microtask(_initStatus);
    return const PinUnlockState();
  }

  Future<void> _initStatus() async {
    final service = ref.read(pinStorageServiceProvider);
    final remaining = await service.getRemainingLockout();
    final attempts = await service.getFailedAttempts();
    if (remaining > Duration.zero) {
      _startCountdown(remaining);
    } else {
      state = state.copyWith(
        failedAttempts: attempts,
        lockoutRemaining: Duration.zero,
      );
    }
  }

  void addDigit(String digit) {
    if (state.isLockedOut ||
        state.needsRecovery ||
        state.enteredPin.length >= 6) {
      return;
    }
    state = state.copyWith(
      enteredPin: '${state.enteredPin}$digit',
      clearError: true,
    );
  }

  void removeDigit() {
    if (state.isLockedOut || state.needsRecovery || state.enteredPin.isEmpty) {
      return;
    }
    state = state.copyWith(
      enteredPin: state.enteredPin.substring(0, state.enteredPin.length - 1),
      clearError: true,
    );
  }

  void clear() {
    state = state.copyWith(enteredPin: '', clearError: true);
  }

  Future<PinVerificationResult> verify() async {
    if (state.isVerifying) {
      return PinVerificationResult.incorrect;
    }
    if (state.isLockedOut ||
        state.needsRecovery ||
        state.enteredPin.length != 6) {
      return PinVerificationResult.incorrect;
    }
    state = state.copyWith(isVerifying: true, clearError: true);
    try {
      final service = ref.read(pinStorageServiceProvider);
      final result = await service.verifyPin(state.enteredPin);

      if (result == PinVerificationResult.notEnrolled) {
        state = state.copyWith(
          isVerifying: false,
          enteredPin: '',
          needsRecovery: true,
          errorMessage:
              'Saved PIN data could not be read. Please recover your PIN with your account password.',
        );
        return PinVerificationResult.notEnrolled;
      }

      // Do not perform additional storage reads after a successful verification.
      // The storage service has already reset the failed-attempt counter.
      if (result == PinVerificationResult.success) {
        _countdownTimer?.cancel();
        state = state.copyWith(
          isVerifying: false,
          enteredPin: '',
          failedAttempts: 0,
          lockoutRemaining: Duration.zero,
          needsRecovery: false,
          clearError: true,
        );
        return PinVerificationResult.success;
      }

      if (result == PinVerificationResult.lockedOut) {
        final remaining = await service.getRemainingLockout();
        _startCountdown(remaining);
        state = state.copyWith(
          isVerifying: false,
          enteredPin: '',
          failedAttempts: 5,
          errorMessage: 'Locked out after 5 incorrect attempts.',
        );
        return PinVerificationResult.lockedOut;
      }

      final attempts = await service.getFailedAttempts();
      final remainingAttempts = (PinStorageService.maxFailedAttempts - attempts)
          .clamp(0, PinStorageService.maxFailedAttempts);
      state = state.copyWith(
        isVerifying: false,
        enteredPin: '',
        failedAttempts: attempts,
        errorMessage: 'Incorrect PIN. $remainingAttempts attempts remaining.',
      );
      return PinVerificationResult.incorrect;
    } catch (_) {
      // A storage/platform failure is not evidence of an incorrect PIN.
      // Keep the attempt count unchanged and show an actionable error.
      state = state.copyWith(
        isVerifying: false,
        enteredPin: '',
        errorMessage:
            'PIN could not be verified because secure storage is unavailable. Please try again. If this continues, sign in with your account password.',
      );
      return PinVerificationResult.incorrect;
    }
  }

  /// Recovers device from lockout via online Supabase password authentication (CT-016).
  /// On successful authentication:
  /// - Resets failed attempts and lockout in secure storage.
  /// - Clears local PIN so user can enroll a fresh PIN.
  /// - Cancels lockout countdown.
  Future<bool> recoverWithOnlineCredentials({
    required String email,
    required String password,
  }) async {
    try {
      final authService = ref.read(authenticationServiceProvider);
      await authService.signIn(email: email, password: password);

      final pinService = ref.read(pinStorageServiceProvider);
      await pinService.resetLockout();
      await pinService.clearPin();

      _countdownTimer?.cancel();
      state = state.copyWith(
        enteredPin: '',
        failedAttempts: 0,
        lockoutRemaining: Duration.zero,
        needsRecovery: false,
        clearError: true,
      );

      final authNotifier = ref.read(appAuthStateProvider.notifier);
      authNotifier.setPinEnrolled(enrolled: false);
      return true;
    } on AuthException catch (e) {
      state = state.copyWith(errorMessage: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Authentication failed: $e');
      return false;
    }
  }

  void _startCountdown(Duration initialRemaining) {
    _countdownTimer?.cancel();
    state = state.copyWith(lockoutRemaining: initialRemaining, enteredPin: '');

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final next = state.lockoutRemaining - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        timer.cancel();
        state = state.copyWith(
          lockoutRemaining: Duration.zero,
          failedAttempts: 0,
          clearError: true,
        );
      } else {
        state = state.copyWith(lockoutRemaining: next);
      }
    });
  }
}

final pinUnlockProvider = NotifierProvider<PinUnlockNotifier, PinUnlockState>(
  PinUnlockNotifier.new,
);
