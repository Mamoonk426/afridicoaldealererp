import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/ui/trucks_drivers_screen.dart';

class _FakeTruckDriverService implements TruckDriverService {
  final List<TruckId> restoredTrucks = [];
  final List<DriverId> restoredDrivers = [];

  @override
  Future<void> unarchiveTruck(TruckId id) async {
    restoredTrucks.add(id);
  }

  @override
  Future<void> unarchiveDriver(DriverId id) async {
    restoredDrivers.add(id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final activeTruck = Truck(
    id: TruckId('00000000-0000-4000-8000-000000000001'),
    plateNumber: 'KHI-100',
    createdAt: DateTime.utc(2026, 1, 1),
  );
  final archivedTruck = Truck(
    id: TruckId('00000000-0000-4000-8000-000000000002'),
    plateNumber: 'KHI-200',
    archivedAt: DateTime.utc(2026, 2, 1),
    createdAt: DateTime.utc(2026, 1, 1),
  );
  final activeDriver = Driver(
    id: DriverId('10000000-0000-4000-8000-000000000001'),
    name: 'Ali',
    createdAt: DateTime.utc(2026, 1, 1),
  );
  final archivedDriver = Driver(
    id: DriverId('10000000-0000-4000-8000-000000000002'),
    name: 'Bilal',
    archivedAt: DateTime.utc(2026, 2, 1),
    createdAt: DateTime.utc(2026, 1, 1),
  );

  Widget buildApp(_FakeTruckDriverService fakeService) {
    return ProviderScope(
      overrides: [
        truckDriverServiceProvider.overrideWithValue(fakeService),
        trucksStreamProvider.overrideWith((_) => Stream.value([activeTruck])),
        allTrucksStreamProvider.overrideWith(
          (_) => Stream.value([activeTruck, archivedTruck]),
        ),
        driversStreamProvider.overrideWith((_) => Stream.value([activeDriver])),
        allDriversStreamProvider.overrideWith(
          (_) => Stream.value([activeDriver, archivedDriver]),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: TrucksDriversScreen()),
      ),
    );
  }

  group('TrucksDriversScreen Show Archived & Restore', () {
    testWidgets(
      'toggling Show archived reveals archived items and Restore works',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final fake = _FakeTruckDriverService();
        await tester.pumpWidget(buildApp(fake));
        await tester.pumpAndSettle();

        expect(find.text('KHI-200'), findsNothing);
        expect(find.text('Bilal'), findsNothing);

        await tester.tap(
          find.byKey(const ValueKey('show_archived_trucks_switch')),
        );
        await tester.pumpAndSettle();
        expect(find.text('KHI-200'), findsOneWidget);
        expect(find.text('Archived'), findsOneWidget);

        await tester.tap(
          find.byKey(ValueKey('truck_restore_btn_${archivedTruck.id.value}')),
        );
        await tester.pumpAndSettle();
        expect(fake.restoredTrucks, equals([archivedTruck.id]));
      },
    );

    testWidgets('no RenderFlex overflow at 390, 800, and 1440 widths', (
      tester,
    ) async {
      final fake = _FakeTruckDriverService();
      for (final width in [390.0, 800.0, 1440.0]) {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(buildApp(fake));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      addTearDown(tester.view.resetPhysicalSize);
    });
  });
}
