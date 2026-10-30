import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/features/backup_restore/services/google_drive_backup_service.dart';

class FailingSecureStorageMock implements FlutterSecureStorage {
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(
      code: 'KEYSTORE_FAULT',
      message: 'Android Keystore hardware module failure',
    );
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(
      code: 'KEYSTORE_READ_FAULT',
      message: 'Android Keystore read error',
    );
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(
      code: 'KEYSTORE_FAULT',
      message: 'Android Keystore delete failure',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Secure Storage Failure Handling Tests (CT-018 - CT-019 / CT-085)', () {
    test('SecureKeyValueStorage propagates write errors without silent in-memory fallback', () async {
      final mock = FailingSecureStorageMock();
      final storage = SecureKeyValueStorage(mock);

      // Writes must NOT silently swallow platform exceptions
      expect(
        () => storage.write('secret_key', 'super_secret'),
        throwsA(isA<PlatformException>()),
      );

      // Reads return null on exception rather than pulling stale memory fallback
      final value = await storage.read('secret_key');
      expect(value, isNull);
    });

    test('InMemoryKeyValueStorage explicitly allows memory operations when intended for testing', () async {
      final memStorage = InMemoryKeyValueStorage();
      await memStorage.write('token', 'abc-123');
      expect(await memStorage.read('token'), equals('abc-123'));
      await memStorage.delete('token');
      expect(await memStorage.read('token'), isNull);
    });
  });
}
