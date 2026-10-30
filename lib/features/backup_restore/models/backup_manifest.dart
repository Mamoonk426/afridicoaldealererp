import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Metadata manifest for a versioned database backup package (CT-084 / Architecture §11).
///
/// Invariants:
/// - Immutable snapshot identity with UUID and UTC timestamp.
/// - Explicit schema version matching [AppDatabase.schemaVersion].
/// - Scoped to dealer owner reference (SEC-AUTH-01).
/// - Exact entity counts for completeness verification.
/// - Cryptographic SHA-256 payload checksum for tamper detection.
class BackupManifest {
  const BackupManifest({
    required this.manifestVersion,
    required this.schemaVersion,
    required this.exportId,
    required this.exportedAt,
    required this.dealerId,
    required this.dealerBusinessName,
    required this.deviceId,
    required this.devicePrefix,
    required this.appVersion,
    required this.entityCounts,
    required this.payloadChecksumSha256,
    this.manifestChecksumSha256,
  });

  /// Manifest format version (currently 1).
  final int manifestVersion;

  /// Database schema version at time of export (e.g. 1).
  final int schemaVersion;

  /// Globally unique UUID for this export snapshot.
  final String exportId;

  /// ISO 8601 UTC timestamp when export completed.
  final DateTime exportedAt;

  /// Dealer owner UUID (multi-tenant boundary / isolation).
  final String dealerId;

  /// Business trading name at time of export.
  final String dealerBusinessName;

  /// Installation UUID of device that generated the export.
  final String deviceId;

  /// Device prefix (e.g. DSK1, MOB1) used for numbering.
  final String devicePrefix;

  /// Application version string (e.g. 1.0.0+1).
  final String appVersion;

  /// Map of entity table names to record counts in the payload.
  final Map<String, int> entityCounts;

  /// Hex-encoded SHA-256 checksum of canonical payload JSON.
  final String payloadChecksumSha256;

  /// Optional hex-encoded SHA-256 checksum of the manifest itself.
  final String? manifestChecksumSha256;

  /// Total count of all entities across all tables in this export.
  int get totalRecords =>
      entityCounts.values.fold(0, (sum, count) => sum + count);

  /// Computes a canonical SHA-256 checksum over this manifest's metadata (excluding [manifestChecksumSha256]).
  String calculateManifestChecksum() {
    final map = {
      'appVersion': appVersion,
      'dealerBusinessName': dealerBusinessName,
      'dealerId': dealerId,
      'deviceId': deviceId,
      'devicePrefix': devicePrefix,
      'entityCounts': entityCounts,
      'exportId': exportId,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      'manifestVersion': manifestVersion,
      'payloadChecksumSha256': payloadChecksumSha256,
      'schemaVersion': schemaVersion,
    };
    final jsonStr = jsonEncode(map);
    return sha256.convert(utf8.encode(jsonStr)).toString();
  }

  /// Copies this manifest with an attached manifest checksum.
  BackupManifest withComputedChecksum() {
    return copyWith(manifestChecksumSha256: calculateManifestChecksum());
  }

  BackupManifest copyWith({
    int? manifestVersion,
    int? schemaVersion,
    String? exportId,
    DateTime? exportedAt,
    String? dealerId,
    String? dealerBusinessName,
    String? deviceId,
    String? devicePrefix,
    String? appVersion,
    Map<String, int>? entityCounts,
    String? payloadChecksumSha256,
    String? manifestChecksumSha256,
  }) {
    return BackupManifest(
      manifestVersion: manifestVersion ?? this.manifestVersion,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      exportId: exportId ?? this.exportId,
      exportedAt: exportedAt ?? this.exportedAt,
      dealerId: dealerId ?? this.dealerId,
      dealerBusinessName: dealerBusinessName ?? this.dealerBusinessName,
      deviceId: deviceId ?? this.deviceId,
      devicePrefix: devicePrefix ?? this.devicePrefix,
      appVersion: appVersion ?? this.appVersion,
      entityCounts: entityCounts ?? this.entityCounts,
      payloadChecksumSha256:
          payloadChecksumSha256 ?? this.payloadChecksumSha256,
      manifestChecksumSha256:
          manifestChecksumSha256 ?? this.manifestChecksumSha256,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'manifestVersion': manifestVersion,
      'schemaVersion': schemaVersion,
      'exportId': exportId,
      'exportedAt': exportedAt.toUtc().toIso8601String(),
      'dealerId': dealerId,
      'dealerBusinessName': dealerBusinessName,
      'deviceId': deviceId,
      'devicePrefix': devicePrefix,
      'appVersion': appVersion,
      'entityCounts': entityCounts,
      'payloadChecksumSha256': payloadChecksumSha256,
      if (manifestChecksumSha256 != null)
        'manifestChecksumSha256': manifestChecksumSha256,
    };
  }

  factory BackupManifest.fromJson(Map<String, dynamic> json) {
    return BackupManifest(
      manifestVersion: json['manifestVersion'] as int? ?? 1,
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      exportId: json['exportId'] as String? ?? '',
      exportedAt: json['exportedAt'] != null
          ? DateTime.parse(json['exportedAt'] as String)
          : DateTime.now().toUtc(),
      dealerId: json['dealerId'] as String? ?? '',
      dealerBusinessName: json['dealerBusinessName'] as String? ?? '',
      deviceId: json['deviceId'] as String? ?? '',
      devicePrefix: json['devicePrefix'] as String? ?? '',
      appVersion: json['appVersion'] as String? ?? '1.0.0+1',
      entityCounts:
          (json['entityCounts'] as Map<String, dynamic>?)?.map(
            (k, v) =>
                MapEntry(k, v is int ? v : int.tryParse(v.toString()) ?? 0),
          ) ??
          {},
      payloadChecksumSha256: json['payloadChecksumSha256'] as String? ?? '',
      manifestChecksumSha256: json['manifestChecksumSha256'] as String?,
    );
  }
}
