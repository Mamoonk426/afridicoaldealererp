import 'dart:convert';

import 'package:pdf/pdf.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_aggregate.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_purchase.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_sale.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_category.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher.dart';
import 'package:afridicoaldealererp/features/parties/models/party.dart';
import 'package:afridicoaldealererp/features/receipts/models/receipt_variant.dart';
import 'package:afridicoaldealererp/features/receipts/services/receipt_pdf_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/models/driver.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/models/truck.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const service = ReceiptPdfService();

  final dealId = DealId('11111111-1111-4111-8111-111111111111');
  final supplierId = PartyId('22222222-2222-4222-8222-222222222222');
  final customerId = PartyId('33333333-3333-4333-8333-333333333333');
  final purchaseId = PurchaseId('44444444-4444-4444-8444-444444444444');
  final saleId = SaleId('55555555-5555-4555-8555-555555555555');
  final truckId = TruckId('66666666-6666-4666-8666-666666666666');
  final driverId = DriverId('77777777-7777-4777-8777-777777777777');

  final baseDeal = Deal(
    id: dealId,
    dealerId: 'dealer-1',
    dealNumber: 'D-KBL-000042',
    devicePrefix: 'KBL',
    localSequence: 42,
    status: DealStatus.completed,
    isReversed: false,
    createdAt: DateTime(2026, 10, 25),
    updatedAt: DateTime(2026, 10, 27),
  );

  final basePurchase = DealPurchase(
    id: purchaseId,
    dealId: dealId,
    supplierPartyId: supplierId,
    purchaseDate: BusinessDate(2026, 10, 25),
    purchasedWeight: WeightMt.fromMt(40.5),
    ratePaisaPerMt: 3500000,
    totalAmount: PkrAmount.fromRupees(1417500),
    mineName: 'Pit 7 Chamalang',
    truckId: truckId,
    driverId: driverId,
    status: 'posted',
    createdAt: DateTime(2026, 10, 25),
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
    createdAt: DateTime(2026, 10, 27),
  );

  final defaultProfile = DealerProfile(
    id: 'prof-1',
    businessName: 'Khan & Sons Coal Merchants',
    address: 'Customs Dry Port Road, Quetta',
    contactPhone: '0300-7654321',
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );

  final supplier = Party(
    id: supplierId,
    dealerId: 'dealer-1',
    name: 'Balochistan Mining Corp',
    normalizedName: 'balochistan mining corp',
    phone: '0333-1112233',
    isSupplier: true,
    isCustomer: false,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final customer = Party(
    id: customerId,
    dealerId: 'dealer-1',
    name: 'Habibullah Power Ltd',
    normalizedName: 'habibullah power ltd',
    phone: '0321-9988776',
    isSupplier: false,
    isCustomer: true,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final truck = Truck(
    id: truckId,
    plateNumber: 'TK-9921-QTA',
    createdAt: DateTime.now(),
  );

  final driver = Driver(
    id: driverId,
    name: 'Sher Khan',
    phone: '0301-2233445',
    createdAt: DateTime.now(),
  );

  group('ReceiptPdfService (CT-041)', () {
    test(
      'generates valid Purchase Only PDF bytes starting with %PDF-',
      () async {
        final aggregate = DealAggregate(
          deal: baseDeal.copyWith(status: DealStatus.pendingSale),
          purchase: basePurchase,
          sale: null,
        );

        final pdfBytes = await service.generateReceiptPdf(
          variant: ReceiptVariant.purchaseOnly,
          aggregate: aggregate,
          profile: defaultProfile,
          supplier: supplier,
          truck: truck,
          driver: driver,
        );

        expect(pdfBytes, isNotEmpty);
        // Valid PDF magic header
        final header = utf8.decode(pdfBytes.sublist(0, 5));
        expect(header, equals('%PDF-'));
      },
    );

    test(
      'Purchase Only throws ValidationFailure when purchase is missing',
      () async {
        final aggregate = DealAggregate(
          deal: baseDeal.copyWith(status: DealStatus.draft),
          purchase: null,
          sale: null,
        );

        expect(
          () => service.generateReceiptPdf(
            variant: ReceiptVariant.purchaseOnly,
            aggregate: aggregate,
            profile: defaultProfile,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('Purchase receipt requires a recorded purchase'),
            ),
          ),
        );
      },
    );

    test('generates valid Sale Only PDF bytes for finalized sale', () async {
      final aggregate = DealAggregate(
        deal: baseDeal,
        purchase: basePurchase,
        sale: baseSale,
      );

      final pdfBytes = await service.generateReceiptPdf(
        variant: ReceiptVariant.saleOnly,
        aggregate: aggregate,
        profile: defaultProfile,
        customer: customer,
        truck: truck,
        driver: driver,
      );

      expect(pdfBytes, isNotEmpty);
      final header = utf8.decode(pdfBytes.sublist(0, 5));
      expect(header, equals('%PDF-'));
    });

    test('Sale Only throws ValidationFailure when sale is null or not finalized (DL-06)', () async {
      final pendingSaleAggregate = DealAggregate(
        deal: baseDeal.copyWith(status: DealStatus.pendingSale),
        purchase: basePurchase,
        sale: null,
      );

      expect(
        () => service.generateReceiptPdf(
          variant: ReceiptVariant.saleOnly,
          aggregate: pendingSaleAggregate,
          profile: defaultProfile,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('Sale receipt disabled until customer sale is finalized'),
          ),
        ),
      );

      final draftSale = DealSale(
        id: saleId,
        dealId: dealId,
        customerPartyId: customerId,
        saleDate: BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(40.2),
        ratePaisaPerMt: 4200000,
        totalAmount: PkrAmount.fromRupees(1688400),
        mineNo: 'Pit 4 Chamalang',
        status: 'draft',
        paymentStatus: 'unpaid',
        createdAt: DateTime(2026, 10, 27),
      );

      final unfinalizedSaleAggregate = DealAggregate(
        deal: baseDeal.copyWith(status: DealStatus.pendingSale),
        purchase: basePurchase,
        sale: draftSale,
      );

      expect(
        () => service.generateReceiptPdf(
          variant: ReceiptVariant.saleOnly,
          aggregate: unfinalizedSaleAggregate,
          profile: defaultProfile,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('Sale receipt disabled until customer sale is finalized'),
          ),
        ),
      );
    });

    test('Combined throws ValidationFailure without explicit internal authorization (CT-077)', () async {
      final aggregate = DealAggregate(
        deal: baseDeal,
        purchase: basePurchase,
        sale: baseSale,
      );

      expect(
        () => service.generateReceiptPdf(
          variant: ReceiptVariant.combined,
          aggregate: aggregate,
          profile: defaultProfile,
          isInternalAuthorized: false,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains(
              'Combined document exposes confidential purchase cost and selling price',
            ),
          ),
        ),
      );
    });

    test('generates valid Combined PDF bytes with confidential watermark when authorized (CT-077)', () async {
      final aggregate = DealAggregate(
        deal: baseDeal,
        purchase: basePurchase,
        sale: baseSale,
      );

      final pdfBytes = await service.generateReceiptPdf(
        variant: ReceiptVariant.combined,
        aggregate: aggregate,
        profile: defaultProfile,
        supplier: supplier,
        customer: customer,
        truck: truck,
        driver: driver,
        isInternalAuthorized: true,
      );

      expect(pdfBytes, isNotEmpty);
      final header = utf8.decode(pdfBytes.sublist(0, 5));
      expect(header, equals('%PDF-'));
    });

    test(
      'Combined throws ValidationFailure when sale is not finalized',
      () async {
        final pendingSaleAggregate = DealAggregate(
          deal: baseDeal.copyWith(status: DealStatus.pendingSale),
          purchase: basePurchase,
          sale: null,
        );

        expect(
          () => service.generateReceiptPdf(
            variant: ReceiptVariant.combined,
            aggregate: pendingSaleAggregate,
            profile: defaultProfile,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains(
                'Combined receipt requires a committed purchase and finalized customer sale',
              ),
            ),
          ),
        );
      },
    );

    test('uses fallback business identity placeholders when profile fields are blank', () async {
      final blankProfile = DealerProfile(
        id: 'prof-2',
        businessName: '',
        address: '',
        contactPhone: null,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      final aggregate = DealAggregate(
        deal: baseDeal,
        purchase: basePurchase,
        sale: baseSale,
      );

      final pdfBytes = await service.generateReceiptPdf(
        variant: ReceiptVariant.combined,
        aggregate: aggregate,
        profile: blankProfile,
        isInternalAuthorized: true,
      );

      expect(pdfBytes, isNotEmpty);
      final header = utf8.decode(pdfBytes.sublist(0, 5));
      expect(header, equals('%PDF-'));
    });

    test(
      'long recorded details flow on a Letter page without layout failure',
      () async {
        final aggregate = DealAggregate(
          deal: baseDeal,
          purchase: basePurchase,
          sale: baseSale,
        );
        final longProfile = defaultProfile.copyWith(
          businessName: 'Khan & Sons Coal Merchants and Logistics',
          address: List.filled(
            34,
            'Main Bypass Road, Industrial Area, Quetta, Balochistan',
          ).join(', '),
        );
        final pdfBytes = await service.generateReceiptPdf(
          variant: ReceiptVariant.combined,
          aggregate: aggregate,
          profile: longProfile,
          supplier: supplier.copyWith(
            name: 'Balochistan Mining Corporation and Regional Coal Suppliers',
          ),
          customer: customer.copyWith(
            name: 'Habibullah Power and Industrial Energy Limited',
          ),
          truck: truck,
          driver: driver,
          isInternalAuthorized: true,
          pageFormat: PdfPageFormat.letter,
        );

        expect(utf8.decode(pdfBytes.sublist(0, 5)), '%PDF-');
      },
    );

    test(
      'generates valid Purchase and Combined PDF bytes when directExpenses are included',
      () async {
        final aggregate = DealAggregate(
          deal: baseDeal,
          purchase: basePurchase,
          sale: baseSale,
        );

        final expenses = [
          ExpenseLine(
            id: 'exp-1',
            expenseVoucherId: 'v-1',
            category: ExpenseCategory.freight,
            amount: PkrAmount.fromRupees(45000),
            notes: 'Truck freight charge',
            dealId: dealId,
          ),
          ExpenseLine(
            id: 'exp-2',
            expenseVoucherId: 'v-1',
            category: ExpenseCategory.weighbridge,
            amount: PkrAmount.fromRupees(1500),
            notes: 'Scale weighment fee',
            dealId: dealId,
          ),
        ];

        // 1. Purchase Only with direct expenses
        final purchasePdf = await service.generateReceiptPdf(
          variant: ReceiptVariant.purchaseOnly,
          aggregate: aggregate,
          profile: defaultProfile,
          directExpenses: expenses,
        );
        expect(purchasePdf, isNotEmpty);
        expect(utf8.decode(purchasePdf.sublist(0, 5)), '%PDF-');

        // 2. Combined with direct expenses and authorized internal view
        final combinedPdf = await service.generateReceiptPdf(
          variant: ReceiptVariant.combined,
          aggregate: aggregate,
          profile: defaultProfile,
          isInternalAuthorized: true,
          directExpenses: expenses,
        );
        expect(combinedPdf, isNotEmpty);
        expect(utf8.decode(combinedPdf.sublist(0, 5)), '%PDF-');
      },
    );
  });
}
