import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart' hide Driver, Truck;
import '../../../core/identity/identity_providers.dart';
import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../models/driver.dart';
import '../models/truck.dart';
import '../services/truck_driver_service.dart';

export '../models/driver.dart';
export '../models/truck.dart';
export '../services/truck_driver_service.dart';

final truckDriverServiceProvider = Provider<TruckDriverService>((ref) {
  return TruckDriverService(
    database: ref.watch(appDatabaseProvider),
    uuidService: ref.watch(uuidServiceProvider),
    dealerId:
        ref.watch(supabaseClientProvider).auth.currentUser?.id ??
        '00000000-0000-0000-0000-000000000001',
  );
});

final trucksStreamProvider = StreamProvider<List<Truck>>((ref) {
  return ref.watch(truckDriverServiceProvider).watchTrucks();
});

final driversStreamProvider = StreamProvider<List<Driver>>((ref) {
  return ref.watch(truckDriverServiceProvider).watchDrivers();
});
