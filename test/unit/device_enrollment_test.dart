import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/deal_number.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:afridicoaldealererp/core/identity/device_installation.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('DeviceEnrollmentService Prefix Allocation (CT-020)', () {
    test('allocates DSK for first desktop installation', () {
      final prefix = DeviceEnrollmentService.allocateNextPrefix(
        platform: DevicePlatform.desktop,
        existingPrefixes: const [],
      );
      expect(prefix, equals('DSK'));
    });

    test('allocates MOB for first mobile installation', () {
      final prefix = DeviceEnrollmentService.allocateNextPrefix(
        platform: DevicePlatform.mobile,
        existingPrefixes: const [],
      );
      expect(prefix, equals('MOB'));
    });

    test('allocates DSK2, DSK3 when same-platform desktop devices exist', () {
      final prefix2 = DeviceEnrollmentService.allocateNextPrefix(
        platform: DevicePlatform.desktop,
        existingPrefixes: const ['DSK'],
      );
      expect(prefix2, equals('DSK2'));

      final prefix3 = DeviceEnrollmentService.allocateNextPrefix(
        platform: DevicePlatform.desktop,
        existingPrefixes: const ['DSK', 'DSK2'],
      );
      expect(prefix3, equals('DSK3'));
    });

    test('allocates MOB2, MOB3 when same-platform mobile devices exist', () {
      final prefix2 = DeviceEnrollmentService.allocateNextPrefix(
        platform: DevicePlatform.mobile,
        existingPrefixes: const ['MOB'],
      );
      expect(prefix2, equals('MOB2'));

      final prefix3 = DeviceEnrollmentService.allocateNextPrefix(
        platform: DevicePlatform.mobile,
        existingPrefixes: const ['MOB', 'MOB2'],
      );
      expect(prefix3, equals('MOB3'));
    });

    test('handles whitespace and case-insensitive existing prefixes', () {
      final prefix = DeviceEnrollmentService.allocateNextPrefix(
        platform: DevicePlatform.desktop,
        existingPrefixes: const ['  dsk  ', 'DSK2'],
      );
      expect(prefix, equals('DSK3'));
    });
  });

  group('DeviceEnrollmentService Provisioning & Persistence (CT-020)', () {
    late AppDatabase db1;
    late AppDatabase db2;
    late Map<String, String> storageMap1;
    late Map<String, String> storageMap2;
    final uuidService = const UuidService();

    setUp(() {
      db1 = AppDatabase.forTesting(NativeDatabase.memory());
      db2 = AppDatabase.forTesting(NativeDatabase.memory());
      storageMap1 = <String, String>{};
      storageMap2 = <String, String>{};
      FlutterSecureStorage.setMockInitialValues(storageMap1);
    });

    tearDown(() async {
      await db1.close();
      await db2.close();
    });

    test(
      'first device enrollment provisions persistent device ID and DSK prefix',
      () async {
        final storage1 = const FlutterSecureStorage();
        final service = DeviceEnrollmentService(
          database: db1,
          uuidService: uuidService,
          secureStorage: storage1,
        );

        final device = await service.getOrEnrollDevice(
          targetPlatform: DevicePlatform.desktop,
        );

        expect(device.devicePrefix, equals('DSK'));
        expect(device.nextDealSeq, equals(1));
        expect(device.isActive, isTrue);
        expect(uuidService.isValid(device.id.value), isTrue);
        expect(uuidService.isValid(device.deviceUuid), isTrue);

        // Verify row in SQLite
        final rows = await db1.select(db1.devices).get();
        expect(rows.length, equals(1));
        expect(rows.first.devicePrefix, equals('DSK'));
        expect(rows.first.nextDealSeq, equals(1));
      },
    );

    test('two same-platform devices obtain different prefixes (DSK and DSK2)', () async {
      final storage1 = const FlutterSecureStorage();
      final service1 = DeviceEnrollmentService(
        database: db1,
        uuidService: uuidService,
        secureStorage: storage1,
      );

      final dev1 = await service1.getOrEnrollDevice(
        targetPlatform: DevicePlatform.desktop,
      );
      expect(dev1.devicePrefix, equals('DSK'));

      // Simulate second device by seeding known active prefixes from the dealer
      final storage2 = const FlutterSecureStorage();
      FlutterSecureStorage.setMockInitialValues(storageMap2);

      final service2 = DeviceEnrollmentService(
        database: db2,
        uuidService: uuidService,
        secureStorage: storage2,
        remotePrefixFetcher: (_) async => {dev1.devicePrefix},
      );

      final dev2 = await service2.getOrEnrollDevice(
        targetPlatform: DevicePlatform.desktop,
      );

      expect(dev2.devicePrefix, equals('DSK2'));
      expect(dev1.devicePrefix, isNot(equals(dev2.devicePrefix)));
      expect(dev1.deviceUuid, isNot(equals(dev2.deviceUuid)));
    });

    test('device identity persists across restarts without re-enrolling or changing prefix', () async {
      final storage = const FlutterSecureStorage();
      final service = DeviceEnrollmentService(
        database: db1,
        uuidService: uuidService,
        secureStorage: storage,
      );

      final initial = await service.getOrEnrollDevice(
        targetPlatform: DevicePlatform.desktop,
      );

      // Create a fresh service instance representing app restart
      final restartedService = DeviceEnrollmentService(
        database: db1,
        uuidService: uuidService,
        secureStorage: storage,
      );

      final restored = await restartedService.getOrEnrollDevice(
        targetPlatform: DevicePlatform.desktop,
      );

      expect(restored.id, equals(initial.id));
      expect(restored.deviceUuid, equals(initial.deviceUuid));
      expect(restored.devicePrefix, equals(initial.devicePrefix));
      expect(restored.devicePrefix, equals('DSK'));
    });

    test('allocateNextDealNumber generates atomic monotonic numbers with zero collisions', () async {
      final storage = const FlutterSecureStorage();
      final service = DeviceEnrollmentService(
        database: db1,
        uuidService: uuidService,
        secureStorage: storage,
      );

      final d1 = await service.allocateNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      final d2 = await service.allocateNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      final d3 = await service.allocateNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );

      expect(d1, equals(DealNumber.parse('D-DSK-000001')));
      expect(d2, equals(DealNumber.parse('D-DSK-000002')));
      expect(d3, equals(DealNumber.parse('D-DSK-000003')));

      // In SQLite, nextDealSeq is now 4
      final rows = await db1.select(db1.devices).get();
      expect(rows.first.nextDealSeq, equals(4));
    });

    test(
      'remote prefix fetcher fallback seamlessly handles offline provisioning',
      () async {
        final storage = const FlutterSecureStorage();
        final service = DeviceEnrollmentService(
          database: db1,
          uuidService: uuidService,
          secureStorage: storage,
          remotePrefixFetcher: (dealerId) async => {'DSK', 'DSK2'},
        );

        final device = await service.getOrEnrollDevice(
          targetPlatform: DevicePlatform.desktop,
          dealerId: 'dealer-123',
        );

        // Allocates next available prefix: DSK3
        expect(device.devicePrefix, equals('DSK3'));
      },
    );

    test(
      'fresh signed-in installation uses dealer-scoped cloud prefix',
      () async {
        const dealerId = '11111111-1111-4111-8111-111111111111';
        const remoteDeviceId = '22222222-2222-4222-8222-222222222222';
        final service = DeviceEnrollmentService(
          database: db1,
          uuidService: uuidService,
          secureStorage: const FlutterSecureStorage(),
          remotePrefixProvisioner: (owner, uuid, platform) async {
            expect(owner, dealerId);
            expect(uuidService.isValid(uuid), isTrue);
            expect(platform, DevicePlatform.desktop);
            return (deviceId: remoteDeviceId, prefix: 'DSK2');
          },
        );
        final device = await service.getOrEnrollDevice(
          dealerId: dealerId,
          targetPlatform: DevicePlatform.desktop,
        );
        expect(device.id.value, remoteDeviceId);
        expect(device.devicePrefix, 'DSK2');
        expect(
          (await db1.select(db1.devices).get()).single.devicePrefix,
          'DSK2',
        );
      },
    );

    test(
      'failed cloud prefix allocation leaves installation uncreated',
      () async {
        final service = DeviceEnrollmentService(
          database: db1,
          uuidService: uuidService,
          secureStorage: const FlutterSecureStorage(),
          remotePrefixProvisioner: (_, _, _) async =>
              throw StateError('Cloud unavailable'),
        );
        await expectLater(
          service.getOrEnrollDevice(
            dealerId: '11111111-1111-4111-8111-111111111111',
            targetPlatform: DevicePlatform.desktop,
          ),
          throwsStateError,
        );
        expect(await db1.select(db1.devices).get(), isEmpty);
      },
    );
  });
}
