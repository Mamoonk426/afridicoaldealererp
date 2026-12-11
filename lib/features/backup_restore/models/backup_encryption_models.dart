import 'dart:convert';

/// Cryptographic envelope for an encrypted backup package (CT-085 / SEC-AUTH-02).
///
/// Invariants:
/// - Uses Authenticated Encryption (Encrypt-then-MAC with HMAC-SHA256).
/// - Contains cryptographic salt, initialization nonce, and authentication tag.
/// - Encrypted before uploading to third-party storage (Google Drive).
class EncryptedBackupEnvelope {
  const EncryptedBackupEnvelope({
    required this.algorithm,
    required this.saltHex,
    required this.nonceHex,
    required this.ciphertextBase64,
    required this.authTagHex,
    required this.originalPayloadSha256,
    required this.encryptedAt,
    this.iterations,
  });

  /// Cryptographic algorithm used (e.g. 'PBKDF2-HMAC-SHA256-STREAM').
  final String algorithm;

  /// Hex-encoded 16-byte random salt used for key derivation.
  final String saltHex;

  /// Hex-encoded 16-byte random nonce / IV.
  final String nonceHex;

  /// Base-64 encoded encrypted ciphertext.
  final String ciphertextBase64;

  /// Hex-encoded HMAC-SHA256 authentication tag verifying integrity.
  final String authTagHex;

  /// SHA-256 checksum of original unencrypted payload for validation.
  final String originalPayloadSha256;

  /// ISO 8601 UTC timestamp when encryption occurred.
  final DateTime encryptedAt;

  /// PBKDF2 iteration count used to derive the encryption keys.
  ///
  /// - `null` for legacy backups created before the count was persisted; these
  ///   always use 2000 iterations and the legacy (no-iterations) MAC layout.
  /// - Persisted and authenticated for every new backup.
  final int? iterations;

  bool get hasPersistedIterations => iterations != null;

  Map<String, dynamic> toJson() {
    return {
      'format': 'cdeb-encrypted-v1',
      'algorithm': algorithm,
      'saltHex': saltHex,
      'nonceHex': nonceHex,
      'ciphertextBase64': ciphertextBase64,
      'authTagHex': authTagHex,
      'originalPayloadSha256': originalPayloadSha256,
      'encryptedAt': encryptedAt.toUtc().toIso8601String(),
      if (iterations != null) 'iterations': iterations,
    };
  }

  factory EncryptedBackupEnvelope.fromJson(Map<String, dynamic> json) {
    return EncryptedBackupEnvelope(
      algorithm: json['algorithm'] as String? ?? 'PBKDF2-HMAC-SHA256-STREAM',
      saltHex: json['saltHex'] as String? ?? '',
      nonceHex: json['nonceHex'] as String? ?? '',
      ciphertextBase64: json['ciphertextBase64'] as String? ?? '',
      authTagHex: json['authTagHex'] as String? ?? '',
      originalPayloadSha256: json['originalPayloadSha256'] as String? ?? '',
      encryptedAt: json['encryptedAt'] != null
          ? DateTime.parse(json['encryptedAt'] as String)
          : DateTime.now().toUtc(),
      iterations: _parseIterations(json['iterations']),
    );
  }

  /// Returns `null` when the field is absent (legacy envelope). A present but
  /// unparseable value is returned as `-1` so decryption rejects it instead of
  /// silently falling back to the legacy iteration count.
  static int? _parseIterations(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString()) ?? -1;
  }

  /// Serializes to formatted JSON string.
  String serialize({bool pretty = true}) {
    if (pretty) {
      return const JsonEncoder.withIndent('  ').convert(toJson());
    }
    return jsonEncode(toJson());
  }

  factory EncryptedBackupEnvelope.deserialize(String jsonString) {
    final dynamic decoded = jsonDecode(jsonString);
    if (decoded is! Map) {
      throw const FormatException(
        'Invalid encrypted envelope: root JSON must be an object.',
      );
    }
    return EncryptedBackupEnvelope.fromJson(Map<String, dynamic>.from(decoded));
  }
}
