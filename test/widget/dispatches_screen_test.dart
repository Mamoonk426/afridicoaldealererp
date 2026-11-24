import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/dispatches/ui/dispatches_screen.dart';
import 'package:afridicoaldealererp/features/reports/providers/dispatch_report_providers.dart';
import 'package:afridicoaldealererp/features/weighbridge/providers/weighbridge_providers.dart';
import 'package:afridicoaldealererp/features/weighbridge/ui/record_weighment_screen.dart';

void main() {
  group('DispatchesScreen Widget Tests (CT-060 / CT-061 / CT-062)', () {
    final dealId1 = DealId('11111111-1111-4111-8111-111111111111');
    final dealId2 = DealId('22222222-2222-4222-8222-222222222222');

    final testDeal1 = Deal(
      id: dealId1,
      dealerId: 'dealer-1',
      dealNumber: 'D-DSK-000001',
      devicePrefix: 'DSK',
      localSequence: 1,
      status: DealStatus.pendingSale,
      isReversed: false,
      createdAt: DateTime(2026, 10, 25),
      updatedAt: DateTime(2026, 10, 25),
    );

    final weighment1 = WeighmentRecord(
      id: WeighmentId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
      dealId: dealId1,
      dealNumber: 'D-DSK-000001',
      grossWeight: WeightMt.fromMt(42.500),
      tareWeight: WeightMt.fromMt(14.000),
      netWeight: WeightMt.fromMt(28.500),
      shortage: WeightMt.zero(),
      weighmentDate: const BusinessDate(2026, 10, 26),
      scaleName: 'Quetta Central Scale',
      slipNumber: 'WB-1001',
      createdAt: DateTime(2026, 10, 26, 10, 0),
    );

    final weighment2 = WeighmentRecord(
      id: WeighmentId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
      dealId: dealId2,
      dealNumber: 'D-DSK-000002',
      grossWeight: WeightMt.fromMt(43.000),
      tareWeight: WeightMt.fromMt(15.000),
      netWeight: WeightMt.fromMt(28.000),
      shortage: WeightMt.fromMt(0.500), // 500 kg shortage
      weighmentDate: const BusinessDate(2026, 10, 27),
      scaleName: 'Chamalang Station',
      slipNumber: 'WB-1002',
      createdAt: DateTime(2026, 10, 27, 14, 0),
    );

    final delivery1 = DeliveryRecord(
      id: DeliveryId('cccccccc-cccc-4ccc-8ccc-cccccccccccc'),
      dealId: dealId1,
      dealNumber: 'D-DSK-000001',
      deliveredWeight: WeightMt.fromMt(28.200),
      shortage: WeightMt.fromMt(0.300),
      deliveryDate: const BusinessDate(2026, 10, 28),
      status: DeliveryStatus.deliveredWithShortage,
      destinationLocation: 'Lucky Cement Plant No. 2, Pezu',
      receiverName: 'Tariq Mehmood',
      receivingSlipNumber: 'GRN-8844',
      confirmedAt: DateTime(2026, 10, 28, 16, 0),
      createdAt: DateTime(2026, 10, 28, 16, 0),
    );

    Widget createSubject({
      List<WeighmentRecord> weighments = const [],
      List<DeliveryRecord> deliveries = const [],
    }) {
      return ProviderScope(
        overrides: [
          allWeighmentsProvider.overrideWith((ref) => Stream.value(weighments)),
          allDeliveriesStreamProvider.overrideWith(
            (ref) => Stream.value(deliveries),
          ),
          dealsStreamProvider.overrideWith((ref) => Stream.value([testDeal1])),
          dispatchReportStreamProvider.overrideWith(
            (ref, filter) => const Stream.empty(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: DispatchesScreen()),
        ),
      );
    }

    testWidgets(
      'renders empty state illustration and CTA when zero weighments or deliveries exist',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 900));
        await tester.pumpWidget(createSubject(weighments: [], deliveries: []));
        await tester.pumpAndSettle();

        expect(find.text('Dispatches & Weighbridge Receipts'), findsOneWidget);
        expect(
          find.text('No weighbridge slips or deliveries recorded yet'),
          findsOneWidget,
        );
        expect(find.text('Record First Weighment Slip'), findsOneWidget);
      },
    );

    testWidgets(
      'renders list of weighbridge slips, KPI totals, and shortage badges',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 900));
        await tester.pumpWidget(
          createSubject(
            weighments: [weighment1, weighment2],
            deliveries: [delivery1],
          ),
        );
        await tester.pumpAndSettle();

        // Header and KPI summaries
        expect(find.text('Weighbridge Slips'), findsWidgets);
        expect(find.text('Destination Deliveries'), findsWidgets);
        expect(find.text('Total Coal'), findsOneWidget);
        expect(find.text('Transit Shortage'), findsOneWidget);

        // Weighment 1 details in Tab 0
        expect(find.text('D-DSK-000001'), findsWidgets);
        expect(find.text('Slip #WB-1001'), findsOneWidget);
        expect(find.text('Quetta Central Scale'), findsOneWidget);
        expect(find.text('Net: 28.500 MT (28500 kg)'), findsOneWidget);
        expect(find.text('No Transit Shortage'), findsOneWidget);

        // Weighment 2 details
        expect(find.text('D-DSK-000002'), findsOneWidget);
        expect(find.text('Slip #WB-1002'), findsOneWidget);
        expect(find.text('Chamalang Station'), findsOneWidget);
        expect(find.text('Net: 28.000 MT (28000 kg)'), findsOneWidget);
        expect(find.text('Shortage: -0.500 MT'), findsOneWidget);
      },
    );

    testWidgets(
      'switches to Destination Deliveries segment and shows delivery confirmations (CT-062)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 900));
        await tester.pumpWidget(
          createSubject(weighments: [weighment1], deliveries: [delivery1]),
        );
        await tester.pumpAndSettle();

        // Switch to Destination Deliveries
        await tester.tap(find.text('Destination Deliveries (1)'));
        await tester.pumpAndSettle();

        // Verify Destination Deliveries content
        expect(
          find.text('Destination Delivery Confirmations (1)'),
          findsOneWidget,
        );
        expect(find.text('GRN #GRN-8844'), findsOneWidget);
        expect(find.text('Lucky Cement Plant No. 2, Pezu'), findsOneWidget);
        expect(find.text('Receiver: Tariq Mehmood'), findsOneWidget);
        expect(find.text('Delivered: 28.200 MT (28200 kg)'), findsOneWidget);
        expect(find.text('Shortage: -0.300 MT'), findsOneWidget);
      },
    );

    testWidgets(
      'dispatch segmented control exposes both tabs and switches back',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 900));
        await tester.pumpWidget(
          createSubject(weighments: [weighment1], deliveries: [delivery1]),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('dispatch_segment_0')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('dispatch_segment_1')),
          findsOneWidget,
        );

        await tester.tap(find.text('Destination Deliveries (1)'));
        await tester.pumpAndSettle();
        expect(
          find.text('Destination Delivery Confirmations (1)'),
          findsOneWidget,
        );

        await tester.tap(find.text('Weighbridge Slips (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Recorded Weighbridge Slips (1)'), findsOneWidget);
      },
    );

    testWidgets('filters weighment records by search query', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      await tester.pumpWidget(
        createSubject(weighments: [weighment1, weighment2]),
      );
      await tester.pumpAndSettle();

      expect(find.text('D-DSK-000001'), findsOneWidget);
      expect(find.text('D-DSK-000002'), findsOneWidget);

      // Search for "Chamalang"
      await tester.enterText(find.byType(TextField), 'Chamalang');
      await tester.pumpAndSettle();

      expect(find.text('D-DSK-000001'), findsNothing);
      expect(find.text('D-DSK-000002'), findsOneWidget);
    });

    testWidgets('tapping Record Weighment Slip opens RecordWeighmentScreen', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      await tester.pumpWidget(createSubject(weighments: [], deliveries: []));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Record First Weighment Slip'));
      await tester.pumpAndSettle();

      expect(find.byType(RecordWeighmentScreen), findsOneWidget);
      expect(find.text('Save Weighbridge Slip'), findsOneWidget);
    });

    testWidgets(
      'renders expandable data cards on mobile for weighments and deliveries',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        await tester.pumpWidget(
          createSubject(
            weighments: [weighment1, weighment2],
            deliveries: [delivery1],
          ),
        );
        await tester.pumpAndSettle();

        // Check mobile weighment card exists
        final weighmentCardFinder = find.byKey(
          ValueKey('weighment_card_${weighment1.id.value}'),
        );
        expect(weighmentCardFinder, findsOneWidget);

        // Before expansion, secondary detail fields like Tare Weight are not visible
        expect(find.text('Tare Weight'), findsNothing);

        // Scroll to card and tap to expand weighment card
        await tester.ensureVisible(weighmentCardFinder);
        await tester.pumpAndSettle();
        await tester.tap(weighmentCardFinder);
        await tester.pumpAndSettle();

        // Now secondary details are visible
        expect(find.text('Tare Weight'), findsOneWidget);
        expect(find.text('14.000 MT'), findsOneWidget);
        expect(find.text('Quetta Central Scale'), findsWidgets);
        expect(
          find.byKey(ValueKey('view_deal_weighment_${weighment1.id.value}')),
          findsOneWidget,
        );

        // Switch to Destination Deliveries tab
        await tester.ensureVisible(find.text('Destination Deliveries (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Destination Deliveries (1)'));
        await tester.pumpAndSettle();

        // Check mobile delivery card exists
        final deliveryCardFinder = find.byKey(
          ValueKey('delivery_card_${delivery1.id.value}'),
        );
        expect(deliveryCardFinder, findsOneWidget);
        expect(find.text('Delivered: 28.200 MT'), findsOneWidget);

        // Before expansion, Receiver Name is not visible
        expect(find.text('Receiver Name'), findsNothing);

        // Scroll to card and tap to expand delivery card
        await tester.ensureVisible(deliveryCardFinder);
        await tester.pumpAndSettle();
        await tester.tap(deliveryCardFinder);
        await tester.pumpAndSettle();

        // Now receiver name, pay freight button, and details are visible
        expect(find.text('Receiver Name'), findsOneWidget);
        expect(find.text('Tariq Mehmood'), findsOneWidget);
        expect(
          find.byKey(ValueKey('pay_freight_delivery_${delivery1.id.value}')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders header buttons cleanly on mobile (390x844) without overflow',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          createSubject(weighments: [weighment1], deliveries: [delivery1]),
        );
        await tester.pumpAndSettle();

        final slipBtn = find.byKey(const ValueKey('btn_record_weighment_slip'));
        final reportBtn = find.byKey(const ValueKey('btn_logistics_report'));

        expect(slipBtn, findsOneWidget);
        expect(reportBtn, findsOneWidget);

        // Verify buttons are stacked vertically on phone width (<480)
        final slipTop = tester.getTopLeft(slipBtn).dy;
        final reportTop = tester.getTopLeft(reportBtn).dy;
        expect(reportTop, greaterThan(slipTop));

        // Verify both buttons have comfortable minimum height (>=44)
        final slipSize = tester.getSize(slipBtn);
        final reportSize = tester.getSize(reportBtn);
        expect(slipSize.height, greaterThanOrEqualTo(44.0));
        expect(reportSize.height, greaterThanOrEqualTo(44.0));
      },
    );
  });
}
