import 'package:flutter_riverpod/flutter_riverpod.dart';

class PinSetupState {
  const PinSetupState({this.createPin = '', this.confirmPin = ''});

  final String createPin;
  final String confirmPin;

  bool get isValid => createPin.length == 6 && createPin == confirmPin;

  PinSetupState copyWith({String? createPin, String? confirmPin}) => PinSetupState(
        createPin: createPin ?? this.createPin,
        confirmPin: confirmPin ?? this.confirmPin,
      );
}

class PinSetupNotifier extends Notifier<PinSetupState> {
  @override
  PinSetupState build() => const PinSetupState();

  void setCreatePin(String value) => state = state.copyWith(createPin: value);

  void setConfirmPin(String value) => state = state.copyWith(confirmPin: value);
}

final pinSetupProvider = NotifierProvider<PinSetupNotifier, PinSetupState>(PinSetupNotifier.new);
