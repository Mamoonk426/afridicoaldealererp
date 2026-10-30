import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/features/backup_restore/models/backup_encryption_models.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/backup_encryption_service.dart';

void main() {
  const encryptionService = BackupEncryptionService(
    iterations: 100,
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
    test('encrypts and decrypts data cleanly with matching passphrase', () {
      final envelope = encryptionService.encrypt(
        plainBytes: Uint8List.fromList(sampleData),
        passphrase: testPassphrase,
      );

      expect(envelope.algorithm, equals(BackupEncryptionService.algorithmName));
      expect(envelope.saltHex, hasLength(32)); // 16 bytes = 32 hex chars
      expect(envelope.nonceHex, hasLength(32));
      expect(envelope.authTagHex, hasLength(64)); // 32 bytes = 64 hex chars
      expect(envelope.ciphertextBase64, isNotEmpty);

      // Decrypt with correct passphrase
      final decryptedBytes = encryptionService.decrypt(
        envelope: envelope,
        passphrase: testPassphrase,
      );

      expect(decryptedBytes, equals(sampleData));
    });

    test('decrypting with wrong passphrase throws BackupDecryptionException (EtM integrity check)', () {
      final envelope = encryptionService.encrypt(
        plainBytes: Uint8List.fromList(sampleData),
        passphrase: testPassphrase,
      );

      expect(
        () => encryptionService.decrypt(
          envelope: envelope,
          passphrase: 'WrongIncorrectPassphrase!',
        ),
        throwsA(isA<BackupDecryptionException>()),
      );
    });

    test('decrypting tampered ciphertext throws BackupDecryptionException (tamper detection)', () {
      final envelope = encryptionService.encrypt(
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
      );

      expect(
        () => encryptionService.decrypt(
          envelope: tamperedEnvelope,
          passphrase: testPassphrase,
        ),
        throwsA(isA<BackupDecryptionException>()),
      );
    });

    test(
      'serializes and deserializes EncryptedBackupEnvelope without data loss',
      () {
        final envelope = encryptionService.encrypt(
          plainBytes: Uint8List.fromList(sampleData),
          passphrase: testPassphrase,
        );

        final serialized = envelope.serialize(pretty: true);
        final deserialized = EncryptedBackupEnvelope.deserialize(serialized);

        expect(deserialized.saltHex, equals(envelope.saltHex));
        expect(deserialized.nonceHex, equals(envelope.nonceHex));
        expect(deserialized.authTagHex, equals(envelope.authTagHex));
        expect(
          deserialized.originalPayloadSha256,
          equals(envelope.originalPayloadSha256),
        );

        final decrypted = encryptionService.decrypt(
          envelope: deserialized,
          passphrase: testPassphrase,
        );
        expect(decrypted, equals(sampleData));
      },
    );
  });
}
