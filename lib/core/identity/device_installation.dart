import 'package:flutter/foundation.dart';

import 'deal_number.dart';
import 'identifiers.dart';

/// Platform category of the installed device.
enum DevicePlatform {
  desktop,
  mobile;

  /// Detects the platform category from [defaultTargetPlatform] or explicit [platform].
  static DevicePlatform current({TargetPlatform? platform}) {
    final target = platform ?? defaultTargetPlatform;
    switch (target) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia:
        return DevicePlatform.mobile;
      case TargetPlatform.windows:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
        return DevicePlatform.desktop;
    }
  }

  /// Base prefix conforming to DL-08: 'DSK' for desktop, 'MOB' for mobile.
  String get basePrefix => this == DevicePlatform.desktop ? 'DSK' : 'MOB';
}

/// Registered device installation aggregate with unique numbering prefix and atomic sequence counter.
@immutable
class DeviceInstallation {
  const DeviceInstallation({
    required this.id,
    required this.deviceUuid,
    required this.devicePrefix,
    required this.platform,
    this.nextDealSeq = 1,
    this.isActive = true,
    required this.createdAt,
  });

  /// The internal strongly typed UUID identifier for this device row.
  final DeviceId id;

  /// The persistent physical/installation UUID string.
  final String deviceUuid;

  /// The unique deal numbering prefix (e.g. 'DSK', 'DSK2', 'MOB', 'MOB2').
  final String devicePrefix;

  /// Platform type (desktop or mobile).
  final DevicePlatform platform;

  /// Next monotonic deal sequence counter (>= 1).
  final int nextDealSeq;

  /// Whether this device installation is currently authorized.
  final bool isActive;

  /// Creation timestamp.
  final DateTime createdAt;

  /// Generates the next [DealNumber] formatted as `D-<prefix>-<sequence>`.
  DealNumber formatNextDealNumber() {
    return DealNumber.fromSequence(
      prefix: devicePrefix,
      sequence: nextDealSeq,
    );
  }

  DeviceInstallation copyWith({
    DeviceId? id,
    String? deviceUuid,
    String? devicePrefix,
    DevicePlatform? platform,
    int? nextDealSeq,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return DeviceInstallation(
      id: id ?? this.id,
      deviceUuid: deviceUuid ?? this.deviceUuid,
      devicePrefix: devicePrefix ?? this.devicePrefix,
      platform: platform ?? this.platform,
      nextDealSeq: nextDealSeq ?? this.nextDealSeq,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceInstallation &&
          id == other.id &&
          deviceUuid == other.deviceUuid &&
          devicePrefix == other.devicePrefix;

  @override
  int get hashCode => Object.hash(id, deviceUuid, devicePrefix);

  @override
  String toString() =>
      'DeviceInstallation(prefix: $devicePrefix, uuid: $deviceUuid, nextSeq: $nextDealSeq)';
}
