import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/receipts/models/receipt_variant.dart';
import 'package:afridicoaldealererp/features/receipts/ui/receipt_selector_dialog.dart';
import 'package:afridicoaldealererp/features/receipts/ui/receipt_view_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._initial);
  final DealerProfile _initial;

  @override
  Future<DealerProfile> build() async => _initial;
}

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
    plateNumber: 'TK-8899',
    createdAt: DateTime.now(),
  );

  final driver = Driver(
    id: DriverId('44444444-4444-4444-8444-444444444444'),
    name: 'Sher Muhammad',
    phone: '03009988776',
    createdAt: DateTime.now(),
  );

  final testDealerProfile = DealerProfile(
    id: '00000000-0000-0000-0000-000000000001',
    businessName: 'Afridi Coal Traders',
    contactPhone: '0300-7654321',
    address: 'Chaman Road, Quetta',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final pendingDealId = DealId('11111111-1111-4111-8111-111111111111');
  final pendingDeal = Deal(
    id: pendingDealId,
    dealerId: 'dealer-1',
    dealNumber: 'D-DSK-000001',
    devicePrefix: 'DSK',
    localSequence: 1,
    status: DealStatus.pendingSale,
    isReversed: false,
    createdAt: DateTime(2026, 10, 25, 10, 0),
    updatedAt: DateTime(2026, 10, 25, 10, 30),
  );

  final completedDealId = DealId('22222222-2222-4222-8222-222222222222');
  final completedDeal = Deal(
    id: completedDealId,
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

  final testPurchase = DealPurchase(
    id: PurchaseId('55555555-5555-4555-8555-555555555551'),
    dealId: pendingDealId,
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

  final testSale = DealSale(
    id: SaleId('66666666-6666-4666-8666-666666666661'),
    dealId: completedDealId,
    customerPartyId: customerParty.id,
    saleDate: BusinessDate(2026, 10, 27),
    soldWeight: WeightMt.fromMt(40.2),
    ratePaisaPerMt: 4200000,
    totalAmount: PkrAmount.fromRupees(1688400),
    mineNo: 'Pit 4 Chamalang',
    status: 'finalized',
    paymentStatus: 'unpaid',
    createdAt: DateTime(2026, 10, 27, 14, 0),
  );

  Widget createWidget({
    required Widget child,
    DealAggregate? pendingAgg,
    DealAggregate? completedAgg,
  }) {
    return ProviderScope(
      overrides: [
        if (pendingAgg != null)
          dealAggregateStreamProvider(pendingDealId)
              .overrideWith((ref) => Stream.value(pendingAgg)),
        if (completedAgg != null)
          dealAggregateStreamProvider(completedDealId)
              .overrideWith((ref) => Stream.value(completedAgg)),
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(testDealerProfile),
        ),
        partiesStreamProvider.overrideWith(
          (ref) => Stream.value([supplierParty, customerParty]),
        ),
        trucksStreamProvider.overrideWith((ref) => Stream.value([truck])),
        driversStreamProvider.overrideWith((ref) => Stream.value([driver])),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: child),
      ),
    );
  }

  group(
    'ReceiptSelectorDialog and ReceiptViewScreen Widget Tests (CT-040)',
    () {
      testWidgets(
        'shows Sale Only and Combined disabled on pending_sale deal',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final pendingAggregate = DealAggregate(
            deal: pendingDeal,
            purchase: testPurchase,
            sale: null,
          );

          await tester.pumpWidget(
            createWidget(
              child: ReceiptSelectorDialog(aggregate: pendingAggregate),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.text('Select Document Format (D-DSK-000001)'),
            findsOneWidget,
          );
          expect(find.text('Purchase Only'), findsOneWidget);
          expect(find.text('Sale Only'), findsOneWidget);
          expect(find.text('Purchase + Sale Combined'), findsOneWidget);

          // Verify DL-06 disabled notice for Sale Only
          expect(
            find.textContaining('Customer sale not finalized yet'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'on completed deal: selecting Purchase Only renders Purchase Receipt with pure read invariant',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final completedAggregate = DealAggregate(
            deal: completedDeal,
            purchase: testPurchase,
            sale: testSale,
          );

          await tester.pumpWidget(
            createWidget(
              completedAgg: completedAggregate,
              child: ReceiptViewScreen(
                dealId: completedDealId,
                initialVariant: ReceiptVariant.purchaseOnly,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Heading and Deal Number
          expect(find.text('PURCHASE RECEIPT / INWARD GOODS'), findsOneWidget);
          expect(find.text('Deal Ref: D-DSK-000002'), findsOneWidget);
          expect(find.text('Afridi Coal Traders'), findsOneWidget);

          // Supplier information visible
          expect(find.text('SUPPLIER / MINE OPERATOR'), findsOneWidget);
          expect(find.text('Balochistan Mines Corp'), findsOneWidget);
          expect(find.textContaining('Pit 7 Chamalang'), findsOneWidget);
          expect(find.text('Rs 1,417,500.00'), findsWidgets);

          // Invariant: Customer details not in Purchase Receipt
          expect(find.text('CUSTOMER / RECEIVING PARTY'), findsNothing);
          expect(find.text('Lucky Cement Industries'), findsNothing);

          // Trigger print simulation and assert pure read message
          await tester.tap(find.text('Print Document'));
          await tester.pump();

          expect(
            find.textContaining(
              'Pure read-only operation: 0 financial ledger entries affected',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'on completed deal: selecting Sale Only renders Sale Invoice with zero supplier rates',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final completedAggregate = DealAggregate(
            deal: completedDeal,
            purchase: testPurchase,
            sale: testSale,
          );

          await tester.pumpWidget(
            createWidget(
              completedAgg: completedAggregate,
              child: ReceiptViewScreen(
                dealId: completedDealId,
                initialVariant: ReceiptVariant.saleOnly,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('SALE INVOICE / RECEIPT'), findsOneWidget);
          expect(find.text('Deal Ref: D-DSK-000002'), findsOneWidget);

          // Customer visible
          expect(find.text('CUSTOMER / RECEIVING PARTY'), findsOneWidget);
          expect(find.text('Lucky Cement Industries'), findsOneWidget);
          expect(find.text('Rs 1,688,400.00'), findsWidgets);

          // Invariant: Supplier purchase rate not in Sale Receipt
          expect(find.text('SUPPLIER / MINE OPERATOR'), findsNothing);
          expect(find.text('Rs 35,000 / MT'), findsNothing);
        },
      );

      testWidgets(
        'selecting Combined requires internal authorization and renders confidential watermark',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final completedAggregate = DealAggregate(
            deal: completedDeal,
            purchase: testPurchase,
            sale: testSale,
          );

          await tester.pumpWidget(
            createWidget(
              completedAgg: completedAggregate,
              child: ReceiptViewScreen(
                dealId: completedDealId,
                initialVariant: ReceiptVariant.saleOnly,
                isAuthorized: false,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Tap Combined chip in format switcher
          await tester.tap(find.text('Purchase + Sale Combined'));
          await tester.pumpAndSettle();

          // Authorization prompt appears (CT-040 / CT-077)
          expect(find.text('Authorize Internal Document'), findsOneWidget);
          expect(
            find.textContaining('exposes confidential internal metrics'),
            findsOneWidget,
          );

          // Click Authorize & View
          await tester.tap(
            find.widgetWithText(ElevatedButton, 'Authorize & View'),
          );
          await tester.pumpAndSettle();

          // Renders Combined with Confidential Watermark
          expect(
            find.textContaining(
              'INTERNAL DEALER RECORD — STRICTLY CONFIDENTIAL',
            ),
            findsOneWidget,
          );
          expect(
            find.text('COMBINED DEAL RECORD (INTERNAL SETTLEMENT)'),
            findsOneWidget,
          );

          // Shows both Purchase and Sale particulars
          expect(find.text('Purchase (Supplier Inbound)'), findsOneWidget);
          expect(find.text('Sale (Customer Outbound)'), findsOneWidget);
          expect(find.text('Transit Shortage Loss'), findsOneWidget);
          expect(
            find.textContaining('Deal Gross Margin (16.0%):'),
            findsOneWidget,
          );
          expect(find.text('Rs 270,900.00'), findsOneWidget);
        },
      );

      testWidgets(
        'unauthorized initial Combined request safely falls back to sale-only default (CT-077)',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final completedAggregate = DealAggregate(
            deal: completedDeal,
            purchase: testPurchase,
            sale: testSale,
          );

          // Attempting to open Combined directly without authorization
          await tester.pumpWidget(
            createWidget(
              completedAgg: completedAggregate,
              child: ReceiptViewScreen(
                dealId: completedDealId,
                initialVariant: ReceiptVariant.combined,
                isAuthorized: false,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Invariant: Must fall back to saleOnly, never expose confidential purchase figures
          expect(find.text('SALE INVOICE / RECEIPT'), findsOneWidget);
          expect(find.text('Deal Ref: D-DSK-000002'), findsOneWidget);
          expect(find.text('Lucky Cement Industries'), findsOneWidget);
          expect(find.text('SUPPLIER / MINE OPERATOR'), findsNothing);
          expect(find.text('Rs 35,000 / MT'), findsNothing);
          expect(
            find.text('COMBINED DEAL RECORD (INTERNAL SETTLEMENT)'),
            findsNothing,
          );
        },
      );

      testWidgets(
        'permanent deal reference D-DSK-000002 is identical across all three variants (CT-077)',
        (tester) async {
          tester.view.physicalSize = const Size(1440, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final completedAggregate = DealAggregate(
            deal: completedDeal,
            purchase: testPurchase,
            sale: testSale,
          );

          // 1. Sale Only
          await tester.pumpWidget(
            createWidget(
              completedAgg: completedAggregate,
              child: ReceiptViewScreen(
                dealId: completedDealId,
                initialVariant: ReceiptVariant.saleOnly,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Deal Ref: D-DSK-000002'), findsOneWidget);

          // Switch to Purchase Only
          await tester.tap(find.text('Purchase Only'));
          await tester.pumpAndSettle();
          expect(find.text('Deal Ref: D-DSK-000002'), findsOneWidget);

          // Switch to Combined (with authorization)
          await tester.tap(find.text('Purchase + Sale Combined'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(ElevatedButton, 'Authorize & View'),
          );
          await tester.pumpAndSettle();
          expect(find.text('Deal Ref: D-DSK-000002'), findsOneWidget);
        },
      );
    },
  );
}
