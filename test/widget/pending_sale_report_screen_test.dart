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
import 'package:afridicoaldealererp/features/reports/providers/pending_sale_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/pending_sale_report_screen.dart';
import 'package:afridicoaldealererp/features/sales/ui/finalize_sale_screen.dart';

class FakePendingSaleReportService extends Fake
    implements PendingSaleReportService {
  @override
  String generateCsvReport({
    required List<PendingSaleReportItem> items,
    required PendingSaleReportSummary summary,
  }) {
    return 'CSV_HEADER\nD-DSK-000001,40.000,1000000\nTOTALS';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testItem1 = PendingSaleReportItem(
    dealId: DealId('11111111-1111-4111-8111-111111111111'),
    dealNumber: 'D-DSK-000001',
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
    currentDate: DateTime(2026, 10, 20),
  );

  final testItem2 = PendingSaleReportItem(
    dealId: DealId('22222222-2222-4222-8222-222222222222'),
    dealNumber: 'D-DSK-000002',
    purchaseDate: const BusinessDate(2026, 10, 15),
    supplierPartyId: PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
    supplierName: 'Khyber Coal Corporation',
    truckPlate: 'KHI-9922',
    driverName: 'Gulzar Ahmed',
    mineName: 'Sor-Range Mine 9',
    loadingWeight: WeightMt.fromMt(30.0),
    purchaseRate: RatePerMt.fromRupees(26000),
    purchaseCost: PkrAmount.fromRupees(780000),
    directExpenses: PkrAmount.fromRupees(120000), // Landed freight
    supplierPaidAmount: PkrAmount.fromRupees(400000),
    supplierPaymentStatus: DealPaymentStatus.partial,
    currentDate: DateTime(2026, 10, 20),
  );

  final testItem3 = PendingSaleReportItem(
    dealId: DealId('33333333-3333-4333-8333-333333333333'),
    dealNumber: 'D-DSK-000003',
    purchaseDate: const BusinessDate(2026, 10, 18),
    supplierPartyId: PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
    supplierName: 'Balochistan Mines Supplier',
    loadingWeight: WeightMt.fromMt(20.0),
    purchaseRate: RatePerMt.fromRupees(24000),
    purchaseCost: PkrAmount.fromRupees(480000),
    directExpenses: const PkrAmount.zero(),
    supplierPaidAmount: const PkrAmount.zero(),
    supplierPaymentStatus: DealPaymentStatus.unpaid,
    currentDate: DateTime(2026, 10, 20),
  );

  Widget createSubject() {
    return ProviderScope(
      overrides: [
        pendingSaleReportServiceProvider.overrideWithValue(
          FakePendingSaleReportService(),
        ),
        pendingSaleReportStreamProvider.overrideWith((ref, filter) {
          var items = [testItem1, testItem2, testItem3];

          if (filter.supplierPaymentStatus != null) {
            items = items
                .where(
                  (i) =>
                      i.supplierPaymentStatus == filter.supplierPaymentStatus,
                )
                .toList();
          }

          if (filter.searchQuery != null && filter.searchQuery!.isNotEmpty) {
            items = items
                .where(
                  (i) =>
                      i.dealNumber.contains(filter.searchQuery!) ||
                      i.supplierName.toLowerCase().contains(
                        filter.searchQuery!.toLowerCase(),
                      ),
                )
                .toList();
          }

          return Stream.value((
            items: items,
            summary: PendingSaleReportSummary.fromItems(items),
          ));
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: PendingSalesReportScreen()),
      ),
    );
  }

  testWidgets(
    'renders screen header, guidance banner, and KPI summary metrics (CT-070)',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      expect(find.text('Coal Pending-Sale Report'), findsOneWidget);
      expect(
        find.textContaining('Pending purchases are filtered by purchase date'),
        findsOneWidget,
      );

      // KPI Cards
      expect(find.text('UNSOLD LOADS'), findsOneWidget);
      expect(find.text('3 Loads'), findsOneWidget);
      expect(find.text('UNSOLD COAL WEIGHT'), findsOneWidget);
      expect(find.text('90.00 MT'), findsOneWidget);
      expect(find.text('TOTAL INVENTORY BASIS'), findsOneWidget);
      expect(find.text('SUPPLIER PAYABLES'), findsOneWidget);

      // Items list
      expect(find.text('D-DSK-000001'), findsOneWidget);
      expect(find.text('D-DSK-000002'), findsOneWidget);
      expect(find.text('D-DSK-000003'), findsOneWidget);
      expect(
        find.text('Supplier: Balochistan Mines Supplier'),
        findsNWidgets(2),
      );
      expect(find.text('Supplier: Khyber Coal Corporation'), findsOneWidget);
      expect(find.text('Supplier Paid'), findsOneWidget);
      expect(find.text('Supplier Partial'), findsOneWidget);
      expect(find.text('Supplier Unpaid'), findsOneWidget);
      expect(find.text('Complete Sale'), findsNWidgets(3));
    },
  );

  testWidgets(
    'tapping Complete Sale CTA routes to FinalizeSaleScreen (CT-070 Acceptance)',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      // Tap first Complete Sale button
      await tester.ensureVisible(find.text('Complete Sale').first);
      await tester.tap(find.text('Complete Sale').first);
      await tester.pumpAndSettle();

      // Verify FinalizeSaleScreen is pushed to navigation
      expect(find.byType(FinalizeSaleScreen), findsOneWidget);
    },
  );

  testWidgets('filters pending sales by settlement status dropdown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createSubject());
    await tester.pumpAndSettle();

    expect(find.text('D-DSK-000001'), findsOneWidget);
    expect(find.text('D-DSK-000002'), findsOneWidget);
    expect(find.text('D-DSK-000003'), findsOneWidget);

    // Open Settlement Status dropdown and select Supplier Partial
    await tester.tap(find.text('All Settlements'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Supplier Partial').last);
    await tester.pumpAndSettle();

    // Only D-DSK-000002 is partial
    expect(find.text('D-DSK-000001'), findsNothing);
    expect(find.text('D-DSK-000002'), findsOneWidget);
    expect(find.text('D-DSK-000003'), findsNothing);
  });

  testWidgets('filters pending sales by search bar query', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(createSubject());
    await tester.pumpAndSettle();

    // Type query in search field
    await tester.enterText(find.byType(TextField), 'Khyber');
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
        find.textContaining('Exported 3 pending sale records to CSV'),
        findsOneWidget,
      );
    },
  );
}
