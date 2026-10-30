import 'dart:async';

/// Abstract connectivity service for offline-first sync workers (CT-078).
abstract class NetworkConnectivityService {
  /// Whether the device currently has network connectivity to remote services.
  bool get isOnline;

  /// Broadcast stream notifying listeners when connectivity state changes.
  Stream<bool> get onConnectivityChanged;

  void dispose();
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
