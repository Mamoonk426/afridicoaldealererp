import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/ui/confirm_delivery_screen.dart';

class MockDeliveryService implements DeliveryService {
  DeliveryDraft? capturedDraft;

  @override
  Future<DeliveryRecord> confirmDelivery({
    required DeliveryDraft draft,
    OperationId? operationId,
  }) async {
    capturedDraft = draft;
    final shortageKg = draft.deliveredWeight.inKg < 28500
        ? (28500 - draft.deliveredWeight.inKg)
        : 0;
    return DeliveryRecord(
      id: DeliveryId('cccccccc-cccc-4ccc-8ccc-cccccccccccc'),
      dealId: draft.dealId,
      deliveredWeight: draft.deliveredWeight,
      shortage: WeightMt.fromKg(shortageKg),
      deliveryDate: draft.deliveryDate,
      status: shortageKg > 0
          ? DeliveryStatus.deliveredWithShortage
          : draft.status,
      receiverName: draft.receiverName,
      destinationLocation: draft.destinationLocation,
      receivingSlipNumber: draft.receivingSlipNumber,
      notes: draft.notes,
      confirmedAt: DateTime.now(),
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<DeliveryRecord> recordCorrectedDelivery({
    required DeliveryDraft draft,
    String? previousDeliveryId,
    OperationId? operationId,
  }) => throw UnimplementedError('Not used by this test mock.');

  @override
  Stream<DeliveryRecord?> watchDeliveryForDeal(DealId dealId) =>
      Stream.value(null);

  @override
  Stream<List<DeliveryRecord>> watchAllDeliveries() => Stream.value([]);

  @override
  Future<List<DeliveryRecord>> getAllDeliveries() async => [];

  @override
  Future<DeliveryRecord?> getDeliveryForDeal(DealId dealId) async => null;

  @override
  Future<void> approveShortage({
    required DeliveryId deliveryId,
    required BusinessDate reviewDate,
    String? notes,
    OperationId? operationId,
  }) async {}
}

void main() {
  group('ConfirmDeliveryScreen Widget Tests (CT-062)', () {
    final dealId = DealId('11111111-1111-4111-8111-111111111111');
    final purchaseId = PurchaseId('55555555-5555-4555-8555-555555555551');
    final supplierId = PartyId('22222222-2222-4222-8222-222222222222');

    final testAggregate = DealAggregate(
      deal: Deal(
        id: dealId,
        dealerId: 'dealer-1',
        dealNumber: 'D-DSK-000001',
        devicePrefix: 'DSK',
        localSequence: 1,
        status: DealStatus.pendingSale,
        isReversed: false,
        createdAt: DateTime(2026, 10, 25),
        updatedAt: DateTime(2026, 10, 25),
      ),
      purchase: DealPurchase(
        id: purchaseId,
        dealId: dealId,
        supplierPartyId: supplierId,
        purchasedWeight: WeightMt.fromMt(28.500),
        ratePaisaPerMt: 1800000, // Rs 18,000 / MT
        totalAmount: PkrAmount.fromRupees(513000),
        purchaseDate: const BusinessDate(2026, 10, 25),
        status: 'posted',
        createdAt: DateTime(2026, 10, 25),
      ),
    );

    late MockDeliveryService mockService;

    setUp(() {
      mockService = MockDeliveryService();
    });

    Widget createSubject() {
      return ProviderScope(
        overrides: [
          dealAggregateStreamProvider(dealId)
              .overrideWith((ref) => Stream.value(testAggregate)),
          deliveryServiceProvider.overrideWithValue(mockService),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: ConfirmDeliveryScreen(dealId: dealId)),
        ),
      );
    }

    testWidgets(
      'renders dialog title, loading weight context, and invariant notice',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 900));
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        expect(find.text('Confirm Destination Delivery'), findsOneWidget);
        expect(find.text('Deal D-DSK-000001'), findsOneWidget);
        expect(
          find.text('Loading Weight: 28.500 MT (28500 kg)'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Confirm the actual delivered quantity'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'entering delivered weight calculates live shortage comparison',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 900));
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        final weightField = find.widgetWithText(
          TextFormField,
          'Confirmed Delivered Weight (MT) *',
        );
        expect(weightField, findsOneWidget);

        // Enter 28.000 MT (shortage of 0.500 MT / 500 kg against 28.500 MT loading weight)
        await tester.enterText(weightField, '28.000');
        await tester.pumpAndSettle();

        expect(
          find.text('Transit Shortage: 0.500 MT (500 kg)'),
          findsOneWidget,
        );

        // Enter 28.500 MT (exact match)
        await tester.enterText(weightField, '28.500');
        await tester.pumpAndSettle();

        expect(find.text('Full Delivery: +0.000 MT surplus'), findsOneWidget);
      },
    );

    testWidgets('form validation requires valid delivered weight', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 900));
      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Confirm Delivery'));
      await tester.pumpAndSettle();

      expect(find.text('Delivered weight is required.'), findsOneWidget);
      expect(mockService.capturedDraft, isNull);
    });

    testWidgets('submits valid delivery draft with destination details', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 900));
      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      final weightField = find.widgetWithText(
        TextFormField,
        'Confirmed Delivered Weight (MT) *',
      );
      final receiverField = find.widgetWithText(
        TextFormField,
        'Receiver Name / Gate Signee',
      );
      final locationField = find.widgetWithText(
        TextFormField,
        'Destination / Unloading Point',
      );
      final slipField = find.widgetWithText(
        TextFormField,
        'Receiving Slip # / Customer GRN',
      );

      await tester.enterText(weightField, '28.150');
      await tester.enterText(receiverField, 'Haji Karim');
      await tester.enterText(locationField, 'Lucky Cement Pezu');
      await tester.enterText(slipField, 'GRN-9901');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Confirm Delivery'));
      await tester.pumpAndSettle();

      expect(mockService.capturedDraft, isNotNull);
      expect(mockService.capturedDraft!.dealId, equals(dealId));
      expect(mockService.capturedDraft!.deliveredWeight.inKg, equals(28150));
      expect(mockService.capturedDraft!.receiverName, equals('Haji Karim'));
      expect(
        mockService.capturedDraft!.destinationLocation,
        equals('Lucky Cement Pezu'),
      );
      expect(
        mockService.capturedDraft!.receivingSlipNumber,
        equals('GRN-9901'),
      );
    });
  });
}
