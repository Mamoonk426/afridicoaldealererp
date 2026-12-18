import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/ui/shortage_review_screen.dart';

class MockDeliveryServiceForShortageReview implements DeliveryService {
  DeliveryId? capturedDeliveryId;
  BusinessDate? capturedReviewDate;
  String? capturedNotes;

  @override
  Future<void> approveShortage({
    required DeliveryId deliveryId,
    required BusinessDate reviewDate,
    String? notes,
    OperationId? operationId,
  }) async {
    capturedDeliveryId = deliveryId;
    capturedReviewDate = reviewDate;
    capturedNotes = notes;
  }

  @override
  Future<DeliveryRecord> confirmDelivery({
    required DeliveryDraft draft,
    OperationId? operationId,
  }) => throw UnimplementedError();

  @override
  Future<DeliveryRecord> recordCorrectedDelivery({
    required DeliveryDraft draft,
    String? previousDeliveryId,
    OperationId? operationId,
  }) => throw UnimplementedError('Not used by this test mock.');

  @override
  Future<List<DeliveryRecord>> getAllDeliveries() async => [];

  @override
  Future<DeliveryRecord?> getDeliveryForDeal(DealId dealId) async => null;

  @override
  Stream<List<DeliveryRecord>> watchAllDeliveries() => Stream.value([]);

  @override
  Stream<DeliveryRecord?> watchDeliveryForDeal(DealId dealId) =>
      Stream.value(null);
}

void main() {
  group('ShortageReviewScreen Widget Tests (CT-063 / CT-064)', () {
    final dealId = DealId('11111111-1111-4111-8111-111111111111');
    final deliveryId = DeliveryId('22222222-2222-4222-8222-222222222222');
    final supplierId = PartyId('33333333-3333-4333-8333-333333333333');
    final purchaseId = PurchaseId('44444444-4444-4444-8444-444444444444');

    final testAggregate = DealAggregate(
      deal: Deal(
        id: dealId,
        dealerId: 'dealer-1',
        dealNumber: 'D-DSK-000042',
        devicePrefix: 'DSK',
        localSequence: 42,
        status: DealStatus.pendingSale,
        isReversed: false,
        createdAt: DateTime(2026, 10, 20),
        updatedAt: DateTime(2026, 10, 20),
      ),
      purchase: DealPurchase(
        id: purchaseId,
        dealId: dealId,
        supplierPartyId: supplierId,
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000, // Rs. 35,000 / MT
        totalAmount: PkrAmount.fromRupees(1400000),
        purchaseDate: const BusinessDate(2026, 10, 20),
        status: 'posted',
        createdAt: DateTime(2026, 10, 20),
      ),
    );

    final testDelivery = DeliveryRecord(
      id: deliveryId,
      dealId: dealId,
      dealNumber: 'D-DSK-000042',
      deliveredWeight: WeightMt.fromMt(38.0),
      shortage: WeightMt.fromMt(2.0), // 2 MT shortage
      deliveryDate: const BusinessDate(2026, 10, 22),
      status: DeliveryStatus.deliveredWithShortage,
      receiverName: 'Gate Signee Tariq',
      destinationLocation: 'Fauji Mill Site',
      confirmedAt: DateTime(2026, 10, 22),
      createdAt: DateTime(2026, 10, 22),
    );

    late MockDeliveryServiceForShortageReview mockService;

    setUp(() {
      mockService = MockDeliveryServiceForShortageReview();
    });

    Widget createSubject() {
      return ProviderScope(
        overrides: [
          dealAggregateProvider(dealId)
              .overrideWith((ref) => Future.value(testAggregate)),
          deliveryServiceProvider.overrideWithValue(mockService),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ShortageReviewScreen(dealId: dealId, delivery: testDelivery),
          ),
        ),
      );
    }

    testWidgets(
      'renders weight comparison, attributable cost, and policy notice (CT-063)',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        // Header check
        expect(find.text('Shortage Review & Approval'), findsOneWidget);
        expect(find.textContaining('D-DSK-000042'), findsOneWidget);

        // Weight Comparison
        expect(find.text('Loaded Purchase Weight'), findsOneWidget);
        expect(find.textContaining('40.000 MT'), findsOneWidget);
        expect(find.text('Verified Delivered Weight'), findsOneWidget);
        expect(find.textContaining('38.000 MT'), findsOneWidget);
        expect(find.text('Transit Shortage'), findsOneWidget);
        expect(find.textContaining('-2.000 MT'), findsOneWidget);

        // Cost Basis & Attributable Loss (2 MT * 35,000 = Rs. 70,000)
        expect(find.text('Purchase Cost Basis (Rate / MT)'), findsOneWidget);
        expect(find.textContaining('35,000'), findsWidgets);
        expect(find.text('Attributable Shortage Loss'), findsOneWidget);
        expect(find.textContaining('70,000'), findsOneWidget);

        // Policy Notice
        expect(
          find.textContaining('Dealer bears physical weighbridge shortage'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Supplier and customer balances remain strictly unchanged',
          ),
          findsOneWidget,
        );

        // Approval Button
        expect(find.text('Approve & Post Shortage Voucher'), findsOneWidget);
      },
    );

    testWidgets(
      'approving invokes approveShortage on DeliveryService with notes and date (CT-064)',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        // Enter notes
        final notesField = find.byType(TextField);
        expect(notesField, findsOneWidget);
        await tester.enterText(
          notesField,
          'Weighbridge tolerance exceeded. Approved by owner.',
        );

        // Tap Approve & Post
        final approveButton = find.text('Approve & Post Shortage Voucher');
        await tester.ensureVisible(approveButton);
        await tester.pumpAndSettle();
        await tester.tap(approveButton);
        await tester.pumpAndSettle();

        expect(mockService.capturedDeliveryId, equals(deliveryId));
        expect(mockService.capturedReviewDate, equals(BusinessDate.today()));
        expect(
          mockService.capturedNotes,
          equals('Weighbridge tolerance exceeded. Approved by owner.'),
        );
      },
    );
  });
}
