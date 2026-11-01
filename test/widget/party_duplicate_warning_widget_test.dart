import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart' hide Party;
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/parties/ui/party_form_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PartyFormScreen Duplicate Warning Widget Tests (CT-023)', () {
    late AppDatabase db;
    late PartyService partyService;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      partyService = PartyService(
        database: db,
        uuidService: const UuidService(),
        dealerId: 'dealer-0001',
      );

      // Pre-seed an existing party
      await partyService.createParty(
        name: 'Al-Madina Coal Traders',
        phone: '+92 300 1234567',
        address: 'Sariab Road, Quetta',
        notes: 'Main wholesale supplier',
      );
    });

    tearDown(() async {
      await db.close();
    });

    Widget createWidget() {
      return ProviderScope(
        overrides: [partyServiceProvider.overrideWithValue(partyService)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: PartyFormScreen()),
        ),
      );
    }

    testWidgets(
      'shows duplicate warning banner when typing matching party name',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Find the Name field and enter a matching name
        final nameField = find.widgetWithText(
          TextFormField,
          'Party / Business Name *',
        );
        expect(nameField, findsOneWidget);

        await tester.enterText(nameField, 'Al-Madina Coal Traders');
        // Advance past debounce timer
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        // Verify the warning banner is displayed
        expect(
          find.textContaining('Potential Duplicate Name Detected'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Existing party records with similar normalized names were found',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Al-Madina Coal Traders (+92 300 1234567, Sariab Road, Quetta)',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'deliberate submission succeeds despite duplicate warning without auto-merge',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Fill in all required fields
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Party / Business Name *'),
          'Al-Madina Coal Traders',
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        // Warning appears
        expect(
          find.textContaining('Potential Duplicate Name Detected'),
          findsOneWidget,
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Contact Phone Number *'),
          '+92 321 9998888',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Yard / Business Address *'),
          'Hub Chowki Industrial Zone, Lasbela',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Internal Notes / Remarks *'),
          'Second distinct company with same trade name',
        );
        await tester.pumpAndSettle();

        // Button is enabled and clickable
        final createButton = find.text('Create Party');
        expect(createButton, findsOneWidget);
        await tester.ensureVisible(createButton);
        await tester.pumpAndSettle();
        await tester.tap(createButton);
        await tester.pumpAndSettle();

        // Verify two parties now exist in DB (no auto-merge)
        final allParties = await partyService.getParties();
        expect(allParties, hasLength(2));
        expect(allParties.first.id, isNot(equals(allParties.last.id)));
        expect(allParties.any((p) => p.phone == '+92 300 1234567'), isTrue);
        expect(allParties.any((p) => p.phone == '+92 321 9998888'), isTrue);
      },
    );
  });
}
