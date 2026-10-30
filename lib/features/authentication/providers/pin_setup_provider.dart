import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/pin_storage_service.dart';
import 'auth_state_provider.dart';

final pinStorageServiceProvider = Provider<PinStorageService>((ref) {
  return PinStorageService();
});

final pinEnrollmentProvider = FutureProvider<bool>((ref) {
  return ref.read(pinStorageServiceProvider).hasEnrolledPin();
});

class PinSetupState {
  const PinSetupState({
    this.createPin = '',
    this.confirmPin = '',
    this.isSaving = false,
    this.errorMessage,
  });

  final String createPin;
  final String confirmPin;
  final bool isSaving;
  final String? errorMessage;

  bool get isValid =>
      RegExp(r'^\d{6}$').hasMatch(createPin) && createPin == confirmPin;

  PinSetupState copyWith({
    String? createPin,
    String? confirmPin,
    bool? isSaving,
    String? errorMessage,
    bool clearError = false,
  }) => PinSetupState(
    createPin: createPin ?? this.createPin,
    confirmPin: confirmPin ?? this.confirmPin,
    isSaving: isSaving ?? this.isSaving,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );
}

class PinSetupNotifier extends Notifier<PinSetupState> {
  @override
  PinSetupState build() => const PinSetupState();

  void setCreatePin(String value) =>
      state = state.copyWith(createPin: value, clearError: true);

  void setConfirmPin(String value) =>
      state = state.copyWith(confirmPin: value, clearError: true);

  void setErrorMessage(String message) =>
      state = state.copyWith(errorMessage: message);

  void reset() => state = const PinSetupState();

  Future<bool> savePin() async {
    developer.log(
      'Attempting savePin: length=${state.createPin.length}, isValid=${state.isValid}',
      name: 'PinSetup',
    );
    if (!state.isValid) {
      developer.log(
        'PIN is invalid (length or mismatch). length=${state.createPin.length}',
        name: 'PinSetup',
        error: 'Validation failed',
      );
      return false;
    }
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref.read(pinStorageServiceProvider).savePin(state.createPin);
      developer.log(
        'PIN saved successfully in secure storage.',
        name: 'PinSetup',
      );
      ref.invalidate(pinEnrollmentProvider);
      ref.read(appAuthStateProvider.notifier).setPinEnrolled(enrolled: true);
      state = state.copyWith(isSaving: false);
      return true;
    } catch (e, stackTrace) {
      developer.log(
        'Error saving PIN to secure storage: $e',
        name: 'PinSetup',
        error: e,
        stackTrace: stackTrace,
      );
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Unable to save PIN securely ($e). Please try again.',
      );
      return false;
    }
  }
}

final pinSetupProvider = NotifierProvider<PinSetupNotifier, PinSetupState>(
  PinSetupNotifier.new,
);
