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
import 'package:afridicoaldealererp/features/reports/providers/purchase_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/purchase_report_screen.dart';

class FakePurchaseReportService extends Fake implements PurchaseReportService {
  @override
  String generateCsvReport({
    required List<PurchaseReportItem> items,
    required PurchaseReportSummary summary,
  }) {
    return 'CSV_HEADER\nD-DSK-000001,40.000,1000000\nTOTALS';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testItem1 = PurchaseReportItem(
    dealId: DealId('11111111-1111-4111-8111-111111111111'),
    dealNumber: 'D-DSK-000001',
    dealStatus: 'completed',
    purchaseDate: const BusinessDate(2026, 10, 5),
    supplierPartyId: PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
    supplierName: 'Balochistan Mines Supplier',
    truckPlate: 'TK-1188',
    driverName: 'Naseeb Ullah',
    driverPhone: '0302-9988776',
    mineName: 'Degari Mine Block 2',
    loadingWeight: WeightMt.fromMt(40.0),
    purchaseRate: RatePerMt.fromRupees(25000),
    purchaseCost: PkrAmount.fromRupees(1000000),
    directExpenses: const PkrAmount.zero(),
    supplierPaidAmount: PkrAmount.fromRupees(1000000),
    supplierPaymentStatus: DealPaymentStatus.paid,
    customerName: 'Fauji Cement Plant',
    saleDate: const BusinessDate(2026, 10, 12),
  );

  final testItem2 = PurchaseReportItem(
    dealId: DealId('22222222-2222-4222-8222-222222222222'),
    dealNumber: 'D-DSK-000002',
    dealStatus: 'pending_sale',
    purchaseDate: const BusinessDate(2026, 10, 15),
    supplierPartyId: PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
    supplierName: 'Balochistan Mines Supplier',
    truckPlate: 'KHI-9922',
    driverName: 'Gulzar Ahmed',
    mineName: 'Sor-Range Mine 9',
    loadingWeight: WeightMt.fromMt(30.0),
    purchaseRate: RatePerMt.fromRupees(26000),
    purchaseCost: PkrAmount.fromRupees(780000),
    directExpenses: PkrAmount.fromRupees(120000), // Landed freight
    supplierPaidAmount: PkrAmount.fromRupees(400000),
    supplierPaymentStatus: DealPaymentStatus.partial,
  );

  Widget createSubject() {
    return ProviderScope(
      overrides: [
        purchaseReportServiceProvider.overrideWithValue(
          FakePurchaseReportService(),
        ),
        purchaseReportStreamProvider.overrideWith((ref, filter) {
          var items = [testItem1, testItem2];

          if (filter.dealStatus != null && filter.dealStatus != 'all') {
            if (filter.dealStatus == 'pending_sale') {
              items = items.where((i) => i.isPendingSale).toList();
            } else if (filter.dealStatus == 'completed') {
              items = items.where((i) => i.dealStatus == 'completed').toList();
            }
          }

          if (filter.searchQuery != null && filter.searchQuery!.isNotEmpty) {
            items = items
                .where((i) => i.dealNumber.contains(filter.searchQuery!))
                .toList();
          }

          return Stream.value((
            items: items,
            summary: PurchaseReportSummary.fromItems(items),
          ));
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: PurchaseReportScreen()),
      ),
    );
  }

  testWidgets(
    'renders screen header, guidance banner, and KPI summary metrics (CT-068)',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      expect(find.text('Coal Purchase Report'), findsOneWidget);
      expect(
        find.textContaining('Purchase totals use the recorded purchase date'),
        findsOneWidget,
      );

      // KPI Cards
      expect(find.text('TOTAL PURCHASES'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('PURCHASED WEIGHT'), findsOneWidget);
      expect(find.text('70.000 MT'), findsOneWidget);
      expect(find.text('PURCHASE COST'), findsOneWidget);
      expect(find.text('TOTAL LANDED COST'), findsOneWidget);

      // Items list
      expect(find.text('D-DSK-000001'), findsOneWidget);
      expect(find.text('D-DSK-000002'), findsOneWidget);
      expect(find.text('COMPLETED DEAL'), findsOneWidget);
      expect(find.text('PENDING SALE (VIRTUAL INVENTORY)'), findsOneWidget);
      expect(find.textContaining('Degari Mine Block 2'), findsOneWidget);
      expect(find.textContaining('Sor-Range Mine 9'), findsOneWidget);
      expect(find.textContaining('TK-1188'), findsOneWidget);
      expect(find.text('PAID'), findsOneWidget);
      expect(find.text('PARTIAL'), findsOneWidget);
    },
  );

  testWidgets(
    'filters purchases by dealStatus dropdown (pending_sale vs completed)',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      expect(find.text('D-DSK-000001'), findsOneWidget);
      expect(find.text('D-DSK-000002'), findsOneWidget);

      // Open Deal Status dropdown and select Pending Sale
      await tester.tap(find.text('All Deals (Pending & Completed)'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pending Sale (Unsold Inventory)').last);
      await tester.pumpAndSettle();

      // D-DSK-000001 is completed, so only D-DSK-000002 remains
      expect(find.text('D-DSK-000001'), findsNothing);
      expect(find.text('D-DSK-000002'), findsOneWidget);
    },
  );

  testWidgets('filters purchases by search bar query', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createSubject());
    await tester.pumpAndSettle();

    // Type query in search field
    await tester.enterText(find.byType(TextField), '000001');
    await tester.pumpAndSettle();

    expect(find.text('D-DSK-000001'), findsOneWidget);
    expect(find.text('D-DSK-000002'), findsNothing);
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
        find.textContaining('Exported 2 purchase records to CSV'),
        findsOneWidget,
      );
    },
  );
}
