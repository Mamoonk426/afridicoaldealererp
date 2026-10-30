import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deliveries/models/delivery_status.dart';
import 'package:afridicoaldealererp/features/reports/providers/dispatch_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/dispatch_report_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';

class FakeDispatchReportService extends Fake implements DispatchReportService {
  @override
  String generateCsvReport({
    required List<DispatchWeighmentReportItem> items,
    required DispatchWeighmentReportSummary summary,
  }) {
    return 'CSV_HEADER\nD-DSK-000001,40.000,39.500\nTOTALS';
  }

  @override
  Future<Uint8List> generatePdfReport({
    required List<DispatchWeighmentReportItem> items,
    required DispatchWeighmentReportSummary summary,
    required DealerProfile profile,
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) async {
    return Uint8List.fromList('%PDF-1.4 Fake PDF Content'.codeUnits);
  }
}

class FakeDealerProfileService extends Fake implements DealerProfileService {
  @override
  Future<DealerProfile> getProfile() async {
    return DealerProfile(
      id: 'profile-1',
      businessName: 'Afridi Coal Traders',
      contactPhone: '0300-1234567',
      address: 'Industrial Area, Ring Road, Peshawar',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testItem1 = DispatchWeighmentReportItem(
    dealId: DealId('11111111-1111-4111-8111-111111111111'),
    dealNumber: 'D-DSK-000001',
    dealStatus: 'completed',
    dispatchDate: const BusinessDate(2026, 10, 10),
    loadingWeight: WeightMt.fromMt(40.0),
    truckPlate: 'TL-9021',
    driverName: 'Rashid Khan',
    driverPhone: '0301-5551234',
    originLocation: 'Chakwal Mine Block 4',
    supplierName: 'Indus Coal Supplier',
    hasWeighment: true,
    weighmentDate: const BusinessDate(2026, 10, 12),
    scaleName: 'National Weighbridge Dina',
    slipNumber: 'SLIP-8841',
    netWeight: WeightMt.fromMt(39.8),
    weighmentShortage: WeightMt.fromMt(0.2),
    hasDelivery: true,
    deliveryDate: const BusinessDate(2026, 10, 15),
    destinationLocation: 'Pezu Cement Plant Yard 2',
    receiverName: 'Engr. Tariq',
    receivingSlipNumber: 'GRN-90214',
    deliveredWeight: WeightMt.fromMt(39.5),
    deliveryStatus: DeliveryStatus.deliveredWithShortage,
    transitShortage: WeightMt.fromMt(0.5),
    totalFreightPaid: PkrAmount.fromRupees(140000),
    freightVoucherCount: 1,
    biltyNumbers: const ['B-88102'],
  );

  final testItem2 = DispatchWeighmentReportItem(
    dealId: DealId('22222222-2222-4222-8222-222222222222'),
    dealNumber: 'D-DSK-000002',
    dealStatus: 'pending_sale',
    dispatchDate: const BusinessDate(2026, 10, 24),
    loadingWeight: WeightMt.fromMt(35.0),
    truckPlate: 'KHI-7722',
    driverName: 'Gulzar Ahmed',
    originLocation: 'Sor-Range Mine 7',
    supplierName: 'Balochistan Coal Mines',
    hasWeighment: true,
    weighmentDate: const BusinessDate(2026, 10, 25),
    scaleName: 'Quetta Highway Scale',
    slipNumber: 'QTA-5510',
    netWeight: WeightMt.fromMt(35.0),
    hasDelivery: false,
    totalFreightPaid: const PkrAmount.zero(),
  );

  Widget createSubject() {
    return ProviderScope(
      overrides: [
        dispatchReportServiceProvider.overrideWithValue(
          FakeDispatchReportService(),
        ),
        dealerProfileServiceProvider.overrideWithValue(
          FakeDealerProfileService(),
        ),
        dispatchReportStreamProvider.overrideWith((ref, filter) {
          var items = [testItem1, testItem2];

          if (filter.dealNumberQuery != null &&
              filter.dealNumberQuery!.isNotEmpty) {
            items = items
                .where((i) => i.dealNumber.contains(filter.dealNumberQuery!))
                .toList();
          }

          if (filter.shortageOnly) {
            items = items.where((i) => i.hasTransitShortage).toList();
          }

          return Stream.value((
            items: items,
            summary: DispatchWeighmentReportSummary.fromItems(items),
          ));
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: DispatchReportScreen()),
      ),
    );
  }

  testWidgets(
    'renders screen header, guidance banner, and KPI summary metrics',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      expect(
        find.text('Dispatch & Delivery Report (CT-066 / CT-075)'),
        findsOneWidget,
      );
      expect(
        find.textContaining('PRD-OPS-02 & CT-075 Invariant'),
        findsOneWidget,
      );

      // KPI Cards
      expect(find.text('TOTAL DISPATCHES'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('LOADING WEIGHT'), findsOneWidget);
      expect(find.text('75.000 MT'), findsOneWidget);
      expect(find.text('DELIVERED WEIGHT'), findsOneWidget);
      expect(find.text('39.500 MT'), findsOneWidget);
      expect(find.text('TRANSIT SHORTAGE'), findsOneWidget);
      expect(find.text('-0.500 MT'), findsOneWidget);

      // Items list
      expect(find.text('D-DSK-000001'), findsOneWidget);
      expect(find.text('D-DSK-000002'), findsOneWidget);
      expect(find.text('TL-9021'), findsOneWidget);
      expect(find.text('KHI-7722'), findsOneWidget);
      expect(find.textContaining('Rashid Khan'), findsOneWidget);
      expect(find.text('Pezu Cement Plant Yard 2'), findsOneWidget);
      expect(find.text('In Transit (Pending)'), findsOneWidget);
    },
  );

  testWidgets('filters dispatches by shortage only toggle', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createSubject());
    await tester.pumpAndSettle();

    expect(find.text('D-DSK-000001'), findsOneWidget);
    expect(find.text('D-DSK-000002'), findsOneWidget);

    // Tap Shortage Only filter chip
    await tester.tap(find.text('Shortage Only'));
    await tester.pumpAndSettle();

    // D-DSK-000002 has 0 shortage, so it should be filtered out
    expect(find.text('D-DSK-000001'), findsOneWidget);
    expect(find.text('D-DSK-000002'), findsNothing);
  });

  testWidgets('filters dispatches by search bar query', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createSubject());
    await tester.pumpAndSettle();

    // Type query in search field
    await tester.enterText(find.byType(TextField), '000002');
    await tester.pumpAndSettle();

    expect(find.text('D-DSK-000001'), findsNothing);
    expect(find.text('D-DSK-000002'), findsOneWidget);
  });

  testWidgets('export CSV button shows snackbar confirmation without errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createSubject());
    await tester.pumpAndSettle();

    final exportBtn = find.byTooltip('Export CSV (Pure Read)');
    expect(exportBtn, findsOneWidget);

    await tester.tap(exportBtn);
    await tester.pump();

    expect(
      find.textContaining('Exported 2 dispatch logistics records to CSV'),
      findsOneWidget,
    );
  });

  testWidgets(
    'print/export PDF button is present in AppBar actions (pure read)',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      final printBtn = find.byTooltip('Print / Export PDF (Pure Read)');
      expect(printBtn, findsOneWidget);
    },
  );
}
