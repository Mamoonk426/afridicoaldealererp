import 'package:flutter_riverpod/flutter_riverpod.dart';

class PinUnlockNotifier extends Notifier<String> {
  @override
  String build() => '';

  void addDigit(String digit) {
    if (state.length < 6) state = '$state$digit';
  }

  void removeDigit() {
    if (state.isNotEmpty) state = state.substring(0, state.length - 1);
  }

  void clear() => state = '';
}

final pinUnlockProvider = NotifierProvider<PinUnlockNotifier, String>(PinUnlockNotifier.new);
