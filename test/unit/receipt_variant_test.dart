import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_aggregate.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_purchase.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_sale.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/receipts/models/receipt_variant.dart';

void main() {
  final dealId = DealId('11111111-1111-4111-8111-111111111111');
  final supplierId = PartyId('22222222-2222-4222-8222-222222222222');
  final customerId = PartyId('33333333-3333-4333-8333-333333333333');
  final purchaseId = PurchaseId('44444444-4444-4444-8444-444444444444');
  final saleId = SaleId('55555555-5555-4555-8555-555555555555');

  final basePurchase = DealPurchase(
    id: purchaseId,
    dealId: dealId,
    supplierPartyId: supplierId,
    purchaseDate: BusinessDate(2026, 10, 25),
    purchasedWeight: WeightMt.fromMt(40.5),
    ratePaisaPerMt: 3500000,
    totalAmount: PkrAmount.fromRupees(1417500),
    mineName: 'Pit 7 Chamalang',
    status: 'posted',
    createdAt: DateTime.now(),
  );

  final baseSale = DealSale(
    id: saleId,
    dealId: dealId,
    customerPartyId: customerId,
    saleDate: BusinessDate(2026, 10, 27),
    soldWeight: WeightMt.fromMt(40.2),
    ratePaisaPerMt: 4200000,
    totalAmount: PkrAmount.fromRupees(1688400),
    mineNo: 'Pit 4 Chamalang',
    status: 'finalized',
    paymentStatus: 'unpaid',
    createdAt: DateTime.now(),
  );

  group('ReceiptVariant Domain Invariant Tests (CT-040)', () {
    test(
      'verifies correct document headings and confidentiality properties',
      () {
        expect(
          ReceiptVariant.purchaseOnly.documentHeading,
          equals('PURCHASE RECEIPT / INWARD GOODS'),
        );
        expect(ReceiptVariant.purchaseOnly.isInternalConfidential, isFalse);

        expect(
          ReceiptVariant.saleOnly.documentHeading,
          equals('SALE INVOICE / RECEIPT'),
        );
        expect(ReceiptVariant.saleOnly.isInternalConfidential, isFalse);

        expect(
          ReceiptVariant.combined.documentHeading,
          equals('COMBINED DEAL RECORD (INTERNAL SETTLEMENT)'),
        );
        expect(ReceiptVariant.combined.isInternalConfidential, isTrue);
      },
    );

    test('for deal without purchase: all variants are disabled', () {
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

      final aggregate = DealAggregate(deal: deal, purchase: null, sale: null);

      expect(ReceiptVariant.purchaseOnly.isAvailableFor(aggregate), isFalse);
      expect(
        ReceiptVariant.purchaseOnly.unavailableReason(aggregate),
        contains('No purchase record'),
      );

      expect(ReceiptVariant.saleOnly.isAvailableFor(aggregate), isFalse);
      expect(
        ReceiptVariant.saleOnly.unavailableReason(aggregate),
        contains('sale not finalized yet'),
      );

      expect(ReceiptVariant.combined.isAvailableFor(aggregate), isFalse);
      expect(
        ReceiptVariant.combined.unavailableReason(aggregate),
        contains('Combined record requires'),
      );
    });

    test('for pending_sale deal: purchase-only is available, sale-only and combined are strictly disabled', () {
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

      final aggregate = DealAggregate(
        deal: deal,
        purchase: basePurchase,
        sale: null,
      );

      // Invariant: Purchase Only is available
      expect(ReceiptVariant.purchaseOnly.isAvailableFor(aggregate), isTrue);
      expect(ReceiptVariant.purchaseOnly.unavailableReason(aggregate), isNull);

      // Invariant: Sale Only is strictly disabled before finalized sale (DL-06)
      expect(ReceiptVariant.saleOnly.isAvailableFor(aggregate), isFalse);
      expect(
        ReceiptVariant.saleOnly.unavailableReason(aggregate),
        contains('sale not finalized yet'),
      );

      // Invariant: Combined is strictly disabled before finalized sale
      expect(ReceiptVariant.combined.isAvailableFor(aggregate), isFalse);
      expect(
        ReceiptVariant.combined.unavailableReason(aggregate),
        contains('Combined record requires'),
      );
    });

    test('for completed deal: all three variants are available', () {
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

      final aggregate = DealAggregate(
        deal: deal,
        purchase: basePurchase,
        sale: baseSale,
      );

      expect(ReceiptVariant.purchaseOnly.isAvailableFor(aggregate), isTrue);
      expect(ReceiptVariant.saleOnly.isAvailableFor(aggregate), isTrue);
      expect(ReceiptVariant.combined.isAvailableFor(aggregate), isTrue);
    });

    test(
      'verifies customer facing defaults and confidentiality rules (CT-077)',
      () {
        final deal = Deal(
          id: dealId,
          dealerId: 'dealer-1',
          dealNumber: 'D-DSK-000004',
          devicePrefix: 'DSK',
          localSequence: 4,
          status: DealStatus.completed,
          isReversed: false,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          closedAt: DateTime.now(),
        );

        final completedAggregate = DealAggregate(
          deal: deal,
          purchase: basePurchase,
          sale: baseSale,
        );

        final pendingAggregate = DealAggregate(
          deal: deal.copyWith(status: DealStatus.pendingSale),
          purchase: basePurchase,
          sale: null,
        );

        final draftAggregate = DealAggregate(
          deal: deal.copyWith(status: DealStatus.draft),
          purchase: null,
          sale: null,
        );

        // Invariant: Customer-facing default for completed deal is strictly saleOnly (CT-077)
        expect(
          ReceiptVariant.defaultFor(completedAggregate),
          equals(ReceiptVariant.saleOnly),
        );

        // Invariant: Before finalized sale, default is purchaseOnly
        expect(
          ReceiptVariant.defaultFor(pendingAggregate),
          equals(ReceiptVariant.purchaseOnly),
        );
        expect(
          ReceiptVariant.defaultFor(draftAggregate),
          equals(ReceiptVariant.purchaseOnly),
        );

        // Flag checks
        expect(ReceiptVariant.saleOnly.isCustomerFacingDefault, isTrue);
        expect(ReceiptVariant.purchaseOnly.isCustomerFacingDefault, isFalse);
        expect(ReceiptVariant.combined.isCustomerFacingDefault, isFalse);
      },
    );
  });
}
