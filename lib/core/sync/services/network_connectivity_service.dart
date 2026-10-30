import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';

/// Abstract connectivity service for offline-first sync workers (CT-078).
abstract class NetworkConnectivityService {
  /// Whether the device currently has network connectivity to remote services.
  bool get isOnline;

  /// Broadcast stream notifying listeners when connectivity state changes.
  Stream<bool> get onConnectivityChanged;

  void dispose();
}

/// Production network connectivity service using `connectivity_plus` and active reachability validation (CT-078).
///
/// Features:
/// - Monitors real OS network interfaces (WiFi, cellular, ethernet).
/// - Validates live internet reachability via DNS lookup to prevent false positives behind captive portals/offline routers.
/// - Gracefully falls back to reachability checks if platform channel is unavailable in tests or headless runners.
class ProductionNetworkConnectivityService
    implements NetworkConnectivityService {
  ProductionNetworkConnectivityService({
    Connectivity? connectivity,
    this.checkTimeout = const Duration(seconds: 4),
    this.periodicCheckInterval = const Duration(seconds: 60),
    bool initialOnline = true,
  }) : _connectivity = connectivity ?? Connectivity(),
       _isOnline = initialOnline {
    _init();
  }

  final Connectivity _connectivity;
  final Duration checkTimeout;
  final Duration periodicCheckInterval;

  bool _isOnline;
  final _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _periodicTimer;
  bool _isChecking = false;

  @override
  bool get isOnline => _isOnline;

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  Future<void> _init() async {
    try {
      final results = await _connectivity.checkConnectivity();
      await _handleConnectivityChange(results);
      _subscription = _connectivity.onConnectivityChanged.listen(
        _handleConnectivityChange,
      );
    } on MissingPluginException {
      // In headless test environments without native channels, perform active reachability
      unawaited(_verifyActiveReachability());
    } catch (_) {
      unawaited(_verifyActiveReachability());
    }

    _periodicTimer = Timer.periodic(periodicCheckInterval, (_) {
      unawaited(_verifyActiveReachability());
    });
  }

  Future<void> _handleConnectivityChange(
    List<ConnectivityResult> results,
  ) async {
    final hasActiveInterface = results.any((r) => r != ConnectivityResult.none);

    if (!hasActiveInterface) {
      _setOnline(false);
      return;
    }

    await _verifyActiveReachability();
  }

  /// Probes DNS / internet connectivity to confirm external reachability.
  Future<bool> _verifyActiveReachability() async {
    if (_isChecking) return _isOnline;
    _isChecking = true;

    try {
      final isReachable = await _checkDnsReachability();
      _setOnline(isReachable);
      return isReachable;
    } finally {
      _isChecking = false;
    }
  }

  Future<bool> _checkDnsReachability() async {
    try {
      final primary = await InternetAddress.lookup('dns.google')
          .timeout(checkTimeout);
      if (primary.isNotEmpty && primary[0].rawAddress.isNotEmpty) {
        return true;
      }
    } catch (_) {}

    try {
      final backup = await InternetAddress.lookup('one.one.one.one')
          .timeout(checkTimeout);
      return backup.isNotEmpty && backup[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  void _setOnline(bool online) {
    if (_isOnline != online) {
      _isOnline = online;
      _controller.add(online);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _periodicTimer?.cancel();
    _periodicTimer = null;
    _controller.close();
  }
}

/// In-memory controllable connectivity service (ideal for testing, desktop, or mock environments).
class ControllableNetworkConnectivityService
    implements NetworkConnectivityService {
  ControllableNetworkConnectivityService({bool initialOnline = true})
    : _isOnline = initialOnline;

  bool _isOnline;
  final _controller = StreamController<bool>.broadcast();

  @override
  bool get isOnline => _isOnline;

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  /// Sets the online state and notifies all active listeners if changed.
  void setOnline(bool online) {
    if (_isOnline != online) {
      _isOnline = online;
      _controller.add(online);
    }
  }

  @override
  void dispose() {
    _controller.close();
  }
}
