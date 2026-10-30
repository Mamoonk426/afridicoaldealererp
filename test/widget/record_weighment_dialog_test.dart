import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/weighbridge/providers/weighbridge_providers.dart';
import 'package:afridicoaldealererp/features/weighbridge/ui/record_weighment_dialog.dart';

class FakeWeighbridgeService extends WeighbridgeService {
  FakeWeighbridgeService(AppDatabase database) : super(db: database);

  WeighmentDraft? lastDraft;
  bool shouldThrow = false;

  @override
  Future<WeighmentRecord> recordWeighment({
    required WeighmentDraft draft,
    OperationId? operationId,
  }) async {
    lastDraft = draft;
    if (shouldThrow) {
      throw Exception('Simulated weighbridge scale communication error');
    }
    final net = draft.computeNetWeight();
    return WeighmentRecord(
      id: WeighmentId('11111111-1111-4111-8111-111111111111'),
      dealId: draft.dealId,
      dealNumber: 'D-DSK-000001',
      grossWeight: draft.grossWeight,
      tareWeight: draft.tareWeight,
      netWeight: net,
      shortage: WeightMt.zero(),
      weighmentDate: draft.weighmentDate,
      scaleName: draft.scaleName,
      slipNumber: draft.slipNumber,
      createdAt: DateTime.now(),
    );
  }
}

void main() {
  group('RecordWeighmentDialog Widget Tests (CT-061)', () {
    late AppDatabase db;
    late FakeWeighbridgeService fakeService;
    final dealId = DealId('33333333-3333-4333-8333-333333333333');

    final testDeal = Deal(
      id: dealId,
      dealerId: 'dealer-1',
      dealNumber: 'D-DSK-000001',
      devicePrefix: 'DSK',
      localSequence: 1,
      status: DealStatus.pendingSale,
      isReversed: false,
      createdAt: DateTime(2026, 10, 25),
      updatedAt: DateTime(2026, 10, 25),
    );

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      fakeService = FakeWeighbridgeService(db);
    });

    tearDown(() async {
      await db.close();
    });

    Widget createSubject({DealId? preselectedDealId}) {
      return ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          weighbridgeServiceProvider.overrideWithValue(fakeService),
          dealsStreamProvider.overrideWith((ref) => Stream.value([testDeal])),
          dealAggregateStreamProvider(
            dealId,
          ).overrideWith((ref) => Stream.value(DealAggregate(deal: testDeal))),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: RecordWeighmentDialog(preselectedDealId: preselectedDealId),
          ),
        ),
      );
    }

    testWidgets('renders all weighment fields and preselected deal', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      await tester.pumpWidget(createSubject(preselectedDealId: dealId));
      await tester.pumpAndSettle();

      expect(find.text('Record Weighbridge Slip'), findsOneWidget);
      expect(find.text('D-DSK-000001 (Selected Deal)'), findsOneWidget);
      expect(find.text('Weighment Date *'), findsOneWidget);
      expect(find.text('Weighbridge Slip # (Optional)'), findsOneWidget);
      expect(
        find.text('Weighbridge Scale Name / Location (Optional)'),
        findsOneWidget,
      );
      expect(find.text('Gross Truck Weight (MT) *'), findsOneWidget);
      expect(find.text('Empty Tare Weight (MT) *'), findsOneWidget);
      expect(find.text('Save Weighbridge Slip'), findsOneWidget);
    });

    testWidgets('toggles between Gross & Tare and Direct Net MT modes', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      await tester.pumpWidget(createSubject(preselectedDealId: dealId));
      await tester.pumpAndSettle();

      // Starts in Gross & Tare mode
      expect(find.text('Gross Truck Weight (MT) *'), findsOneWidget);
      expect(find.text('Empty Tare Weight (MT) *'), findsOneWidget);
      expect(find.text('Verified Net Coal Weight (MT) *'), findsNothing);

      // Tap Direct Net mode
      await tester.tap(find.text('Direct Net MT'));
      await tester.pumpAndSettle();

      expect(find.text('Gross Truck Weight (MT) *'), findsNothing);
      expect(find.text('Empty Tare Weight (MT) *'), findsNothing);
      expect(find.text('Verified Net Coal Weight (MT) *'), findsOneWidget);
    });

    testWidgets('shows error when gross weight is less than tare weight', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      await tester.pumpWidget(createSubject(preselectedDealId: dealId));
      await tester.pumpAndSettle();

      // Enter Gross 14 MT and Tare 15 MT
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Gross Truck Weight (MT) *'),
        '14.000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Empty Tare Weight (MT) *'),
        '15.000',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Weighbridge Slip'));
      await tester.pumpAndSettle();

      expect(
        find.text('Gross weight cannot be less than empty tare weight.'),
        findsOneWidget,
      );
      expect(fakeService.lastDraft, isNull);
    });

    testWidgets('successfully records weighment slip with Gross and Tare', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      await tester.pumpWidget(createSubject(preselectedDealId: dealId));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Weighbridge Scale Name / Location (Optional)',
        ),
        'Chamalang Scale #1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Weighbridge Slip # (Optional)'),
        'SLIP-9921',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Gross Truck Weight (MT) *'),
        '42.500',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Empty Tare Weight (MT) *'),
        '14.200',
      );
      await tester.pumpAndSettle();

      // Live net calculation should display 28.300 MT (42.500 - 14.200)
      expect(find.text('28.300 MT (28300 kg)'), findsOneWidget);

      await tester.tap(find.text('Save Weighbridge Slip'));
      await tester.pumpAndSettle();

      expect(fakeService.lastDraft, isNotNull);
      expect(fakeService.lastDraft!.dealId, equals(dealId));
      expect(fakeService.lastDraft!.scaleName, equals('Chamalang Scale #1'));
      expect(fakeService.lastDraft!.slipNumber, equals('SLIP-9921'));
      expect(fakeService.lastDraft!.computeNetWeight().inKg, equals(28300));
    });
  });
}
