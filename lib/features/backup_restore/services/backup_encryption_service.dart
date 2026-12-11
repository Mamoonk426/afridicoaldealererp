import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../models/backup_encryption_models.dart';

/// Exception thrown when decryption fails due to an incorrect passphrase or corrupted data.
class BackupDecryptionException implements Exception {
  const BackupDecryptionException(this.message);
  final String message;

  @override
  String toString() => 'BackupDecryptionException: $message';
}

/// Authenticated encryption and decryption service for backup packages (CT-085 / SEC-AUTH-02).
///
/// Invariants:
/// - Uses Encrypt-then-MAC (EtM) with HMAC-SHA256 and PBKDF2 key derivation.
/// - Salt and initialization nonce are generated cryptographically per operation.
/// - Authentication tag verified in constant time before decryption.
/// - Original payload SHA-256 validated post-decryption.
/// - PBKDF2 runs on a background isolate so the UI thread is never blocked.
/// - New backups persist the iteration count in the envelope and authenticate it
///   with the MAC. Legacy backups without the field use 2000 iterations and the
///   original MAC layout.
class BackupEncryptionService {
  const BackupEncryptionService({this.iterations = defaultIterations});

  /// Iteration count used for NEW backups (matches [PinStorageService]).
  final int iterations;

  static const String algorithmName = 'PBKDF2-HMAC-SHA256-CTR';

  /// Iteration count for backups created before the count was persisted.
  static const int legacyIterations = 2000;

  /// Default PBKDF2 iteration count for new backups.
  static const int defaultIterations = 210000;

  /// Lower bound accepted when reading an envelope's iteration count.
  static const int minIterations = 1000;

  /// Upper bound accepted when reading an envelope's iteration count.
  ///
  /// Prevents a crafted file from requesting an unbounded PBKDF2 loop.
  static const int maxIterations = 2000000;

  /// Encrypts raw backup [plainBytes] with the provided [passphrase].
  ///
  /// The iteration count used is persisted in the returned envelope and is
  /// included in the authenticated data so it cannot be tampered with.
  Future<EncryptedBackupEnvelope> encrypt({
    required Uint8List plainBytes,
    required String passphrase,
  }) async {
    if (passphrase.trim().isEmpty) {
      throw ArgumentError('Passphrase cannot be empty for encrypted backup.');
    }
    if (iterations < minIterations || iterations > maxIterations) {
      throw ArgumentError.value(
        iterations,
        'iterations',
        'Must be between $minIterations and $maxIterations.',
      );
    }

    final random = Random.secure();
    final salt = Uint8List.fromList(
      List.generate(16, (_) => random.nextInt(256)),
    );
    final nonce = Uint8List.fromList(
      List.generate(16, (_) => random.nextInt(256)),
    );

    final keys = await _deriveKeys(passphrase, salt, iterations);
    final encKey = keys[0];
    final macKey = keys[1];
    final ciphertext = _applyKeystream(plainBytes, encKey, nonce);

    final authData = _buildAuthData(salt, nonce, ciphertext, iterations);
    final authTag = Hmac(sha256, macKey).convert(authData).bytes;

    final originalSha256 = sha256.convert(plainBytes).toString();

    return EncryptedBackupEnvelope(
      algorithm: algorithmName,
      saltHex: _bytesToHex(salt),
      nonceHex: _bytesToHex(nonce),
      ciphertextBase64: base64Encode(ciphertext),
      authTagHex: _bytesToHex(Uint8List.fromList(authTag)),
      originalPayloadSha256: originalSha256,
      encryptedAt: DateTime.now().toUtc(),
      iterations: iterations,
    );
  }

  /// Decrypts [envelope] using [passphrase], verifying HMAC integrity before decryption.
  ///
  /// The iteration count is read from the envelope. Legacy envelopes without a
  /// persisted count are decrypted with 2000 iterations and the legacy MAC
  /// layout. Out-of-range counts are rejected before any PBKDF2 work begins.
  Future<Uint8List> decrypt({
    required EncryptedBackupEnvelope envelope,
    required String passphrase,
  }) async {
    if (passphrase.trim().isEmpty) {
      throw const BackupDecryptionException('Passphrase cannot be empty.');
    }

    final persistedIterations = envelope.iterations;
    if (persistedIterations != null &&
        (persistedIterations < minIterations ||
            persistedIterations > maxIterations)) {
      throw BackupDecryptionException(
        'Invalid key-derivation iteration count '
        '($persistedIterations); expected between $minIterations and '
        '$maxIterations.',
      );
    }
    final effectiveIterations = persistedIterations ?? legacyIterations;

    final salt = _hexToBytes(envelope.saltHex);
    final nonce = _hexToBytes(envelope.nonceHex);
    final ciphertext = Uint8List.fromList(
      base64Decode(envelope.ciphertextBase64),
    );

    final keys = await _deriveKeys(passphrase, salt, effectiveIterations);
    final encKey = keys[0];
    final macKey = keys[1];

    // 1. Verify HMAC Authentication Tag (Encrypt-then-MAC)
    final authData = _buildAuthData(
      salt,
      nonce,
      ciphertext,
      persistedIterations,
    );
    final computedTag = Hmac(sha256, macKey).convert(authData).bytes;
    final expectedTag = _hexToBytes(envelope.authTagHex);

    if (!_constantTimeCompare(computedTag, expectedTag)) {
      throw const BackupDecryptionException(
        'Integrity verification failed: incorrect passphrase or corrupted/tampered backup envelope.',
      );
    }

    // 2. Decrypt ciphertext using counter keystream
    final decryptedBytes = _applyKeystream(ciphertext, encKey, nonce);

    // 3. Verify original payload SHA-256
    final computedSha256 = sha256.convert(decryptedBytes).toString();
    if (envelope.originalPayloadSha256.isNotEmpty &&
        envelope.originalPayloadSha256.toLowerCase() !=
            computedSha256.toLowerCase()) {
      throw const BackupDecryptionException(
        'Payload checksum mismatch after decryption! Data was corrupted.',
      );
    }

    return decryptedBytes;
  }

  /// Derives encryption and MAC keys on a background isolate.
  static Future<List<Uint8List>> _deriveKeys(
    String passphrase,
    Uint8List salt,
    int iterations,
  ) {
    return Isolate.run(
      () => _deriveKeysSync(passphrase, salt, iterations),
    );
  }

  /// Synchronous PBKDF2-style derivation safe to run inside an isolate.
  static List<Uint8List> _deriveKeysSync(
    String passphrase,
    Uint8List salt,
    int iterations,
  ) {
    var masterKey = Uint8List.fromList(utf8.encode(passphrase));
    var block = Uint8List.fromList([...salt, 0, 0, 0, 1]);

    var u = Hmac(sha256, masterKey).convert(block).bytes;
    var result = List<int>.from(u);

    for (int i = 1; i < iterations; i++) {
      u = Hmac(sha256, masterKey).convert(u).bytes;
      for (int k = 0; k < result.length; k++) {
        result[k] ^= u[k];
      }
    }

    final derivedMaster = Uint8List.fromList(result);
    final encKey = Uint8List.fromList(
      Hmac(sha256, derivedMaster).convert(utf8.encode('enc-key-v1')).bytes,
    );
    final macKey = Uint8List.fromList(
      Hmac(sha256, derivedMaster).convert(utf8.encode('mac-key-v1')).bytes,
    );

    return [encKey, macKey];
  }

  /// Applies XOR keystream generated from HMAC-SHA256 counter mode.
  Uint8List _applyKeystream(Uint8List input, Uint8List key, Uint8List nonce) {
    final output = Uint8List(input.length);
    const blockSize = 32; // SHA-256 produces 32-byte blocks
    int counter = 0;

    for (int offset = 0; offset < input.length; offset += blockSize) {
      final counterBytes = ByteData(4)..setUint32(0, counter++, Endian.big);
      final counterBlock = Uint8List.fromList([
        ...nonce,
        ...counterBytes.buffer.asUint8List(),
      ]);

      final keystreamBlock = Hmac(sha256, key).convert(counterBlock).bytes;
      final chunkSize = min(blockSize, input.length - offset);

      for (int i = 0; i < chunkSize; i++) {
        output[offset + i] = input[offset + i] ^ keystreamBlock[i];
      }
    }

    return output;
  }

  /// Builds authenticated data.
  ///
  /// When [iterations] is `null` (legacy envelope) the original layout without
  /// an iteration field is reproduced so pre-upgrade backups still verify.
  Uint8List _buildAuthData(
    Uint8List salt,
    Uint8List nonce,
    Uint8List ciphertext,
    int? iterations,
  ) {
    final prefix = utf8.encode(algorithmName);
    final iterationBytes = iterations == null
        ? const <int>[]
        : (ByteData(4)..setUint32(0, iterations, Endian.big))
              .buffer
              .asUint8List();
    return Uint8List.fromList([
      ...prefix,
      ...salt,
      ...nonce,
      ...iterationBytes,
      ...ciphertext,
    ]);
  }

  bool _constantTimeCompare(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  String _bytesToHex(Uint8List bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Uint8List _hexToBytes(String hex) {
    final clean = hex.replaceAll(' ', '');
    final result = Uint8List(clean.length ~/ 2);
    for (int i = 0; i < result.length; i++) {
      result[i] = int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return result;
  }
}
