import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/sync/services/mutable_record_sync.dart';
import '../models/driver.dart';
import '../models/truck.dart';

class TruckDriverService {
  TruckDriverService({
    required db.AppDatabase database,
    required this.uuidService,
    String? dealerId,
    SupabaseClient? supabaseClient,
  }) : _db = database,
       _mutable = MutableRecordSync(database),
       _dealerId = dealerId ?? '00000000-0000-0000-0000-000000000001',
       _supabase = supabaseClient;

  final db.AppDatabase _db;
  final String _dealerId;
  final SupabaseClient? _supabase;
  final MutableRecordSync _mutable;
  final UuidService uuidService;

  String get dealerId => _supabase?.auth.currentUser?.id ?? _dealerId;

  Stream<List<Truck>> watchTrucks({bool includeArchived = false}) {
    final query = _db.select(_db.trucks)
      ..orderBy([(t) => OrderingTerm.asc(t.plateNumber)]);
    if (!includeArchived) query.where((t) => t.archivedAt.isNull());
    return query.watch().map((rows) => rows.map(_truck).toList());
  }

  Stream<List<Driver>> watchDrivers({bool includeArchived = false}) {
    final query = _db.select(_db.drivers)
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    if (!includeArchived) query.where((t) => t.archivedAt.isNull());
    return query.watch().map((rows) => rows.map(_driver).toList());
  }

  Future<Truck> createTruck({
    required String plateNumber,
    String? notes,
  }) async {
    final plate = _cleanPlate(plateNumber);
    if (plate.isEmpty) {
      throw const ValidationFailure(message: 'Truck plate number is required.');
    }
    final existing = await (_db.select(
      _db.trucks,
    )..where((t) => t.plateNumber.equals(plate))).get();
    if (existing.isNotEmpty) {
      throw ValidationFailure(message: 'Truck "$plate" already exists.');
    }
    final truck = Truck(
      id: uuidService.generateTruckId(),
      plateNumber: plate,
      notes: _optional(notes),
      createdAt: DateTime.now(),
    );
    await _db.transaction(() async {
      await _db
          .into(_db.trucks)
          .insert(
            db.TrucksCompanion.insert(
              id: truck.id.value,
              plateNumber: truck.plateNumber,
              notes: Value(truck.notes),
              createdAt: truck.createdAt,
            ),
          );
      await _queueTruck(truck.id);
    });
    return truck;
  }

  Future<Driver> createDriver({
    required String name,
    String? phone,
    String? cnic,
    String? notes,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const ValidationFailure(message: 'Driver name is required.');
    }
    final driver = Driver(
      id: uuidService.generateDriverId(),
      name: cleanName,
      phone: _optional(phone),
      cnic: _optional(cnic),
      notes: _optional(notes),
      createdAt: DateTime.now(),
    );
    await _db.transaction(() async {
      await _db
          .into(_db.drivers)
          .insert(
            db.DriversCompanion.insert(
              id: driver.id.value,
              name: driver.name,
              phone: Value(driver.phone),
              cnic: Value(driver.cnic),
              notes: Value(driver.notes),
              createdAt: driver.createdAt,
            ),
          );
      await _queueDriver(driver.id);
    });
    return driver;
  }

  Future<void> updateTruck({
    required TruckId id,
    required String plateNumber,
    String? notes,
  }) async {
    final plate = _cleanPlate(plateNumber);
    if (plate.isEmpty) {
      throw const ValidationFailure(message: 'Truck plate number is required.');
    }
    final current = await (_db.select(
      _db.trucks,
    )..where((t) => t.id.equals(id.value))).getSingleOrNull();
    if (current == null) {
      throw const InvalidReferenceFailure(message: 'Truck was not found.');
    }
    final duplicate =
        await (_db.select(_db.trucks)..where(
              (t) => t.plateNumber.equals(plate) & t.id.isNotIn([id.value]),
            ))
            .get();
    if (duplicate.isNotEmpty) {
      throw ValidationFailure(message: 'Truck "$plate" already exists.');
    }
    await _db.transaction(() async {
      await (_db.update(_db.trucks)..where((t) => t.id.equals(id.value))).write(
        db.TrucksCompanion(
          plateNumber: Value(plate),
          notes: Value(_optional(notes)),
        ),
      );
      await _queueTruck(id);
    });
  }

  Future<void> updateDriver({
    required DriverId id,
    required String name,
    String? phone,
    String? cnic,
    String? notes,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const ValidationFailure(message: 'Driver name is required.');
    }
    final current = await (_db.select(
      _db.drivers,
    )..where((d) => d.id.equals(id.value))).getSingleOrNull();
    if (current == null) {
      throw const InvalidReferenceFailure(message: 'Driver was not found.');
    }
    await _db.transaction(() async {
      await (_db.update(
        _db.drivers,
      )..where((d) => d.id.equals(id.value))).write(
        db.DriversCompanion(
          name: Value(cleanName),
          phone: Value(_optional(phone)),
          cnic: Value(_optional(cnic)),
          notes: Value(_optional(notes)),
        ),
      );
      await _queueDriver(id);
    });
  }

  Future<void> archiveTruck(TruckId id) async {
    await _db.transaction(() async {
      await (_db.update(_db.trucks)..where((t) => t.id.equals(id.value))).write(
        db.TrucksCompanion(archivedAt: Value(DateTime.now())),
      );
      await _queueTruck(id);
    });
  }

  Future<void> archiveDriver(DriverId id) async {
    await _db.transaction(() async {
      await (_db.update(_db.drivers)..where((d) => d.id.equals(id.value)))
          .write(db.DriversCompanion(archivedAt: Value(DateTime.now())));
      await _queueDriver(id);
    });
  }

  /// Restores an archived truck, blocking if an active truck already uses
  /// the same plate number.
  Future<void> unarchiveTruck(TruckId id) async {
    await _db.transaction(() async {
      final target = await (_db.select(
        _db.trucks,
      )..where((t) => t.id.equals(id.value))).getSingleOrNull();
      if (target == null) {
        throw StateError('Truck not found.');
      }
      final normalizedPlate = target.plateNumber.trim().toUpperCase();
      final activeTrucks = await (_db.select(
        _db.trucks,
      )..where((t) => t.archivedAt.isNull() & t.id.isNotValue(id.value))).get();
      final duplicate = activeTrucks.any(
        (t) => t.plateNumber.trim().toUpperCase() == normalizedPlate,
      );
      if (duplicate) {
        throw ArgumentError(
          'Cannot restore truck: an active truck with plate "${target.plateNumber}" already exists.',
        );
      }

      await (_db.update(_db.trucks)..where((t) => t.id.equals(id.value))).write(
        const db.TrucksCompanion(archivedAt: Value(null)),
      );
      await _queueTruck(id);
    });
  }

  /// Restores an archived driver.
  Future<void> unarchiveDriver(DriverId id) async {
    await _db.transaction(() async {
      await (_db.update(_db.drivers)..where((d) => d.id.equals(id.value)))
          .write(const db.DriversCompanion(archivedAt: Value(null)));
      await _queueDriver(id);
    });
  }

  /// Checks if a truck is referenced in any purchase or dispatch transaction.
  Future<bool> isTruckInUse(TruckId id) async {
    final purchasesWithTruck = await (_db.select(
      _db.purchases,
    )..where((p) => p.truckId.equals(id.value))).get();
    return purchasesWithTruck.isNotEmpty;
  }

  /// Deletes an unused truck. Strictly blocks deletion if referenced in transactions (CT-024).
  Future<void> deleteTruck(TruckId id) async {
    final current = await (_db.select(
      _db.trucks,
    )..where((t) => t.id.equals(id.value))).getSingleOrNull();
    if (current == null) {
      throw const InvalidReferenceFailure(message: 'Truck was not found.');
    }
    if (await isTruckInUse(id)) {
      throw ValidationFailure(
        message:
            'Cannot delete truck "${current.plateNumber}" because it is referenced in transactions. Archive it instead.',
      );
    }
    await _db.transaction(() async {
      await (_db.delete(_db.trucks)..where((t) => t.id.equals(id.value))).go();
      await _mutable.queue(
        dealerId: dealerId,
        type: 'TRUCK',
        id: id.value,
        record: const {},
        deleted: true,
      );
    });
  }

  /// Checks if a driver is referenced in any purchase or deal transaction.
  Future<bool> isDriverInUse(DriverId id) async {
    final purchasesWithDriver = await (_db.select(
      _db.purchases,
    )..where((p) => p.driverId.equals(id.value))).get();
    return purchasesWithDriver.isNotEmpty;
  }

  /// Deletes an unused driver. Strictly blocks deletion if referenced in transactions (CT-025).
  Future<void> deleteDriver(DriverId id) async {
    final current = await (_db.select(
      _db.drivers,
    )..where((d) => d.id.equals(id.value))).getSingleOrNull();
    if (current == null) {
      throw const InvalidReferenceFailure(message: 'Driver was not found.');
    }
    if (await isDriverInUse(id)) {
      throw ValidationFailure(
        message:
            'Cannot delete driver "${current.name}" because they are referenced in transactions. Archive them instead.',
      );
    }
    await _db.transaction(() async {
      await (_db.delete(_db.drivers)..where((d) => d.id.equals(id.value))).go();
      await _mutable.queue(
        dealerId: dealerId,
        type: 'DRIVER',
        id: id.value,
        record: const {},
        deleted: true,
      );
    });
  }

  Future<List<Truck>> getTrucks({bool includeArchived = false}) async {
    final query = _db.select(_db.trucks)
      ..orderBy([(t) => OrderingTerm.asc(t.plateNumber)]);
    if (!includeArchived) query.where((t) => t.archivedAt.isNull());
    final rows = await query.get();
    return rows.map(_truck).toList();
  }

  Future<List<Driver>> getDrivers({bool includeArchived = false}) async {
    final query = _db.select(_db.drivers)
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    if (!includeArchived) query.where((t) => t.archivedAt.isNull());
    final rows = await query.get();
    return rows.map(_driver).toList();
  }

  Future<Truck?> getTruckById(TruckId id) async {
    final row = await (_db.select(
      _db.trucks,
    )..where((t) => t.id.equals(id.value))).getSingleOrNull();
    return row == null ? null : _truck(row);
  }

  Future<Driver?> getDriverById(DriverId id) async {
    final row = await (_db.select(
      _db.drivers,
    )..where((d) => d.id.equals(id.value))).getSingleOrNull();
    return row == null ? null : _driver(row);
  }

  String _cleanPlate(String value) => value.trim().toUpperCase();

  Future<void> _queueTruck(TruckId id) async {
    final row = await (_db.select(
      _db.trucks,
    )..where((t) => t.id.equals(id.value))).getSingle();
    await _mutable.queue(
      dealerId: dealerId,
      type: 'TRUCK',
      id: id.value,
      record: row.toJson(),
    );
  }

  Future<void> _queueDriver(DriverId id) async {
    final row = await (_db.select(
      _db.drivers,
    )..where((d) => d.id.equals(id.value))).getSingle();
    await _mutable.queue(
      dealerId: dealerId,
      type: 'DRIVER',
      id: id.value,
      record: row.toJson(),
    );
  }

  String? _optional(String? value) =>
      value?.trim().isEmpty ?? true ? null : value!.trim();

  Truck _truck(db.Truck row) => Truck(
    id: TruckId(row.id),
    plateNumber: row.plateNumber,
    notes: row.notes,
    archivedAt: row.archivedAt,
    createdAt: row.createdAt,
  );

  Driver _driver(db.Driver row) => Driver(
    id: DriverId(row.id),
    name: row.name,
    phone: row.phone,
    cnic: row.cnic,
    notes: row.notes,
    archivedAt: row.archivedAt,
    createdAt: row.createdAt,
  );
}
