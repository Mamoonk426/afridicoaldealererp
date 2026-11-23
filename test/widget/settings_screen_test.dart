import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/settings/ui/settings_screen.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._initial);
  DealerProfile _initial;

  @override
  Future<DealerProfile> build() async => _initial;

  @override
  Future<void> updateProfile({
    required String businessName,
    String? contactPhone,
    String? address,
  }) async {
    _initial = _initial.copyWith(
      businessName: businessName,
      contactPhone: contactPhone,
      address: address,
      updatedAt: DateTime.now(),
    );
    state = AsyncData(_initial);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final testProfile = DealerProfile(
    id: 'test-dealer-profile-id',
    businessName: 'Afridi Coal Traders',
    contactPhone: '+92 300 1234567',
    address: 'Ring Road, Peshawar, KP',
    currency: 'PKR',
    weightUnit: 'MT',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final testDevice = DeviceInstallation(
    id: DeviceId('33333333-3333-4333-8333-333333333333'),
    deviceUuid: '22222222-2222-4222-8222-222222222222',
    devicePrefix: 'DSK',
    platform: DevicePlatform.desktop,
    nextDealSeq: 1,
    isActive: true,
    createdAt: DateTime.now(),
  );

  Widget createWidget({DealerProfile? profile, DeviceInstallation? device}) {
    return ProviderScope(
      overrides: [
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(profile ?? testProfile),
        ),
        currentDeviceProvider.overrideWith((ref) async => device ?? testDevice),
        trucksStreamProvider.overrideWith((ref) => Stream.value(const [])),
        driversStreamProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: SettingsScreen()),
      ),
    );
  }

  group('SettingsScreen Widget Tests (CT-021)', () {
    testWidgets(
      'renders dealer business profile, fixed baselines, and device prefix',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        expect(find.text('Settings & Data Management'), findsOneWidget);
        expect(find.text('Afridi Coal Traders'), findsOneWidget);
        expect(find.textContaining('Peshawar'), findsOneWidget);
        expect(find.text('Currency: PKR'), findsOneWidget);
        expect(find.text('Weight Unit: MT'), findsOneWidget);

        // Verify active device installation details
        expect(find.text('Device: DSK'), findsOneWidget);
        expect(
          find.textContaining('Deal numbers start with D-DSK-'),
          findsOneWidget,
        );

        // Verify Local Security PIN section
        expect(find.text('Local Security PIN'), findsOneWidget);
        expect(find.text('Change PIN'), findsOneWidget);
      },
    );

    testWidgets(
      'editing business profile updates business name and reflects in UI',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Tap Edit Profile button
        await tester.tap(find.text('Edit Profile'));
        await tester.pumpAndSettle();

        expect(find.text('Edit Business Profile'), findsOneWidget);
        expect(find.text('Save Changes'), findsOneWidget);

        // Edit name field
        final nameField = find.widgetWithText(
          TextFormField,
          'Business Trading Name *',
        );
        expect(nameField, findsOneWidget);
        await tester.enterText(nameField, 'Afridi Global Coal Corporation');
        await tester.pumpAndSettle();

        // Tap Save Changes
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        // Verify updated name is now rendered on Settings screen
        expect(find.text('Afridi Global Coal Corporation'), findsOneWidget);
        expect(
          find.text('Business profile updated successfully.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('groups settings by business and operations at desktop', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      expect(find.text('Business & Access'), findsOneWidget);
      expect(find.text('Operations & Data'), findsOneWidget);
      expect(find.text('Business Information'), findsOneWidget);
      expect(find.text('Security & Access'), findsOneWidget);
      expect(find.text('Data Synchronization'), findsOneWidget);
      expect(find.text('Backup & Recovery'), findsOneWidget);
      expect(find.text('Financial Corrections'), findsOneWidget);
    });

    testWidgets('does not show the transport directory in Settings', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      expect(find.text('Truck & Driver Directory'), findsNothing);
      expect(find.text('Open Directory'), findsNothing);
    });
  });
}
