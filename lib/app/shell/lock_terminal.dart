import 'package:flutter/material.dart';

import '../../features/authentication/ui/pin_unlock_screen.dart';

void lockTerminal(BuildContext context) {
  Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(builder: (_) => const PinUnlockScreen()),
  );
}
