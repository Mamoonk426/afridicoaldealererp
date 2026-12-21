import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/accounting/financial_reversal_providers.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deals/ui/deal_detail_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/expenses/providers/expense_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';
import 'package:afridicoaldealererp/features/weighbridge/providers/weighbridge_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final supplierParty = Party(
    id: PartyId('11111111-1111-4111-8111-111111111111'),
    dealerId: 'dealer-1',
    name: 'Balochistan Mines Corp',
    normalizedName: 'balochistan mines corp',
    isSupplier: true,
    isCustomer: false,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final customerParty = Party(
    id: PartyId('22222222-2222-4222-8222-222222222222'),
    dealerId: 'dealer-1',
    name: 'Lucky Cement Industries',
    normalizedName: 'lucky cement industries',
    isSupplier: false,
    isCustomer: true,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final truck = Truck(
    id: TruckId('33333333-3333-4333-8333-333333333333'),
    plateNumber: 'TK-7744',
    createdAt: DateTime.now(),
  );

  final driver = Driver(
    id: DriverId('44444444-4444-4444-8444-444444444444'),
    name: 'Gul Muhammad',
    phone: '03001234567',
    createdAt: DateTime.now(),
  );

  Widget createWidget({
    required DealId dealId,
    required DealAggregate aggregate,
    DealSettlementProjection? settlement,
    DeliveryRecord? delivery,
  }) {
    return ProviderScope(
      overrides: [
        reversibleJournalEntriesStreamProvider.overrideWith(
          (ref) => Stream.value([]),
        ),
        dealAggregateStreamProvider(dealId)
            .overrideWith((ref) => Stream.value(aggregate)),
        allPartiesStreamProvider.overrideWith(
          (ref) => Stream.value([supplierParty, customerParty]),
        ),
        allTrucksStreamProvider.overrideWith((ref) => Stream.value([truck])),
        allDriversStreamProvider.overrideWith((ref) => Stream.value([driver])),
        weighmentsForDealProvider(dealId)
            .overrideWith((ref) => Stream.value([])),
        deliveryForDealStreamProvider(dealId)
            .overrideWith((ref) => Stream.value(delivery)),
        dealDirectExpensesStreamProvider(dealId)
            .overrideWith((ref) => Stream.value([])),
        dealFreightExpensesStreamProvider(dealId)
            .overrideWith((ref) => Stream.value([])),
        if (settlement != null)
          dealSettlementStreamProvider(dealId)
              .overrideWith((ref) => Stream.value(settlement)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: DealDetailScreen(dealId: dealId),
      ),
    );
  }

  group('DealDetailScreen Widget Tests (CT-039)', () {
    testWidgets(
      'renders pending_sale deal with financial breakdown, purchase details, and no fabricated profit',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final dealId = DealId('11111111-1111-4111-8111-111111111111');
        final deal = Deal(
          id: dealId,
          dealerId: 'dealer-1',
          dealNumber: 'D-DSK-000001',
          devicePrefix: 'DSK',
          localSequence: 1,
          status: DealStatus.pendingSale,
          isReversed: false,
          createdAt: DateTime(2026, 10, 25, 10, 0),
          updatedAt: DateTime(2026, 10, 25, 10, 30),
        );

        final purchase = DealPurchase(
          id: PurchaseId('55555555-5555-4555-8555-555555555551'),
          dealId: dealId,
          supplierPartyId: supplierParty.id,
          truckId: truck.id,
          driverId: driver.id,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(40.5),
          ratePaisaPerMt: 3500000,
          totalAmount: PkrAmount.fromRupees(1417500),
          mineName: 'Pit 7 Chamalang',
          status: 'posted',
          createdAt: DateTime(2026, 10, 25, 10, 0),
        );

        final aggregate = DealAggregate(
          deal: deal,
          purchase: purchase,
          sale: null,
        );

        await tester.pumpWidget(
          createWidget(dealId: dealId, aggregate: aggregate),
        );
        await tester.pumpAndSettle();

        // Verify Header & Context Banner
        expect(find.text('Deal: D-DSK-000001'), findsOneWidget);
        expect(
          find.textContaining('Purchase recorded. Sale pending.'),
          findsOneWidget,
        );
        expect(find.text('Record Sale'), findsOneWidget);

        // Verify Tab 1: Financial Breakdown
        expect(find.text('Total Cost'), findsWidgets);
        expect(find.text('Rs 1,417,500.00'), findsWidgets);
        // Hard Invariant: strictly NO fabricated sale revenue or profit
        expect(find.text('Not sold yet'), findsWidgets);
        expect(find.text('Pending Sale'), findsOneWidget);

        // Switch to Tab 2: Purchase & Sale
        await tester.tap(find.widgetWithText(Tab, 'Buy & Sell'));
        await tester.pumpAndSettle();

        expect(find.text('Purchase Details'), findsOneWidget);
        expect(find.text('Balochistan Mines Corp'), findsOneWidget);
        expect(find.text('40.500 MT (40500 kg)'), findsOneWidget);
        expect(find.text('Not sold yet'), findsOneWidget);

        // Switch to Tab 3: Payments & Collections
        await tester.tap(find.widgetWithText(Tab, 'Payments'));
        await tester.pumpAndSettle();

        // Payment amounts remain separate for the supplier and customer.
        expect(find.text('Remaining to Pay'), findsOneWidget);
        expect(find.text('Remaining to Receive'), findsOneWidget);
        expect(find.text('Money to Pay'), findsOneWidget);
        expect(find.text('Money to Receive'), findsOneWidget);

        // Switch to Tab 4: Operations & Logistics
        await tester.tap(find.widgetWithText(Tab, 'Transport'));
        await tester.pumpAndSettle();

        expect(find.text('TK-7744'), findsOneWidget);
        expect(find.text('Gul Muhammad'), findsOneWidget);
        expect(find.text('Pit 7 Chamalang'), findsOneWidget);

        // Switch to Tab 5: Deal History
        await tester.tap(find.byTooltip('More options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Deal History'));
        await tester.pumpAndSettle();

        expect(find.text('Deal Number'), findsOneWidget);
        expect(find.text('D-DSK-000001'), findsWidgets);
        expect(find.text('Not reversed'), findsOneWidget);
        expect(find.text('Internal deal reference'), findsNothing);
        expect(find.text('Monotonic Sequence Number'), findsNothing);
      },
    );

    testWidgets(
      'renders completed deal with finalized sale, revenue, COGS, gross margin, and delivery shortage',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final dealId = DealId('22222222-2222-4222-8222-222222222222');
        final deal = Deal(
          id: dealId,
          dealerId: 'dealer-1',
          dealNumber: 'D-DSK-000002',
          devicePrefix: 'DSK',
          localSequence: 2,
          status: DealStatus.completed,
          isReversed: false,
          createdAt: DateTime(2026, 10, 25, 10, 0),
          updatedAt: DateTime(2026, 10, 27, 14, 0),
          closedAt: DateTime(2026, 10, 27, 14, 0),
        );

        final purchase = DealPurchase(
          id: PurchaseId('55555555-5555-4555-8555-555555555552'),
          dealId: dealId,
          supplierPartyId: supplierParty.id,
          truckId: truck.id,
          driverId: driver.id,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(40.5),
          ratePaisaPerMt: 3500000,
          totalAmount: PkrAmount.fromRupees(1417500),
          mineName: 'Pit 7 Chamalang',
          status: 'posted',
          createdAt: DateTime(2026, 10, 25, 10, 0),
        );

        final sale = DealSale(
          id: SaleId('66666666-6666-4666-8666-666666666662'),
          dealId: dealId,
          customerPartyId: customerParty.id,
          saleDate: BusinessDate(2026, 10, 27),
          soldWeight: WeightMt.fromMt(40.2), // 300 kg shortage
          ratePaisaPerMt: 4200000,
          totalAmount: PkrAmount.fromRupees(1688400),
          mineNo: 'Pit 4 Chamalang',
          status: 'finalized',
          paymentStatus: 'unpaid',
          createdAt: DateTime(2026, 10, 27, 14, 0),
        );

        final aggregate = DealAggregate(
          deal: deal,
          purchase: purchase,
          sale: sale,
        );

        await tester.pumpWidget(
          createWidget(dealId: dealId, aggregate: aggregate),
        );
        await tester.pumpAndSettle();

        // Verify Completed state context
        expect(find.textContaining('Deal Completed'), findsOneWidget);
        // Finalize Sale button should not be present since already finalized
        expect(find.text('Record Sale'), findsNothing);

        // Verify Financial Breakdown Tab
        expect(find.text('Rs 1,417,500.00'), findsWidgets); // Purchase Cost
        expect(find.text('Rs 1,688,400.00'), findsWidgets); // Sales Revenue
        expect(
          find.text('Rs 270,900.00'),
          findsOneWidget,
        ); // Gross Profit (1,688,400 - 1,417,500)
        expect(find.text('Margin: 16.0%'), findsOneWidget);

        // Switch to Operations Tab to check Shortage
        await tester.tap(find.widgetWithText(Tab, 'Transport'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Coal Shortage: -0.300 MT (-300 kg)'),
          findsOneWidget,
        );
      },
    );

    for (final size in [const Size(1440, 900), const Size(360, 800)]) {
      testWidgets(
        'renders reversed deal as read-only at ${size.width.toInt()}px',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final dealId = DealId('77777777-7777-4777-8777-777777777777');
          final deal = Deal(
            id: dealId,
            dealerId: 'dealer-1',
            dealNumber: 'D-MOB-000007',
            devicePrefix: 'MOB',
            localSequence: 7,
            status: DealStatus.reversed,
            isReversed: true,
            reversalReason: 'Customer sale cancelled by agreement',
            createdAt: DateTime(2026, 11, 9),
            updatedAt: DateTime(2026, 11, 10),
            closedAt: DateTime(2026, 11, 10),
          );
          final purchase = DealPurchase(
            id: PurchaseId('88888888-8888-4888-8888-888888888888'),
            dealId: dealId,
            supplierPartyId: supplierParty.id,
            purchaseDate: BusinessDate(2026, 11, 9),
            purchasedWeight: WeightMt.fromMt(20),
            ratePaisaPerMt: 3000000,
            totalAmount: PkrAmount.fromRupees(600000),
            status: 'posted',
            createdAt: DateTime(2026, 11, 9),
          );
          final sale = DealSale(
            id: SaleId('99999999-9999-4999-8999-999999999999'),
            dealId: dealId,
            customerPartyId: customerParty.id,
            saleDate: BusinessDate(2026, 11, 10),
            soldWeight: WeightMt.fromMt(20),
            ratePaisaPerMt: 4000000,
            totalAmount: PkrAmount.fromRupees(800000),
            status: 'reversed',
            paymentStatus: 'unpaid',
            createdAt: DateTime(2026, 11, 10),
          );

          await tester.pumpWidget(
            createWidget(
              dealId: dealId,
              aggregate: DealAggregate(
                deal: deal,
                purchase: purchase,
                sale: sale,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.textContaining('Reversed deal:'), findsOneWidget);
          expect(
            find.textContaining('Customer sale cancelled by agreement'),
            findsOneWidget,
          );
          expect(find.text('Record Sale'), findsNothing);
          expect(find.byTooltip('Record Sale'), findsNothing);
          expect(find.text('Edit Draft'), findsNothing);
          expect(find.byTooltip('Edit Draft'), findsNothing);

          await tester.tap(find.widgetWithText(Tab, 'Buy & Sell'));
          await tester.pumpAndSettle();
          expect(find.text('Correct Sale'), findsNothing);

          await tester.tap(find.byTooltip('More options'));
          await tester.pumpAndSettle();
          expect(find.text('Reverse Complete Deal'), findsNothing);
        },
      );
    }

    testWidgets('renders draft deal with edit draft action', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final dealId = DealId('33333333-3333-4333-8333-333333333333');
      final deal = Deal(
        id: dealId,
        dealerId: 'dealer-1',
        dealNumber: 'D-DSK-000003',
        devicePrefix: 'DSK',
        localSequence: 3,
        status: DealStatus.draft,
        isReversed: false,
        createdAt: DateTime(2026, 10, 25, 10, 0),
        updatedAt: DateTime(2026, 10, 25, 10, 0),
      );

      final aggregate = DealAggregate(deal: deal, purchase: null, sale: null);

      await tester.pumpWidget(
        createWidget(dealId: dealId, aggregate: aggregate),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Draft — not recorded yet.'), findsOneWidget);
      expect(find.text('Edit Draft'), findsOneWidget);
    });

    testWidgets(
      'renders Payments & Collections tab with live settlement projection and actions (CT-046)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final dealId = DealId('11111111-1111-4111-8111-111111111111');
        final deal = Deal(
          id: dealId,
          dealerId: 'dealer-1',
          dealNumber: 'D-DSK-000001',
          devicePrefix: 'DSK',
          localSequence: 1,
          status: DealStatus.completed,
          isReversed: false,
          createdAt: DateTime(2026, 10, 25, 10, 0),
          updatedAt: DateTime(2026, 10, 25, 12, 0),
        );

        final purchase = DealPurchase(
          id: PurchaseId('55555555-5555-4555-8555-555555555551'),
          dealId: dealId,
          supplierPartyId: supplierParty.id,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(40.0),
          ratePaisaPerMt: 2500000,
          totalAmount: PkrAmount.fromRupees(1000000),
          status: 'confirmed',
          createdAt: DateTime(2026, 10, 25, 10, 0),
        );

        final sale = DealSale(
          id: SaleId('66666666-6666-4666-8666-666666666661'),
          dealId: dealId,
          customerPartyId: customerParty.id,
          saleDate: BusinessDate(2026, 10, 25),
          soldWeight: WeightMt.fromMt(40.0),
          ratePaisaPerMt: 3750000,
          totalAmount: PkrAmount.fromRupees(1500000),
          paymentStatus: 'partial',
          status: 'finalized',
          createdAt: DateTime(2026, 10, 25, 12, 0),
        );

        final aggregate = DealAggregate(
          deal: deal,
          purchase: purchase,
          sale: sale,
        );

        final settlement = DealSettlementProjection(
          dealId: dealId,
          purchasePayable: PkrAmount.fromRupees(1000000),
          supplierPaidAmount: PkrAmount.fromRupees(400000),
          supplierPaymentStatus: DealPaymentStatus.partial,
          saleReceivable: PkrAmount.fromRupees(1500000),
          customerCollectedAmount: PkrAmount.fromRupees(500000),
          customerCollectionStatus: DealPaymentStatus.partial,
        );

        await tester.pumpWidget(
          createWidget(
            dealId: dealId,
            aggregate: aggregate,
            settlement: settlement,
          ),
        );
        await tester.pumpAndSettle();

        // Tap on Tab 3: Payments & Collections
        await tester.tap(find.widgetWithText(Tab, 'Payments'));
        await tester.pumpAndSettle();

        // Verify the independent supplier and customer payment sections.
        expect(find.text('Already Paid'), findsOneWidget);
        expect(find.text('Already Received'), findsOneWidget);

        // Verify Supplier Payable Position
        expect(find.text('Money to Pay'), findsOneWidget);
        expect(find.text('Pay Supplier'), findsOneWidget);

        // Verify Customer Collection Position
        expect(find.text('Money to Receive'), findsOneWidget);
        expect(find.text('Receive Payment'), findsOneWidget);

        // Verify projected amounts
        expect(
          find.text(PkrAmount.fromRupees(400000).format()),
          findsOneWidget,
        ); // Linked Payments Made
        expect(
          find.text(PkrAmount.fromRupees(600000).format()),
          findsOneWidget,
        ); // Outstanding Supplier Balance
        expect(
          find.text(PkrAmount.fromRupees(500000).format()),
          findsOneWidget,
        ); // Linked Receipts Collected
        expect(
          find.text(PkrAmount.fromRupees(1000000).format()),
          findsNWidgets(2),
        ); // Total purchase payable & Outstanding customer receivable
      },
    );

    testWidgets(
      'renders Operations tab with destination delivery confirmation card (CT-062)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final dealId = DealId('11111111-1111-4111-8111-111111111111');
        final deal = Deal(
          id: dealId,
          dealerId: 'dealer-1',
          dealNumber: 'D-DSK-000001',
          devicePrefix: 'DSK',
          localSequence: 1,
          status: DealStatus.pendingSale,
          isReversed: false,
          createdAt: DateTime(2026, 10, 25, 10, 0),
          updatedAt: DateTime(2026, 10, 25, 10, 30),
        );

        final purchase = DealPurchase(
          id: PurchaseId('55555555-5555-4555-8555-555555555551'),
          dealId: dealId,
          supplierPartyId: supplierParty.id,
          truckId: truck.id,
          driverId: driver.id,
          purchaseDate: const BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(40.5),
          ratePaisaPerMt: 3500000,
          totalAmount: PkrAmount.fromRupees(1417500),
          mineName: 'Pit 7 Chamalang',
          status: 'posted',
          createdAt: DateTime(2026, 10, 25, 10, 0),
        );

        final aggregate = DealAggregate(
          deal: deal,
          purchase: purchase,
          sale: null,
        );

        await tester.pumpWidget(
          createWidget(dealId: dealId, aggregate: aggregate),
        );
        await tester.pumpAndSettle();

        // Switch to Operations & Logistics tab
        await tester.tap(find.widgetWithText(Tab, 'Transport'));
        await tester.pumpAndSettle();

        // Check Destination Delivery Confirmation Card
        expect(find.text('Delivery Details'), findsOneWidget);
        expect(find.text('Delivery not confirmed'), findsOneWidget);
        expect(find.text('Confirm Delivery'), findsOneWidget);
      },
    );
  });
}
