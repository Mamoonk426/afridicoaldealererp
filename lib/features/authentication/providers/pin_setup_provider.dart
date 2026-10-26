import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/security/pin_storage_service.dart';

final pinStorageServiceProvider = Provider<PinStorageService>((ref) {
  return PinStorageService();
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

  bool get isValid => createPin.length == 6 && createPin == confirmPin;

  PinSetupState copyWith({
    String? createPin,
    String? confirmPin,
    bool? isSaving,
    String? errorMessage,
    bool clearError = false,
  }) =>
      PinSetupState(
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

  Future<bool> savePin() async {
    if (!state.isValid) return false;
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      await ref.read(pinStorageServiceProvider).savePin(state.createPin);
      state = state.copyWith(isSaving: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Unable to save PIN securely. Please try again.',
      );
      return false;
    }
  }
}

final pinSetupProvider =
    NotifierProvider<PinSetupNotifier, PinSetupState>(PinSetupNotifier.new);
