import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Produces a deterministic canonical representation of any JSON-encodable structure.
///
/// Recursively sorts map keys so that structural equivalence always produces an identical
/// SHA-256 hash regardless of serialization key insertion order (CT-078 / Architecture §7).
dynamic canonicalizeJson(dynamic obj) {
  if (obj is Map) {
    final sortedKeys = obj.keys.map((k) => k.toString()).toList()..sort();
    final sortedMap = <String, dynamic>{};
    for (final k in sortedKeys) {
      sortedMap[k] = canonicalizeJson(obj[k]);
    }
    return sortedMap;
  } else if (obj is List) {
    return obj.map(canonicalizeJson).toList();
  }
  return obj;
}

/// Computes the deterministic SHA-256 hex digest for an outbox payload (CT-078).
///
/// Accepts either an in-memory Map/List or a raw JSON string.
String computePayloadHash(dynamic payload) {
  dynamic structure = payload;
  if (payload is String) {
    try {
      structure = jsonDecode(payload);
    } catch (_) {
      // If it's not valid JSON, hash the raw UTF-8 string directly
      return sha256.convert(utf8.encode(payload)).toString();
    }
  }
  final canonical = canonicalizeJson(structure);
  final canonicalJsonString = jsonEncode(canonical);
  return sha256.convert(utf8.encode(canonicalJsonString)).toString();
}
