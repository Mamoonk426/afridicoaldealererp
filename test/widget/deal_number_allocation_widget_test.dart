import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deals/ui/deals_screen.dart';
import 'package:afridicoaldealererp/features/purchases/ui/purchase_draft_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Deal Number Allocation Widget Tests (CT-030)', () {
    testWidgets(
      'tapping New Coal Deal opens PurchaseDraftScreen (Mobile/Android)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        FlutterSecureStorage.setMockInitialValues({});
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        final uuidService = const UuidService();
        final deviceService = DeviceEnrollmentService(
          database: db,
          uuidService: uuidService,
          defaultPlatform: DevicePlatform.mobile,
        );
        final dealService = DealService(
          database: db,
          uuidService: uuidService,
          deviceEnrollmentService: deviceService,
        );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            uuidServiceProvider.overrideWithValue(uuidService),
            deviceEnrollmentServiceProvider.overrideWithValue(deviceService),
            dealServiceProvider.overrideWithValue(dealService),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: DealsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initially empty state
        expect(find.text('No coal deals registered yet'), findsOneWidget);

        // Tap "New Coal Deal" -> Navigates to PurchaseDraftScreen
        await tester.tap(find.text('New Coal Deal'));
        await tester.pumpAndSettle();

        expect(find.byType(PurchaseDraftScreen), findsOneWidget);
        expect(find.text('New Purchase Draft'), findsOneWidget);
      },
    );

    testWidgets(
      'allocates desktop prefix DSK on Windows/Desktop platform and streams to DealsScreen',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        FlutterSecureStorage.setMockInitialValues({});
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        final uuidService = const UuidService();
        final deviceService = DeviceEnrollmentService(
          database: db,
          uuidService: uuidService,
          defaultPlatform: DevicePlatform.desktop,
        );
        final dealService = DealService(
          database: db,
          uuidService: uuidService,
          deviceEnrollmentService: deviceService,
        );

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            uuidServiceProvider.overrideWithValue(uuidService),
            deviceEnrollmentServiceProvider.overrideWithValue(deviceService),
            dealServiceProvider.overrideWithValue(dealService),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: DealsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Allocate first deal
        final deal1 = await dealService.createDraftDealWithAllocatedNumber(
          targetPlatform: DevicePlatform.desktop,
        );
        expect(deal1.dealNumber, equals('D-DSK-000001'));
        expect(deal1.devicePrefix, equals('DSK'));
        await tester.pumpAndSettle();

        // Verify DSK prefix rendered in UI
        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('Seq #1 • Prefix: DSK'), findsOneWidget);
        expect(find.text('Draft (Unposted)'), findsOneWidget);

        // Allocate second deal monotonically
        final deal2 = await dealService.createDraftDealWithAllocatedNumber(
          targetPlatform: DevicePlatform.desktop,
        );
        expect(deal2.dealNumber, equals('D-DSK-000002'));
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000002'), findsOneWidget);
        expect(find.text('All Deals (2)'), findsOneWidget);
      },
    );
  });
}
