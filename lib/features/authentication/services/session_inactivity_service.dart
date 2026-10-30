import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Service enforcing the confirmed 10-minute session inactivity auto-lock policy (CT-016 / Requirements v5 §4.2).
///
/// Policy Requirements:
/// - Inactivity timer strictly 10 minutes (confirmed by owner).
/// - Resets on any detected user pointer, keyboard, or navigation activity.
/// - Handles application lifecycle changes: if app is backgrounded or paused
///   and resumes after >= 10 minutes of elapsed time, automatically triggers terminal lock.
/// - Purely client-side; zero plaintext PIN exposure.
class SessionInactivityService with WidgetsBindingObserver {
  SessionInactivityService({
    this.timeout = defaultTimeout,
    DateTime Function()? clock,
    this.onTimeout,
  }) : _clock = clock ?? DateTime.now;

  /// Confirmed dealer policy: exactly 10 minutes of inactivity.
  static const Duration defaultTimeout = Duration(minutes: 10);

  final Duration timeout;
  final DateTime Function() _clock;
  final void Function()? onTimeout;

  Timer? _timer;
  DateTime? _lastActivityTime;
  DateTime? _backgroundedTime;
  bool _isStarted = false;

  DateTime get lastActivityTime => _lastActivityTime ?? _clock();
  bool get isStarted => _isStarted;
  DateTime? get backgroundedTime => _backgroundedTime;

  WidgetsBinding? get _binding {
    try {
      return WidgetsBinding.instance;
    } catch (_) {
      return null;
    }
  }

  /// Starts the inactivity watcher.
  void start() {
    if (_isStarted) return;
    _isStarted = true;
    _lastActivityTime = _clock();
    _binding?.addObserver(this);
    try {
      HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    } catch (_) {}
    _resetTimer();
  }

  /// Global keyboard event handler resetting inactivity countdown (CT-016).
  bool _handleKeyEvent(KeyEvent event) {
    recordActivity();
    return false;
  }

  /// Records fresh user interaction (pointer tap/drag, keyboard stroke, route switch).
  void recordActivity() {
    if (!_isStarted) return;
    _lastActivityTime = _clock();
    _resetTimer();
  }

  void _resetTimer() {
    _timer?.cancel();
    _timer = Timer(timeout, _handleTimeout);
  }

  void _handleTimeout() {
    if (!_isStarted) return;
    onTimeout?.call();
  }

  /// Manually checks if the session has expired based on elapsed time.
  bool checkIsTimedOut() {
    final now = _clock();
    final elapsed = now.difference(lastActivityTime);
    if (elapsed >= timeout) {
      _handleTimeout();
      return true;
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isStarted) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedTime = _clock();
      _timer?.cancel();
    } else if (state == AppLifecycleState.resumed) {
      final now = _clock();
      final bg = _backgroundedTime;
      _backgroundedTime = null;

      if (bg != null && now.difference(bg) >= timeout) {
        _handleTimeout();
      } else {
        recordActivity();
      }
    }
  }

  /// Stops and disposes active timers and observers.
  void dispose() {
    _isStarted = false;
    _timer?.cancel();
    _timer = null;
    _binding?.removeObserver(this);
    try {
      HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    } catch (_) {}
  }
}
