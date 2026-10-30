import 'dart:convert';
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
class BackupEncryptionService {
  const BackupEncryptionService({this.iterations = 2000});

  final int iterations;
  static const String algorithmName = 'PBKDF2-HMAC-SHA256-CTR';

  /// Encrypts raw backup [plainBytes] with the provided [passphrase].
  EncryptedBackupEnvelope encrypt({
    required Uint8List plainBytes,
    required String passphrase,
  }) {
    if (passphrase.trim().isEmpty) {
      throw ArgumentError('Passphrase cannot be empty for encrypted backup.');
    }

    final random = Random.secure();
    final salt = Uint8List.fromList(
      List.generate(16, (_) => random.nextInt(256)),
    );
    final nonce = Uint8List.fromList(
      List.generate(16, (_) => random.nextInt(256)),
    );

    final keys = _deriveKeys(passphrase, salt);
    final ciphertext = _applyKeystream(plainBytes, keys.encKey, nonce);

    final authData = _buildAuthData(salt, nonce, ciphertext);
    final authTag = Hmac(sha256, keys.macKey).convert(authData).bytes;

    final originalSha256 = sha256.convert(plainBytes).toString();

    return EncryptedBackupEnvelope(
      algorithm: algorithmName,
      saltHex: _bytesToHex(salt),
      nonceHex: _bytesToHex(nonce),
      ciphertextBase64: base64Encode(ciphertext),
      authTagHex: _bytesToHex(Uint8List.fromList(authTag)),
      originalPayloadSha256: originalSha256,
      encryptedAt: DateTime.now().toUtc(),
    );
  }

  /// Decrypts [envelope] using [passphrase], verifying HMAC integrity before decryption.
  Uint8List decrypt({
    required EncryptedBackupEnvelope envelope,
    required String passphrase,
  }) {
    if (passphrase.trim().isEmpty) {
      throw const BackupDecryptionException('Passphrase cannot be empty.');
    }

    final salt = _hexToBytes(envelope.saltHex);
    final nonce = _hexToBytes(envelope.nonceHex);
    final ciphertext = Uint8List.fromList(
      base64Decode(envelope.ciphertextBase64),
    );

    final keys = _deriveKeys(passphrase, salt);

    // 1. Verify HMAC Authentication Tag (Encrypt-then-MAC)
    final authData = _buildAuthData(salt, nonce, ciphertext);
    final computedTag = Hmac(sha256, keys.macKey).convert(authData).bytes;
    final expectedTag = _hexToBytes(envelope.authTagHex);

    if (!_constantTimeCompare(computedTag, expectedTag)) {
      throw const BackupDecryptionException(
        'Integrity verification failed: incorrect passphrase or corrupted/tampered backup envelope.',
      );
    }

    // 2. Decrypt ciphertext using counter keystream
    final decryptedBytes = _applyKeystream(ciphertext, keys.encKey, nonce);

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

  /// Derives encryption key and MAC key using PBKDF2 with HMAC-SHA256.
  ({Uint8List encKey, Uint8List macKey}) _deriveKeys(
    String passphrase,
    Uint8List salt,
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

    return (encKey: encKey, macKey: macKey);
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

  Uint8List _buildAuthData(
    Uint8List salt,
    Uint8List nonce,
    Uint8List ciphertext,
  ) {
    final prefix = utf8.encode(algorithmName);
    return Uint8List.fromList([...prefix, ...salt, ...nonce, ...ciphertext]);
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
