import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Driver, Truck;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/supabase_client/providers/supabase_providers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';

void main() {
  late AppDatabase db;
  late TruckDriverService service;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement('SELECT 1');
    service = TruckDriverService(
      database: db,
      uuidService: const UuidService(),
      supabaseClient: null,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('TruckDriverService & Providers (Archived Trucks/Drivers)', () {
    test('trucksStreamProvider is active-only while allTrucksStreamProvider includes archived', () async {
      final t1 = await service.createTruck(plateNumber: 'KHI-101');
      final t2 = await service.createTruck(plateNumber: 'KHI-102');
      await service.archiveTruck(t2.id);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          truckDriverServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);

      final active = await container.read(trucksStreamProvider.future);
      final all = await container.read(allTrucksStreamProvider.future);

      expect(active.map((t) => t.id), equals([t1.id]));
      expect(all.map((t) => t.id), containsAll([t1.id, t2.id]));
    });

    test('driversStreamProvider is active-only while allDriversStreamProvider includes archived', () async {
      final d1 = await service.createDriver(name: 'Ali');
      final d2 = await service.createDriver(name: 'Bilal');
      await service.archiveDriver(d2.id);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          truckDriverServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);

      final active = await container.read(driversStreamProvider.future);
      final all = await container.read(allDriversStreamProvider.future);

      expect(active.map((d) => d.id), equals([d1.id]));
      expect(all.map((d) => d.id), containsAll([d1.id, d2.id]));
    });

    test(
      'unarchiveTruck blocks restoring when plate duplicates an active truck',
      () async {
        final t1 = await service.createTruck(plateNumber: 'LHR-555');
        await service.archiveTruck(t1.id);
        await db
            .into(db.trucks)
            .insert(
              TrucksCompanion.insert(
                id: const UuidService().generate(),
                plateNumber: 'lhr-555',
                createdAt: DateTime.now(),
              ),
            );

        await expectLater(
          () => service.unarchiveTruck(t1.id),
          throwsA(isA<ArgumentError>()),
        );
      },
    );

    test('unarchiveTruck and unarchiveDriver clear archivedAt and queue sync outbox', () async {
      final t1 = await service.createTruck(plateNumber: 'ISB-999');
      final d1 = await service.createDriver(name: 'Usman');
      await service.archiveTruck(t1.id);
      await service.archiveDriver(d1.id);

      final beforeCount = (await db.select(db.syncOutbox).get()).length;

      await service.unarchiveTruck(t1.id);
      await service.unarchiveDriver(d1.id);

      final trucks = await service.watchTrucks().first;
      final drivers = await service.watchDrivers().first;
      expect(trucks.any((t) => t.id == t1.id && !t.isArchived), isTrue);
      expect(drivers.any((d) => d.id == d1.id && !d.isArchived), isTrue);

      final afterCount = (await db.select(db.syncOutbox).get()).length;
      expect(afterCount, greaterThan(beforeCount));
    });
  });
}
