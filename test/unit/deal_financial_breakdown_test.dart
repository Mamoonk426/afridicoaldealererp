import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_aggregate.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_financial_breakdown.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_purchase.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_sale.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';

void main() {
  final dealId = DealId('11111111-1111-4111-8111-111111111111');
  final supplierId = PartyId('22222222-2222-4222-8222-222222222222');
  final customerId = PartyId('33333333-3333-4333-8333-333333333333');
  final purchaseId1 = PurchaseId('44444444-4444-4444-8444-444444444441');
  final purchaseId2 = PurchaseId('44444444-4444-4444-8444-444444444442');
  final purchaseId3 = PurchaseId('44444444-4444-4444-8444-444444444443');
  final saleId3 = SaleId('55555555-5555-4555-8555-555555555553');

  group('DealFinancialBreakdown Unit Tests (CT-039)', () {
    test(
      'strictly enforces NO fabricated revenue or profit for draft deals',
      () {
        final deal = Deal(
          id: dealId,
          dealerId: 'dealer-1',
          dealNumber: 'D-DSK-000001',
          devicePrefix: 'DSK',
          localSequence: 1,
          status: DealStatus.draft,
          isReversed: false,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        final purchase = DealPurchase(
          id: purchaseId1,
          dealId: dealId,
          supplierPartyId: supplierId,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(40.0),
          ratePaisaPerMt: 3500000, // Rs 35,000 / MT -> total Rs 1,400,000
          totalAmount: PkrAmount.fromPaisa(140000000),
          status: 'draft',
          createdAt: DateTime.now(),
        );

        final aggregate = DealAggregate(
          deal: deal,
          purchase: purchase,
          sale: null,
        );
        final breakdown = DealFinancialBreakdown.fromAggregate(aggregate);

        expect(breakdown.status, equals(DealStatus.draft));
        expect(breakdown.purchaseCost.paisa, equals(140000000));
        expect(breakdown.purchasedWeight.inMt, equals(40.0));
        expect(breakdown.purchaseRate.paisaPerMt, equals(3500000));

        // Strictly zero fabricated sale revenue or profit
        expect(breakdown.saleRevenue, isNull);
        expect(breakdown.soldWeight, isNull);
        expect(breakdown.saleRate, isNull);
        expect(breakdown.grossProfit, isNull);
        expect(breakdown.grossProfitMarginPercent, isNull);
        expect(breakdown.weightVarianceKg, isNull);
        expect(breakdown.hasShortage, isFalse);
        expect(breakdown.shortageMt, equals(0.0));
      },
    );

    test('strictly enforces NO fabricated revenue or profit for pending_sale deals', () {
      final deal = Deal(
        id: dealId,
        dealerId: 'dealer-1',
        dealNumber: 'D-DSK-000002',
        devicePrefix: 'DSK',
        localSequence: 2,
        status: DealStatus.pendingSale,
        isReversed: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final purchase = DealPurchase(
        id: purchaseId2,
        dealId: dealId,
        supplierPartyId: supplierId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(45.0),
        ratePaisaPerMt: 3000000, // Rs 30,000 / MT -> Rs 1,350,000
        totalAmount: PkrAmount.fromPaisa(135000000),
        status: 'posted',
        createdAt: DateTime.now(),
      );

      final aggregate = DealAggregate(
        deal: deal,
        purchase: purchase,
        sale: null,
      );
      final breakdown = DealFinancialBreakdown.fromAggregate(aggregate);

      expect(breakdown.status, equals(DealStatus.pendingSale));
      expect(breakdown.purchaseCost.paisa, equals(135000000));
      expect(breakdown.saleRevenue, isNull);
      expect(breakdown.grossProfit, isNull);
      expect(breakdown.grossProfitMarginPercent, isNull);
      expect(breakdown.hasFinalizedSale, isFalse);
    });

    test('computes deterministic revenue, COGS, gross margin, and delivery shortage on finalized sale', () {
      final deal = Deal(
        id: dealId,
        dealerId: 'dealer-1',
        dealNumber: 'D-DSK-000003',
        devicePrefix: 'DSK',
        localSequence: 3,
        status: DealStatus.completed,
        isReversed: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        closedAt: DateTime.now(),
      );

      final purchase = DealPurchase(
        id: purchaseId3,
        dealId: dealId,
        supplierPartyId: supplierId,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(40.5), // 40,500 kg
        ratePaisaPerMt: 3500000, // Rs 35,000 / MT -> Rs 1,417,500
        totalAmount: PkrAmount.fromPaisa(141750000),
        status: 'posted',
        createdAt: DateTime.now(),
      );

      final sale = DealSale(
        id: saleId3,
        dealId: dealId,
        customerPartyId: customerId,
        saleDate: BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(40.2), // 40,200 kg (300 kg shortage)
        ratePaisaPerMt: 4200000, // Rs 42,000 / MT -> Rs 1,688,400
        totalAmount: PkrAmount.fromPaisa(168840000),
        status: 'finalized',
        paymentStatus: 'unpaid',
        createdAt: DateTime.now(),
      );

      final aggregate = DealAggregate(
        deal: deal,
        purchase: purchase,
        sale: sale,
      );
      final breakdown = DealFinancialBreakdown.fromAggregate(aggregate);

      expect(breakdown.status, equals(DealStatus.completed));
      expect(breakdown.hasFinalizedSale, isTrue);

      // Financial accuracy
      expect(breakdown.purchaseCost.paisa, equals(141750000)); // Rs 1,417,500
      expect(breakdown.saleRevenue!.paisa, equals(168840000)); // Rs 1,688,400
      expect(
        breakdown.grossProfit!.paisa,
        equals(27090000),
      ); // Rs 270,900 profit
      // Margin % = 270,900 / 1,688,400 * 100 ≈ 16.044776%
      expect(breakdown.grossProfitMarginPercent!, closeTo(16.04, 0.01));

      // Weight variance & Shortage
      expect(breakdown.weightVarianceKg, equals(-300));
      expect(breakdown.hasShortage, isTrue);
      expect(breakdown.shortageMt, equals(0.3));
    });
  });
}
