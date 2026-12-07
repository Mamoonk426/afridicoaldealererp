import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/dispatches/ui/dispatches_screen.dart';
import 'package:afridicoaldealererp/features/weighbridge/providers/weighbridge_providers.dart';

DeliveryRecord _makeDelivery({
  required String id,
  required String dealNumber,
  required int deliveredKg,
  required int shortageKg,
  String? slipNumber,
  String? location,
  String? receiverName,
}) {
  return DeliveryRecord(
    id: DeliveryId('00000000-0000-4000-8000-00000000000$id'),
    dealId: DealId('10000000-0000-4000-8000-00000000000$id'),
    dealNumber: dealNumber,
    deliveryDate: BusinessDate.fromDateTime(DateTime.utc(2026, 3, 10)),
    deliveredWeight: WeightMt.fromKg(deliveredKg),
    shortage: WeightMt.fromKg(shortageKg),
    status: DeliveryStatus.confirmed,
    confirmedAt: DateTime.utc(2026, 3, 10),
    receivingSlipNumber: slipNumber,
    destinationLocation: location,
    receiverName: receiverName,
    createdAt: DateTime.utc(2026, 3, 10),
  );
}

WeighmentRecord _makeWeighment({
  required String id,
  required String dealNumber,
  required int netKg,
  required int shortageKg,
}) {
  return WeighmentRecord(
    id: WeighmentId('20000000-0000-4000-8000-00000000000$id'),
    dealId: DealId('10000000-0000-4000-8000-00000000000$id'),
    dealNumber: dealNumber,
    weighmentDate: BusinessDate.fromDateTime(DateTime.utc(2026, 3, 9)),
    netWeight: WeightMt.fromKg(netKg),
    shortage: WeightMt.fromKg(shortageKg),
    slipNumber: 'WB-$id',
    scaleName: 'Main Scale',
    createdAt: DateTime.utc(2026, 3, 9),
  );
}

void main() {
  Widget buildTestApp({
    required List<DeliveryRecord> deliveries,
    List<WeighmentRecord> weighments = const [],
  }) {
    return ProviderScope(
      overrides: [
        allDeliveriesStreamProvider.overrideWith(
          (_) => Stream.value(deliveries),
        ),
        allWeighmentsProvider.overrideWith((_) => Stream.value(weighments)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: DispatchesScreen()),
      ),
    );
  }

  group('DispatchesScreen Widget Tests (Deliveries Only)', () {
    testWidgets(
      'renders Dispatches title, no segment switcher, and empty state',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(buildTestApp(deliveries: const []));
        await tester.pumpAndSettle();

        expect(find.text('Dispatches'), findsOneWidget);
        expect(
          find.text('Track destination deliveries and shortage reviews.'),
          findsOneWidget,
        );
        expect(
          find.text('No destination deliveries recorded yet'),
          findsOneWidget,
        );
        expect(find.text('Record Weighment Slip'), findsNothing);
        expect(find.byKey(const ValueKey('dispatch_segment_0')), findsNothing);
        expect(find.byKey(const ValueKey('dispatch_segment_1')), findsNothing);
      },
    );

    testWidgets(
      'Delivered Coal and Transit Shortage equal delivery-only totals even when weighbridge slips exist',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final deliveries = [
          _makeDelivery(
            id: '1',
            dealNumber: 'D-01-0001',
            deliveredKg: 25000, // 25.000 MT
            shortageKg: 500, // 0.500 MT
            slipNumber: 'DEL-101',
            location: 'Karachi Yard',
          ),
          _makeDelivery(
            id: '2',
            dealNumber: 'D-01-0002',
            deliveredKg: 30000, // 30.000 MT
            shortageKg: 0,
            slipNumber: 'DEL-102',
            location: 'Lahore Depot',
          ),
        ];

        // Weighbridge slips exist for the same deals with different weights.
        final weighments = [
          _makeWeighment(
            id: '1',
            dealNumber: 'D-01-0001',
            netKg: 99000,
            shortageKg: 4000,
          ),
        ];

        await tester.pumpWidget(
          buildTestApp(deliveries: deliveries, weighments: weighments),
        );
        await tester.pumpAndSettle();

        expect(find.text('Weighbridge Slips'), findsNothing);
        expect(find.text('Destination Deliveries'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('Delivered Coal'), findsOneWidget);
        expect(find.text(WeightMt.fromKg(55000).format()), findsOneWidget);
        expect(find.text('Transit Shortage'), findsOneWidget);
        expect(find.text(WeightMt.fromKg(500).format()), findsOneWidget);
        expect(find.text('DEAL REF'), findsOneWidget);
        expect(find.text('DELIVERY DATE'), findsOneWidget);
        expect(find.text('GRN SLIP #'), findsOneWidget);
        expect(find.text('DESTINATION & RECEIVER'), findsOneWidget);
        expect(find.text('DELIVERED WEIGHT'), findsOneWidget);
        expect(find.text('STATUS / SHORTAGE'), findsOneWidget);
        expect(find.text('ACTIONS'), findsOneWidget);
      },
    );

    testWidgets('filters deliveries by search query', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final deliveries = [
        _makeDelivery(
          id: '1',
          dealNumber: 'D-01-0001',
          deliveredKg: 20000,
          shortageKg: 0,
          location: 'Karachi Yard',
        ),
        _makeDelivery(
          id: '2',
          dealNumber: 'D-01-0002',
          deliveredKg: 22000,
          shortageKg: 0,
          location: 'Quetta Mine',
        ),
      ];

      await tester.pumpWidget(buildTestApp(deliveries: deliveries));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Quetta');
      await tester.pumpAndSettle();

      expect(find.text('D-01-0002'), findsOneWidget);
      expect(find.text('D-01-0001'), findsNothing);
    });

    testWidgets(
      'renders without RenderFlex overflow at 390, 800, 1024, and 1440 widths',
      (tester) async {
        final deliveries = [
          _makeDelivery(
            id: '1',
            dealNumber: 'D-01-0001',
            deliveredKg: 25000,
            shortageKg: 500,
            slipNumber: 'DEL-101',
            location: 'Karachi Yard',
            receiverName: 'Ali Khan',
          ),
        ];

        for (final width in [390.0, 800.0, 1024.0, 1440.0]) {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(buildTestApp(deliveries: deliveries));
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or error at width $width',
          );
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );
  });
}
