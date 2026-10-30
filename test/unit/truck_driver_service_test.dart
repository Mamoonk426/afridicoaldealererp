import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Driver, Truck;
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/services/truck_driver_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TruckDriverService Unit Tests (CT-024 & CT-025)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late TruckDriverService service;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      service = TruckDriverService(database: db, uuidService: uuidService);
    });

    tearDown(() async {
      await db.close();
    });

    group('CT-024: Truck Directory & Editor', () {
      test(
        'creates truck with normalized uppercase plate and optional notes',
        () async {
          final truck = await service.createTruck(
            plateNumber: '  tka-786  ',
            notes: 'Bedford 10-wheeler',
          );

          expect(truck.plateNumber, equals('TKA-786'));
          expect(truck.notes, equals('Bedford 10-wheeler'));
          expect(truck.isArchived, isFalse);

          final stored = await service.getTruckById(truck.id);
          expect(stored, isNotNull);
          expect(stored!.plateNumber, equals('TKA-786'));
        },
      );

      test('rejects empty or whitespace plate number', () async {
        expect(
          () => service.createTruck(plateNumber: '   '),
          throwsA(isA<ValidationFailure>()),
        );
      });

      test('rejects duplicate plate number (case insensitive)', () async {
        await service.createTruck(plateNumber: 'TK-1234');

        expect(
          () => service.createTruck(plateNumber: 'tk-1234'),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('already exists'),
            ),
          ),
        );
      });

      test('updateTruck updates plate and notes', () async {
        final truck = await service.createTruck(
          plateNumber: 'KBL-999',
          notes: 'Old note',
        );
        await service.updateTruck(
          id: truck.id,
          plateNumber: 'KBL-9999',
          notes: 'New note',
        );

        final updated = await service.getTruckById(truck.id);
        expect(updated!.plateNumber, equals('KBL-9999'));
        expect(updated.notes, equals('New note'));
      });

      test(
        'archiveTruck soft-archives truck and excludes from active list',
        () async {
          final truck = await service.createTruck(plateNumber: 'QTA-555');
          await service.archiveTruck(truck.id);

          final active = await service.getTrucks(includeArchived: false);
          expect(active, isEmpty);

          final all = await service.getTrucks(includeArchived: true);
          expect(all, hasLength(1));
          expect(all.first.isArchived, isTrue);
        },
      );

      test('unused truck can be deleted cleanly', () async {
        final truck = await service.createTruck(plateNumber: 'LHR-101');
        await service.deleteTruck(truck.id);

        final remaining = await service.getTrucks(includeArchived: true);
        expect(remaining, isEmpty);
      });

      test(
        'CT-024 Acceptance: deleting truck referenced in purchase is PREVENTED',
        () async {
          final truck = await service.createTruck(plateNumber: 'PR-900');

          // Seed dependent purchase referencing truck
          await db
              .into(db.parties)
              .insert(
                PartiesCompanion.insert(
                  id: 'supplier-1',
                  dealerId: 'dealer-1',
                  name: 'Balochistan Mines Ltd',
                  normalizedName: 'balochistan mines ltd',
                  createdAt: DateTime.now(),
                  updatedAt: DateTime.now(),
                ),
              );
          await db
              .into(db.deals)
              .insert(
                DealsCompanion.insert(
                  id: 'deal-1',
                  dealerId: 'dealer-1',
                  dealNumber: 'D-DSK-0001',
                  devicePrefix: 'DSK',
                  localSequence: 1,
                  status: 'Draft',
                  createdAt: DateTime.now(),
                  updatedAt: DateTime.now(),
                ),
              );
          await db
              .into(db.purchases)
              .insert(
                PurchasesCompanion.insert(
                  id: 'purchase-1',
                  dealId: 'deal-1',
                  supplierPartyId: 'supplier-1',
                  truckId: Value(truck.id.value),
                  purchaseDate: '2026-10-27',
                  purchasedWeightKg: 40000,
                  ratePaisaPerMt: 3500000,
                  totalAmountPaisa: 140000000,
                  status: 'draft',
                  createdAt: DateTime.now(),
                ),
              );

          // Hard deletion must be prevented
          expect(
            () => service.deleteTruck(truck.id),
            throwsA(
              isA<ValidationFailure>().having(
                (e) => e.message,
                'message',
                contains('referenced in transactions'),
              ),
            ),
          );

          // Truck still exists in registry
          final stillExists = await service.getTruckById(truck.id);
          expect(stillExists, isNotNull);
        },
      );
    });

    group('CT-025: Driver Directory & Editor', () {
      test('creates driver with contact, CNIC, and notes', () async {
        final driver = await service.createDriver(
          name: 'Gul Muhammad',
          phone: '+92 301 7778899',
          cnic: '54400-1234567-1',
          notes: 'Experienced mountain route driver',
        );

        expect(driver.name, equals('Gul Muhammad'));
        expect(driver.phone, equals('+92 301 7778899'));
        expect(driver.cnic, equals('54400-1234567-1'));
        expect(driver.isArchived, isFalse);

        final stored = await service.getDriverById(driver.id);
        expect(stored, isNotNull);
        expect(stored!.name, equals('Gul Muhammad'));
      });

      test('rejects empty driver name', () async {
        expect(
          () => service.createDriver(name: '   '),
          throwsA(isA<ValidationFailure>()),
        );
      });

      test('updateDriver modifies profile fields', () async {
        final driver = await service.createDriver(
          name: 'Abdul Wali',
          phone: '+92 300 1112233',
        );
        await service.updateDriver(
          id: driver.id,
          name: 'Abdul Wali Khan',
          phone: '+92 300 9998877',
          notes: 'Updated contact number',
        );

        final updated = await service.getDriverById(driver.id);
        expect(updated!.name, equals('Abdul Wali Khan'));
        expect(updated.phone, equals('+92 300 9998877'));
        expect(updated.notes, equals('Updated contact number'));
      });

      test(
        'archiveDriver soft-archives driver and excludes from active list',
        () async {
          final driver = await service.createDriver(name: 'Noor Khan');
          await service.archiveDriver(driver.id);

          final active = await service.getDrivers(includeArchived: false);
          expect(active, isEmpty);

          final all = await service.getDrivers(includeArchived: true);
          expect(all, hasLength(1));
          expect(all.first.isArchived, isTrue);
        },
      );

      test('unused driver can be deleted cleanly', () async {
        final driver = await service.createDriver(name: 'Temporary Driver');
        await service.deleteDriver(driver.id);

        final remaining = await service.getDrivers(includeArchived: true);
        expect(remaining, isEmpty);
      });

      test('CT-025 Acceptance: deleting driver referenced in purchase is PREVENTED', () async {
        final driver = await service.createDriver(name: 'Sher Khan');

        // Seed dependent purchase referencing driver
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: 'supplier-2',
                dealerId: 'dealer-1',
                name: 'Harnai Coal Colliery',
                normalizedName: 'harnai coal colliery',
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            );
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: 'deal-2',
                dealerId: 'dealer-1',
                dealNumber: 'D-DSK-0002',
                devicePrefix: 'DSK',
                localSequence: 2,
                status: 'Draft',
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            );
        await db
            .into(db.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'purchase-2',
                dealId: 'deal-2',
                supplierPartyId: 'supplier-2',
                driverId: Value(driver.id.value),
                purchaseDate: '2026-10-27',
                purchasedWeightKg: 35000,
                ratePaisaPerMt: 3200000,
                totalAmountPaisa: 112000000,
                status: 'draft',
                createdAt: DateTime.now(),
              ),
            );

        // Hard deletion must be prevented
        expect(
          () => service.deleteDriver(driver.id),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('referenced in transactions'),
            ),
          ),
        );

        final stillExists = await service.getDriverById(driver.id);
        expect(stillExists, isNotNull);
      });

      test('CT-025 Acceptance: existing deal association remains stable when driver profile is edited', () async {
        final driver = await service.createDriver(
          name: 'Initial Name',
          phone: '+92 300 0000000',
        );

        // Associate with purchase
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: 'supplier-3',
                dealerId: 'dealer-1',
                name: 'Duki Coal Mines',
                normalizedName: 'duki coal mines',
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            );
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: 'deal-3',
                dealerId: 'dealer-1',
                dealNumber: 'D-DSK-0003',
                devicePrefix: 'DSK',
                localSequence: 3,
                status: 'Draft',
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            );
        await db
            .into(db.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'purchase-3',
                dealId: 'deal-3',
                supplierPartyId: 'supplier-3',
                driverId: Value(driver.id.value),
                purchaseDate: '2026-10-27',
                purchasedWeightKg: 38000,
                ratePaisaPerMt: 3400000,
                totalAmountPaisa: 129200000,
                status: 'draft',
                createdAt: DateTime.now(),
              ),
            );

        // Edit driver profile
        await service.updateDriver(
          id: driver.id,
          name: 'Corrected Driver Name',
          phone: '+92 300 9999999',
          notes: 'Updated contact after deal created',
        );

        // Verify purchase row association is intact and points to same UUID
        final purchase = await (db.select(
          db.purchases,
        )..where((p) => p.id.equals('purchase-3'))).getSingle();
        expect(purchase.driverId, equals(driver.id.value));

        // Profile reflects updated data
        final updatedDriver = await service.getDriverById(driver.id);
        expect(updatedDriver!.name, equals('Corrected Driver Name'));
      });
    });
  });
}
