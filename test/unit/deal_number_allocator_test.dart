import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/identity/deal_number.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:afridicoaldealererp/core/identity/device_installation.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late UuidService uuidService;
  late DeviceEnrollmentService deviceService;
  late DealService dealService;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    uuidService = const UuidService();

    deviceService = DeviceEnrollmentService(
      database: db,
      uuidService: uuidService,
    );

    dealService = DealService(
      database: db,
      uuidService: uuidService,
      deviceEnrollmentService: deviceService,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Offline Deal-Number Allocator (CT-030)', () {
    test('allocates atomic monotonic deal numbers sequentially', () async {
      final d1 = await deviceService.allocateNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      final d2 = await deviceService.allocateNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      final d3 = await deviceService.allocateNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );

      expect(d1.formatted, equals('D-DSK-000001'));
      expect(d1.sequence, equals(1));
      expect(d1.devicePrefix, equals('DSK'));

      expect(d2.formatted, equals('D-DSK-000002'));
      expect(d2.sequence, equals(2));

      expect(d3.formatted, equals('D-DSK-000003'));
      expect(d3.sequence, equals(3));
    });

    test('peekNextDealNumber inspects next deal number without incrementing sequence', () async {
      final peek1 = await deviceService.peekNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      expect(peek1.formatted, equals('D-DSK-000001'));

      final peek2 = await deviceService.peekNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      expect(peek2.formatted, equals('D-DSK-000001'));

      final allocated = await deviceService.allocateNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      expect(allocated.formatted, equals('D-DSK-000001'));

      final peekAfter = await deviceService.peekNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      expect(peekAfter.formatted, equals('D-DSK-000002'));
    });

    test('acceptance: no duplicate display numbers across two devices on same OS (desktop)', () async {
      // Simulate Device 1 (Desktop machine 1)
      FlutterSecureStorage.setMockInitialValues({});
      final db1 = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db1.close);
      final dev1 = DeviceEnrollmentService(
        database: db1,
        uuidService: uuidService,
      );
      final device1 = await dev1.getOrEnrollDevice(
        targetPlatform: DevicePlatform.desktop,
      );
      expect(device1.devicePrefix, equals('DSK'));

      // Simulate Device 2 (Desktop machine 2 under same dealer, enrolled after Device 1)
      FlutterSecureStorage.setMockInitialValues({});
      final db2 = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db2.close);
      final dev2 = DeviceEnrollmentService(
        database: db2,
        uuidService: uuidService,
        remotePrefixFetcher: (_) async => {'DSK'},
      );
      final device2 = await dev2.getOrEnrollDevice(
        targetPlatform: DevicePlatform.desktop,
      );
      expect(device2.devicePrefix, equals('DSK2'));

      // Both devices allocate numbers offline
      final numbersDev1 = <String>[];
      final numbersDev2 = <String>[];

      for (var i = 0; i < 5; i++) {
        final n1 = await dev1.allocateNextDealNumber(
          targetPlatform: DevicePlatform.desktop,
        );
        final n2 = await dev2.allocateNextDealNumber(
          targetPlatform: DevicePlatform.desktop,
        );
        numbersDev1.add(n1.formatted);
        numbersDev2.add(n2.formatted);
      }

      expect(numbersDev1, [
        'D-DSK-000001',
        'D-DSK-000002',
        'D-DSK-000003',
        'D-DSK-000004',
        'D-DSK-000005',
      ]);

      expect(numbersDev2, [
        'D-DSK2-000001',
        'D-DSK2-000002',
        'D-DSK2-000003',
        'D-DSK2-000004',
        'D-DSK2-000005',
      ]);

      // Verify zero intersection between device 1 and device 2
      final intersection = numbersDev1.toSet().intersection(
        numbersDev2.toSet(),
      );
      expect(intersection, isEmpty);
    });

    test('acceptance: no duplicate display numbers across two devices on same OS (mobile)', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final db1 = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db1.close);
      final dev1 = DeviceEnrollmentService(
        database: db1,
        uuidService: uuidService,
      );
      final device1 = await dev1.getOrEnrollDevice(
        targetPlatform: DevicePlatform.mobile,
      );
      expect(device1.devicePrefix, equals('MOB'));

      FlutterSecureStorage.setMockInitialValues({});
      final db2 = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db2.close);
      final dev2 = DeviceEnrollmentService(
        database: db2,
        uuidService: uuidService,
        remotePrefixFetcher: (_) async => {'MOB'},
      );
      final device2 = await dev2.getOrEnrollDevice(
        targetPlatform: DevicePlatform.mobile,
      );
      expect(device2.devicePrefix, equals('MOB2'));

      final num1 = await dev1.allocateNextDealNumber(
        targetPlatform: DevicePlatform.mobile,
      );
      final num2 = await dev2.allocateNextDealNumber(
        targetPlatform: DevicePlatform.mobile,
      );

      expect(num1.formatted, equals('D-MOB-000001'));
      expect(num2.formatted, equals('D-MOB2-000001'));
      expect(num1.formatted != num2.formatted, isTrue);
    });

    test('allocator skips numbers if already present in deals table to avoid collision', () async {
      // Seed an existing deal D-DSK-000001 (e.g. from sync)
      await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );

      // Allocator should advance to D-DSK-000002 automatically
      final allocated = await deviceService.allocateNextDealNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      expect(allocated.formatted, equals('D-DSK-000002'));
      expect(allocated.sequence, equals(2));
    });

    test('createDraftDealWithAllocatedNumber creates draft deal with immutable sequence and zero ledger lines', () async {
      final deal = await dealService.createDraftDealWithAllocatedNumber(
        targetPlatform: DevicePlatform.desktop,
      );

      expect(deal.dealNumber, equals('D-DSK-000001'));
      expect(deal.devicePrefix, equals('DSK'));
      expect(deal.localSequence, equals(1));
      expect(deal.status, equals(DealStatus.draft));

      // Invariant: Draft deals post strictly zero rows to general ledger
      final journalEntries = await db.select(db.journalEntries).get();
      final journalLines = await db.select(db.journalLines).get();
      expect(journalEntries, isEmpty);
      expect(journalLines, isEmpty);

      // Allocating next deal produces sequence 2
      final deal2 = await dealService.createDraftDealWithAllocatedNumber(
        targetPlatform: DevicePlatform.desktop,
      );
      expect(deal2.dealNumber, equals('D-DSK-000002'));
      expect(deal2.localSequence, equals(2));
    });

    test('DealNumber validation and comparison rules', () {
      final dn1 = DealNumber.parse('D-DSK-000001');
      final dn2 = DealNumber.parse('D-DSK-000002');
      final dnMOB = DealNumber.parse('D-MOB-000001');

      expect(dn1 < dn2, isTrue);
      expect(dn1.compareTo(dn2), lessThan(0));
      expect(
        dn1 == DealNumber.fromSequence(prefix: 'DSK', sequence: 1),
        isTrue,
      );

      expect(dn1.toString(), equals('D-DSK-000001'));
      expect(dnMOB.toString(), equals('D-MOB-000001'));

      expect(() => DealNumber.parse('INVALID-NUMBER'), throwsFormatException);
      expect(
        () => DealNumber.fromSequence(prefix: '', sequence: 1),
        throwsArgumentError,
      );
      expect(
        () => DealNumber.fromSequence(prefix: 'DSK', sequence: 0),
        throwsArgumentError,
      );
      expect(DealNumber.tryParse('NOT-VALID'), isNull);
    });
  });
}
