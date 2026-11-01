import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/rate_per_mt.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/reports/providers/sales_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/sales_report_screen.dart';

class FakeSalesReportService extends Fake implements SalesReportService {
  @override
  String generateCsvReport({
    required List<SalesReportItem> items,
    required SalesReportSummary summary,
  }) {
    return 'CSV_HEADER\nD-DSK-000001,40.000,1000000\nTOTALS';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testItem1 = SalesReportItem(
    dealId: DealId('11111111-1111-4111-8111-111111111111'),
    dealNumber: 'D-DSK-000001',
    saleDate: const BusinessDate(2026, 10, 12),
    purchaseDate: const BusinessDate(2026, 10, 5),
    customerPartyId: PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
    customerName: 'Fauji Cement Plant',
    supplierName: 'Balochistan Mines Supplier',
    truckPlate: 'TK-1188',
    driverName: 'Naseeb Ullah',
    driverPhone: '0302-9988776',
    mineNo: 'Degari Mine Block 2',
    soldWeight: WeightMt.fromMt(40.0),
    purchasedWeight: WeightMt.fromMt(40.5),
    saleRate: RatePerMt.fromRupees(32000),
    revenue: PkrAmount.fromRupees(1280000),
    purchaseCost: PkrAmount.fromRupees(1000000),
    directExpenses: PkrAmount.fromRupees(50000),
    customerCollectedAmount: PkrAmount.fromRupees(1280000),
    customerCollectionStatus: DealPaymentStatus.paid,
  );

  final testItem2 = SalesReportItem(
    dealId: DealId('22222222-2222-4222-8222-222222222222'),
    dealNumber: 'D-DSK-000002',
    saleDate: const BusinessDate(2026, 10, 18),
    purchaseDate: const BusinessDate(2026, 10, 10),
    customerPartyId: PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
    customerName: 'Lucky Cement Hub',
    supplierName: 'Khyber Coal Co',
    truckPlate: 'KHI-9922',
    driverName: 'Gulzar Ahmed',
    soldWeight: WeightMt.fromMt(30.0),
    purchasedWeight: WeightMt.fromMt(30.0),
    saleRate: RatePerMt.fromRupees(30000),
    revenue: PkrAmount.fromRupees(900000),
    purchaseCost: PkrAmount.fromRupees(750000),
    directExpenses: const PkrAmount.zero(),
    customerCollectedAmount: PkrAmount.fromRupees(500000),
    customerCollectionStatus: DealPaymentStatus.partial,
  );

  final testItem3 = SalesReportItem(
    dealId: DealId('33333333-3333-4333-8333-333333333333'),
    dealNumber: 'D-DSK-000003',
    saleDate: const BusinessDate(2026, 10, 20),
    purchaseDate: const BusinessDate(2026, 10, 15),
    customerPartyId: PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
    customerName: 'Fauji Cement Plant',
    supplierName: 'Balochistan Mines Supplier',
    soldWeight: WeightMt.fromMt(20.0),
    purchasedWeight: WeightMt.fromMt(20.0),
    saleRate: RatePerMt.fromRupees(22000),
    revenue: PkrAmount.fromRupees(440000),
    purchaseCost: PkrAmount.fromRupees(460000),
    directExpenses: PkrAmount.fromRupees(20000),
    customerCollectedAmount: const PkrAmount.zero(),
    customerCollectionStatus: DealPaymentStatus
        .unpaid, // Loss deal: 440,000 rev - 480,000 cogs = -40,000
  );

  Widget createSubject() {
    return ProviderScope(
      overrides: [
        salesReportServiceProvider.overrideWithValue(FakeSalesReportService()),
        salesReportStreamProvider.overrideWith((ref, filter) {
          var items = [testItem1, testItem2, testItem3];

          if (filter.collectionStatus != null) {
            items = items
                .where(
                  (i) => i.customerCollectionStatus == filter.collectionStatus,
                )
                .toList();
          }

          if (filter.profitableOnly) {
            items = items.where((i) => i.isProfitable).toList();
          }

          if (filter.searchQuery != null && filter.searchQuery!.isNotEmpty) {
            items = items
                .where(
                  (i) =>
                      i.dealNumber.contains(filter.searchQuery!) ||
                      i.customerName.toLowerCase().contains(
                        filter.searchQuery!.toLowerCase(),
                      ),
                )
                .toList();
          }

          return Stream.value((
            items: items,
            summary: SalesReportSummary.fromItems(items),
          ));
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: SalesReportScreen()),
      ),
    );
  }

  testWidgets(
    'renders screen header, guidance banner, and KPI summary metrics (CT-069)',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      expect(find.text('Coal Sales Report'), findsOneWidget);
      expect(
        find.textContaining('Sales totals use the finalized sale date'),
        findsOneWidget,
      );

      // KPI Cards
      expect(find.text('TOTAL FINALIZED SALES'), findsOneWidget);
      expect(find.text('3 Deals'), findsOneWidget);
      expect(find.text('TOTAL SOLD WEIGHT'), findsOneWidget);
      expect(find.text('90.00 MT'), findsOneWidget);
      expect(find.text('TOTAL REVENUE & COGS'), findsOneWidget);
      expect(find.text('GROSS PROFIT & MARGIN'), findsOneWidget);

      // Items list
      expect(find.text('D-DSK-000001'), findsOneWidget);
      expect(find.text('D-DSK-000002'), findsOneWidget);
      expect(find.text('D-DSK-000003'), findsOneWidget);
      expect(find.text('Customer: Fauji Cement Plant'), findsNWidgets(2));
      expect(find.text('Customer: Lucky Cement Hub'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Partial'), findsOneWidget);
      expect(find.text('Unpaid'), findsOneWidget);
    },
  );

  testWidgets(
    'filters sales by collection status dropdown (Paid, Partial, Unpaid)',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      expect(find.text('D-DSK-000001'), findsOneWidget);
      expect(find.text('D-DSK-000002'), findsOneWidget);
      expect(find.text('D-DSK-000003'), findsOneWidget);

      // Open Collection Status dropdown and select Paid Deals
      await tester.tap(find.text('All Collections'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Paid Deals').last);
      await tester.pumpAndSettle();

      // Only D-DSK-000001 is Paid
      expect(find.text('D-DSK-000001'), findsOneWidget);
      expect(find.text('D-DSK-000002'), findsNothing);
      expect(find.text('D-DSK-000003'), findsNothing);
    },
  );

  testWidgets('filters sales by Profitable Only filter chip', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createSubject());
    await tester.pumpAndSettle();

    expect(find.text('D-DSK-000001'), findsOneWidget);
    expect(find.text('D-DSK-000002'), findsOneWidget);
    expect(find.text('D-DSK-000003'), findsOneWidget);

    // Tap 'Profitable Only' chip
    await tester.tap(find.text('Profitable Only'));
    await tester.pumpAndSettle();

    // D-DSK-000003 is a loss-making deal, so it should be excluded
    expect(find.text('D-DSK-000001'), findsOneWidget);
    expect(find.text('D-DSK-000002'), findsOneWidget);
    expect(find.text('D-DSK-000003'), findsNothing);
  });

  testWidgets('filters sales by search bar query', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createSubject());
    await tester.pumpAndSettle();

    // Type query in search field
    await tester.enterText(find.byType(TextField), 'Lucky');
    await tester.pumpAndSettle();

    expect(find.text('D-DSK-000001'), findsNothing);
    expect(find.text('D-DSK-000002'), findsOneWidget);
    expect(find.text('D-DSK-000003'), findsNothing);
  });

  testWidgets(
    'export CSV button shows snackbar confirmation without mutations',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      final exportBtn = find.byTooltip('Export CSV (Pure Read)');
      expect(exportBtn, findsOneWidget);

      await tester.tap(exportBtn);
      await tester.pump();

      expect(
        find.textContaining('Exported 3 sales records to CSV'),
        findsOneWidget,
      );
    },
  );
}
