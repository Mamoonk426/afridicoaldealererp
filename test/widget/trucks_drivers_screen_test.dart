import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/widgets/erp_components.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Driver, Truck;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/ui/trucks_drivers_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TrucksDriversScreen Widget Tests (CT-024 & CT-025)', () {
    late AppDatabase db;
    late TruckDriverService service;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = TruckDriverService(
        database: db,
        uuidService: const UuidService(),
      );

      // Pre-seed a truck and a driver
      await service.createTruck(
        plateNumber: 'TK-786',
        notes: 'Bedford 10-wheeler',
      );
      await service.createDriver(
        name: 'Gul Muhammad',
        phone: '+92 301 7778899',
      );
    });

    tearDown(() async {
      await db.close();
    });

    final t1 = Truck(
      id: TruckId('33333333-3333-4333-8333-333333333333'),
      plateNumber: 'TK-786',
      notes: 'Bedford 10-wheeler',
      createdAt: DateTime.now(),
    );

    final d1 = Driver(
      id: DriverId('44444444-4444-4444-8444-444444444444'),
      name: 'Gul Muhammad',
      phone: '+92 301 7778899',
      createdAt: DateTime.now(),
    );

    Widget createWidget({List<Truck>? trucks, List<Driver>? drivers}) {
      return ProviderScope(
        overrides: [
          trucksStreamProvider.overrideWith(
            (ref) => Stream.value(trucks ?? [t1]),
          ),
          driversStreamProvider.overrideWith(
            (ref) => Stream.value(drivers ?? [d1]),
          ),
          truckDriverServiceProvider.overrideWithValue(service),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: TrucksDriversScreen()),
        ),
      );
    }

    testWidgets(
      'renders Trucks tab with pre-seeded truck and allows adding new truck',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        expect(find.text('Trucks & Drivers'), findsOneWidget);
        expect(find.text('TK-786'), findsOneWidget);
        expect(find.text('Bedford 10-wheeler'), findsOneWidget);

        // Tap Add Truck
        final addTruckButton = find.text('Add Truck');
        expect(addTruckButton, findsOneWidget);
        await tester.tap(addTruckButton);
        await tester.pumpAndSettle();

        // Modal dialog appears
        expect(find.text('Plate number'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Plate number'),
          'QTA-999',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Notes'),
          'Hino FM 6-wheeler',
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        // Verify service recorded the new truck
        final allTrucks = await service.getTrucks();
        expect(allTrucks.any((t) => t.plateNumber == 'QTA-999'), isTrue);
      },
    );

    testWidgets('truck creation uses the shared form surface and actions', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Truck'));
      await tester.pumpAndSettle();

      expect(find.byType(ErpFormSurface), findsOneWidget);
      expect(find.byType(ErpFormActions), findsOneWidget);
      expect(find.text('Plate number'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(ErpFormSurface), findsNothing);
    });

    testWidgets('switches to Drivers tab and displays pre-seeded driver', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Tap Drivers tab
      await tester.tap(find.text('Drivers'));
      await tester.pumpAndSettle();

      expect(find.text('Gul Muhammad'), findsOneWidget);
      expect(find.text('+92 301 7778899'), findsOneWidget);
    });

    testWidgets('empty fleet tabs offer actions without an oversized panel', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget(trucks: [], drivers: []));
      await tester.pumpAndSettle();

      expect(find.text('No trucks configured'), findsOneWidget);
      expect(find.textContaining('Add your first truck'), findsOneWidget);
      final truckAction = find.widgetWithText(
        ElevatedButton,
        'Add Truck',
      );
      expect(truckAction, findsWidgets);

      await tester.tap(find.text('Drivers'));
      await tester.pumpAndSettle();

      expect(find.text('No drivers configured'), findsOneWidget);
      expect(find.textContaining('Add a driver once'), findsOneWidget);
    });

    testWidgets('renders expandable cards on mobile width (< 600px)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Verify mobile truck card exists
      final truckCard = find.byKey(ValueKey('truck_card_${t1.id.value}'));
      expect(truckCard, findsOneWidget);

      // Before expansion, edit button is not visible
      expect(find.byKey(ValueKey('edit_truck_${t1.id.value}')), findsNothing);

      // Tap to expand
      await tester.tap(truckCard);
      await tester.pumpAndSettle();

      // Now edit button and secondary details are visible
      expect(find.byKey(ValueKey('edit_truck_${t1.id.value}')), findsOneWidget);
      expect(find.text('Plate Number'), findsOneWidget);

      // Switch to Drivers tab
      await tester.tap(find.text('Drivers'));
      await tester.pumpAndSettle();

      // Verify mobile driver card exists
      final driverCard = find.byKey(ValueKey('driver_card_${d1.id.value}'));
      expect(driverCard, findsOneWidget);

      // Before expansion, edit driver button is not visible
      expect(find.byKey(ValueKey('edit_driver_${d1.id.value}')), findsNothing);

      // Tap to expand
      await tester.tap(driverCard);
      await tester.pumpAndSettle();

      // Now edit button and driver name are visible
      expect(
        find.byKey(ValueKey('edit_driver_${d1.id.value}')),
        findsOneWidget,
      );
      expect(find.text('Driver Name'), findsOneWidget);
    });
  });
}
