import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/session_inactivity_service.dart';
import 'auth_state_provider.dart';

/// Provider managing session inactivity monitoring and automatic terminal locking (CT-016).
final sessionInactivityServiceProvider = Provider<SessionInactivityService>((
  ref,
) {
  final service = SessionInactivityService(
    timeout: SessionInactivityService.defaultTimeout,
    onTimeout: () {
      final authNotifier = ref.read(appAuthStateProvider.notifier);
      authNotifier.lockTerminal();
    },
  );

  ref.onDispose(() {
    service.dispose();
  });

  return service;
});
