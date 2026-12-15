import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/features/backup_restore/models/backup_encryption_models.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_encryption_service.dart';

void main() {
  const encryptionService = BackupEncryptionService(
    iterations: 1000,
  ); // lower iterations for faster tests
  const testPassphrase = 'AfridiCoal-SecureSecretPassphrase-2026';

  final sampleData = utf8.encode(
    jsonEncode({
      'manifest': {
        'dealerId': '11111111-1111-4111-8111-111111111111',
        'schemaVersion': 1,
      },
      'payload': {
        'parties': [
          {'name': 'Baloch Pit Co'},
        ],
        'journalLines': [
          {'debitPaisa': 50000000, 'creditPaisa': 0},
          {'debitPaisa': 0, 'creditPaisa': 50000000},
        ],
      },
    }),
  );

  group('BackupEncryptionService (CT-085 / SEC-AUTH-02)', () {
    test(
      'encrypts and decrypts data cleanly with matching passphrase',
      () async {
        final envelope = await encryptionService.encrypt(
          plainBytes: Uint8List.fromList(sampleData),
          passphrase: testPassphrase,
        );

        expect(
          envelope.algorithm,
          equals(BackupEncryptionService.algorithmName),
        );
        expect(envelope.saltHex, hasLength(32)); // 16 bytes = 32 hex chars
        expect(envelope.nonceHex, hasLength(32));
        expect(envelope.authTagHex, hasLength(64)); // 32 bytes = 64 hex chars
        expect(envelope.ciphertextBase64, isNotEmpty);
        expect(envelope.iterations, 1000);

        // Decrypt with correct passphrase
        final decryptedBytes = await encryptionService.decrypt(
          envelope: envelope,
          passphrase: testPassphrase,
        );

        expect(decryptedBytes, equals(sampleData));
      },
    );

    test(
      'new default backup round-trips with 210000 iterations stored',
      () async {
        const service = BackupEncryptionService();
        expect(service.iterations, BackupEncryptionService.defaultIterations);
        expect(BackupEncryptionService.defaultIterations, 210000);

        final plain = Uint8List.fromList(sampleData);
        final envelope = await service.encrypt(
          plainBytes: plain,
          passphrase: testPassphrase,
        );

        expect(envelope.iterations, 210000);

        // The count survives the file round-trip.
        final reparsed = EncryptedBackupEnvelope.deserialize(
          envelope.serialize(),
        );
        expect(reparsed.iterations, 210000);

        final decrypted = await service.decrypt(
          envelope: reparsed,
          passphrase: testPassphrase,
        );
        expect(decrypted, equals(sampleData));
      },
    );

    test(
      'legacy 2000-iteration backup without iterations field still restores',
      () async {
        final legacyJson = _buildLegacyEnvelopeJson(
          plainBytes: Uint8List.fromList(sampleData),
          passphrase: testPassphrase,
        );

        final envelope = EncryptedBackupEnvelope.deserialize(
          utf8.decode(legacyJson),
        );
        expect(envelope.iterations, isNull);

        final decrypted = await const BackupEncryptionService().decrypt(
          envelope: envelope,
          passphrase: testPassphrase,
        );
        expect(decrypted, equals(sampleData));
      },
    );

    test('tampered iterations value is rejected', () async {
      final envelope = await const BackupEncryptionService().encrypt(
        plainBytes: Uint8List.fromList(sampleData),
        passphrase: testPassphrase,
      );

      final json = jsonDecode(envelope.serialize()) as Map<String, dynamic>;

      final inRangeTampered = EncryptedBackupEnvelope.fromJson({
        ...json,
        'iterations': 210001,
      });
      await expectLater(
        const BackupEncryptionService().decrypt(
          envelope: inRangeTampered,
          passphrase: testPassphrase,
        ),
        throwsA(isA<BackupDecryptionException>()),
      );

      final outOfRangeTampered = EncryptedBackupEnvelope.fromJson({
        ...json,
        'iterations': 2000001,
      });
      await expectLater(
        const BackupEncryptionService().decrypt(
          envelope: outOfRangeTampered,
          passphrase: testPassphrase,
        ),
        throwsA(isA<BackupDecryptionException>()),
      );
    });

    test('decrypting with wrong passphrase throws BackupDecryptionException (EtM integrity check)', () async {
      final envelope = await encryptionService.encrypt(
        plainBytes: Uint8List.fromList(sampleData),
        passphrase: testPassphrase,
      );

      await expectLater(
        encryptionService.decrypt(
          envelope: envelope,
          passphrase: 'WrongIncorrectPassphrase!',
        ),
        throwsA(isA<BackupDecryptionException>()),
      );
    });

    test('decrypting tampered ciphertext throws BackupDecryptionException (tamper detection)', () async {
      final envelope = await encryptionService.encrypt(
        plainBytes: Uint8List.fromList(sampleData),
        passphrase: testPassphrase,
      );

      // Tamper ciphertext
      final rawCipher = base64Decode(envelope.ciphertextBase64);
      rawCipher[0] ^= 0xFF;
      final tamperedCiphertext = base64Encode(rawCipher);

      final tamperedEnvelope = EncryptedBackupEnvelope(
        algorithm: envelope.algorithm,
        saltHex: envelope.saltHex,
        nonceHex: envelope.nonceHex,
        ciphertextBase64: tamperedCiphertext,
        authTagHex: envelope.authTagHex,
        originalPayloadSha256: envelope.originalPayloadSha256,
        encryptedAt: envelope.encryptedAt,
        iterations: envelope.iterations,
      );

      await expectLater(
        encryptionService.decrypt(
          envelope: tamperedEnvelope,
          passphrase: testPassphrase,
        ),
        throwsA(isA<BackupDecryptionException>()),
      );
    });

    test(
      'serializes and deserializes EncryptedBackupEnvelope without data loss',
      () async {
        final envelope = await encryptionService.encrypt(
          plainBytes: Uint8List.fromList(sampleData),
          passphrase: testPassphrase,
        );

        final serialized = envelope.serialize(pretty: true);
        final deserialized = EncryptedBackupEnvelope.deserialize(serialized);

        expect(deserialized.saltHex, equals(envelope.saltHex));
        expect(deserialized.nonceHex, equals(envelope.nonceHex));
        expect(deserialized.authTagHex, equals(envelope.authTagHex));
        expect(deserialized.iterations, equals(envelope.iterations));
        expect(
          deserialized.originalPayloadSha256,
          equals(envelope.originalPayloadSha256),
        );

        final decrypted = await encryptionService.decrypt(
          envelope: deserialized,
          passphrase: testPassphrase,
        );
        expect(decrypted, equals(sampleData));
      },
    );
  });
}

/// Reproduces the pre-upgrade envelope format: 2000 PBKDF2 iterations, no
/// persisted `iterations` field, and the MAC computed over
/// algorithm + salt + nonce + ciphertext (no iteration bytes).
Uint8List _buildLegacyEnvelopeJson({
  required Uint8List plainBytes,
  required String passphrase,
  int iterations = 2000,
}) {
  const algorithm = BackupEncryptionService.algorithmName;
  final random = Random.secure();
  final salt = Uint8List.fromList(
    List.generate(16, (_) => random.nextInt(256)),
  );
  final nonce = Uint8List.fromList(
    List.generate(16, (_) => random.nextInt(256)),
  );

  final keys = _legacyDeriveKeys(passphrase, salt, iterations);
  final ciphertext = _legacyKeystream(plainBytes, keys[0], nonce);
  final authData = Uint8List.fromList([
    ...utf8.encode(algorithm),
    ...salt,
    ...nonce,
    ...ciphertext,
  ]);
  final authTag = Hmac(sha256, keys[1]).convert(authData).bytes;

  final json = {
    'format': 'cdeb-encrypted-v1',
    'algorithm': algorithm,
    'saltHex': _hex(salt),
    'nonceHex': _hex(nonce),
    'ciphertextBase64': base64Encode(ciphertext),
    'authTagHex': _hex(Uint8List.fromList(authTag)),
    'originalPayloadSha256': sha256.convert(plainBytes).toString(),
    'encryptedAt': DateTime.utc(2026, 1, 1).toIso8601String(),
  };
  return Uint8List.fromList(utf8.encode(jsonEncode(json)));
}

List<Uint8List> _legacyDeriveKeys(
  String passphrase,
  Uint8List salt,
  int iterations,
) {
  final masterKey = Uint8List.fromList(utf8.encode(passphrase));
  final block = Uint8List.fromList([...salt, 0, 0, 0, 1]);
  var u = Hmac(sha256, masterKey).convert(block).bytes;
  final result = List<int>.from(u);
  for (var i = 1; i < iterations; i++) {
    u = Hmac(sha256, masterKey).convert(u).bytes;
    for (var k = 0; k < result.length; k++) {
      result[k] ^= u[k];
    }
  }
  final derivedMaster = Uint8List.fromList(result);
  return [
    Uint8List.fromList(
      Hmac(sha256, derivedMaster).convert(utf8.encode('enc-key-v1')).bytes,
    ),
    Uint8List.fromList(
      Hmac(sha256, derivedMaster).convert(utf8.encode('mac-key-v1')).bytes,
    ),
  ];
}

Uint8List _legacyKeystream(Uint8List input, Uint8List key, Uint8List nonce) {
  final output = Uint8List(input.length);
  const blockSize = 32;
  var counter = 0;
  for (var offset = 0; offset < input.length; offset += blockSize) {
    final counterBytes = ByteData(4)..setUint32(0, counter++, Endian.big);
    final counterBlock = Uint8List.fromList([
      ...nonce,
      ...counterBytes.buffer.asUint8List(),
    ]);
    final keystream = Hmac(sha256, key).convert(counterBlock).bytes;
    final chunkSize = min(blockSize, input.length - offset);
    for (var i = 0; i < chunkSize; i++) {
      output[offset + i] = input[offset + i] ^ keystream[i];
    }
  }
  return output;
}

String _hex(Uint8List bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
