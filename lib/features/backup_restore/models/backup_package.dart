import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'backup_manifest.dart';
import 'backup_payload.dart';

/// Complete versioned database backup package combining metadata manifest and business data payload.
class BackupPackage {
  const BackupPackage({required this.manifest, required this.payload});

  final BackupManifest manifest;
  final BackupPayload payload;

  /// Recursively canonicalizes an object by sorting Map keys alphabetically.
  /// This produces a 100% deterministic JSON string across any platform/serializer.
  static dynamic canonicalize(dynamic object) {
    if (object is Map) {
      final sortedMap = SplayTreeMap<String, dynamic>();
      for (final entry in object.entries) {
        sortedMap[entry.key.toString()] = canonicalize(entry.value);
      }
      return sortedMap;
    } else if (object is List) {
      return object.map(canonicalize).toList();
    }
    return object;
  }

  /// Encodes [payload] into a canonical compact JSON string with sorted keys.
  static String canonicalPayloadJson(BackupPayload payload) {
    final canonicalMap = canonicalize(payload.toJson());
    return jsonEncode(canonicalMap);
  }

  /// Calculates the SHA-256 hex digest of the canonical payload JSON.
  static String calculatePayloadChecksum(BackupPayload payload) {
    final canonicalJson = canonicalPayloadJson(payload);
    return sha256.convert(utf8.encode(canonicalJson)).toString();
  }

  /// Serializes this package to a map.
  Map<String, dynamic> toJson() {
    return {'manifest': manifest.toJson(), 'payload': payload.toJson()};
  }

  /// Serializes to formatted JSON string.
  String toFormattedJson({bool pretty = false}) {
    if (pretty) {
      const encoder = JsonEncoder.withIndent('  ');
      return encoder.convert(toJson());
    }
    return jsonEncode(toJson());
  }

  /// Deserializes a [BackupPackage] from a JSON map.
  factory BackupPackage.fromJson(Map<String, dynamic> json) {
    if (!json.containsKey('manifest') || !json.containsKey('payload')) {
      throw const FormatException(
        'Invalid backup package: missing manifest or payload',
      );
    }

    final manifestMap = Map<String, dynamic>.from(json['manifest'] as Map);
    final payloadMap = Map<String, dynamic>.from(json['payload'] as Map);

    return BackupPackage(
      manifest: BackupManifest.fromJson(manifestMap),
      payload: BackupPayload.fromJson(payloadMap),
    );
  }

  /// Deserializes a [BackupPackage] from a raw JSON string.
  factory BackupPackage.fromJsonString(String jsonString) {
    final dynamic decoded = jsonDecode(jsonString);
    if (decoded is! Map) {
      throw const FormatException(
        'Invalid backup package: root JSON must be an object',
      );
    }
    return BackupPackage.fromJson(Map<String, dynamic>.from(decoded));
  }
}
