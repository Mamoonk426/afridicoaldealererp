import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/corrections/ui/transaction_correction_wizard.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/internal_transfer_draft.dart';
import 'package:afridicoaldealererp/core/accounting/financial_reversal_providers.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Deal, Party, Truck, Driver;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/corrections/providers/correction_providers.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_aggregate.dart'
    as deal_models;
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deals/ui/deal_detail_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/expenses/providers/expense_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';
import 'package:afridicoaldealererp/features/weighbridge/providers/weighbridge_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const dealerId = '00000000-0000-0000-0000-000000000001';
  final supplierPartyId = PartyId('11111111-1111-4111-8111-111111111111');
  final customerPartyId = PartyId('22222222-2222-4222-8222-222222222222');
  final truckId = TruckId('33333333-3333-4333-8333-333333333333');
  final driverId = DriverId('44444444-4444-4444-8444-444444444444');

  late AppDatabase db;
  late UuidService uuidService;
  late UnitOfWork unitOfWork;
  late DeviceEnrollmentService deviceEnrollmentService;
  late DealService dealService;
  late FinancialReversalService reversalService;
  late TransactionCorrectionService correctionService;
  late Party supplier;
  late Party customer;
  late Truck truck;
  late Driver driver;

  Future<void> seedBaseData() async {
    final now = DateTime(2026, 12, 1, 9, 0);
    await db
        .into(db.devices)
        .insert(
          DevicesCompanion.insert(
            id: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
            deviceUuid: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
            devicePrefix: 'DSK',
            nextDealSeq: const Value(1),
            isActive: const Value(true),
            createdAt: now,
          ),
        );
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: supplierPartyId.value,
            dealerId: dealerId,
            name: 'Bolan Coal Mines',
            normalizedName: 'bolan coal mines',
            isSupplier: const Value(true),
            isCustomer: const Value(false),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: customerPartyId.value,
            dealerId: dealerId,
            name: 'Lucky Cement Industries',
            normalizedName: 'lucky cement industries',
            isSupplier: const Value(false),
            isCustomer: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.trucks)
        .insert(
          TrucksCompanion.insert(
            id: truckId.value,
            plateNumber: 'TK-7744',
            createdAt: now,
          ),
        );
    await db
        .into(db.drivers)
        .insert(
          DriversCompanion.insert(
            id: driverId.value,
            name: 'Gul Muhammad',
            createdAt: now,
          ),
        );
  }

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    uuidService = const UuidService();
    unitOfWork = UnitOfWork(db: db, uuidService: uuidService);
    deviceEnrollmentService = DeviceEnrollmentService(
      database: db,
      uuidService: uuidService,
      secureStorage: const FlutterSecureStorage(),
    );
    dealService = DealService(
      database: db,
      uuidService: uuidService,
      unitOfWork: unitOfWork,
      deviceEnrollmentService: deviceEnrollmentService,
    );
    reversalService = FinancialReversalService(
      db: db,
      unitOfWork: unitOfWork,
      uuidService: uuidService,
    );
    correctionService = TransactionCorrectionService(
      db,
      reversalService,
      dealService,
      PaymentService(db: db, unitOfWork: unitOfWork, uuidService: uuidService),
      ExpenseService(db: db, unitOfWork: unitOfWork, uuidService: uuidService),
      DeliveryService(db: db),
      uuidService,
    );
    final now = DateTime(2026, 12, 1, 9, 0);
    supplier = Party(
      id: supplierPartyId,
      dealerId: dealerId,
      name: 'Bolan Coal Mines',
      normalizedName: 'bolan coal mines',
      isSupplier: true,
      isCustomer: false,
      createdAt: now,
      updatedAt: now,
    );
    customer = Party(
      id: customerPartyId,
      dealerId: dealerId,
      name: 'Lucky Cement Industries',
      normalizedName: 'lucky cement industries',
      isSupplier: false,
      isCustomer: true,
      createdAt: now,
      updatedAt: now,
    );
    truck = Truck(id: truckId, plateNumber: 'TK-7744', createdAt: now);
    driver = Driver(id: driverId, name: 'Gul Muhammad', createdAt: now);
    await seedBaseData();
  });

  tearDown(() => db.close());

  final correctionAccountId = AccountId('55555555-5555-4555-8555-555555555555');
  final correctionDestinationAccountId = AccountId(
    '66666666-6666-4666-8666-666666666666',
  );
  final correctionDealId = DealId('66666666-6666-4666-8666-666666666666');

  Future<void> seedCorrectionFinancialContext({
    bool includeDeal = false,
  }) async {
    final now = DateTime(2026, 12, 1, 9, 0);
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: correctionAccountId.value,
            dealerId: dealerId,
            accountType: 'BANK',
            accountLabel: 'Correction Test Bank',
            bankName: const Value('Correction Test Bank'),
            accountNumber: const Value('TEST-001'),
            createdAt: now,
          ),
        );
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: correctionDestinationAccountId.value,
            dealerId: dealerId,
            accountType: 'CASH',
            accountLabel: 'Correction Test Cash',
            createdAt: now,
          ),
        );
    await unitOfWork.executeCommand(
      operationId: uuidService.generateOperationId(),
      aggregateType: 'account',
      aggregateId: correctionAccountId.value,
      eventType: 'OPENING_BALANCE_ACCOUNT',
      accountingDate: BusinessDate(2026, 12, 1),
      journalEntry: JournalEntryDraft(
        memo: 'Correction test opening balance',
        lines: [
          JournalLineDraft.debit(
            accountId: correctionAccountId,
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(1000000),
          ),
          JournalLineDraft.credit(
            accountType: AccountType.equity,
            amount: PkrAmount.fromRupees(1000000),
          ),
        ],
      ),
      payload: const <String, dynamic>{},
      action: (_) async {},
    );
    if (includeDeal) {
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: correctionDealId.value,
              dealerId: dealerId,
              dealNumber: 'D-DSK-000099',
              devicePrefix: 'DSK',
              localSequence: 99,
              status: DealStatus.completed.name,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
  }

  Widget buildCorrectionWizardHost(String operationId) {
    final account = OwnedAccount(
      id: correctionAccountId,
      dealerId: dealerId,
      type: OwnedAccountType.bank,
      label: 'Correction Test Bank',
      bankName: 'Correction Test Bank',
      accountNumber: 'TEST-001',
      isSystemCash: false,
      createdAt: DateTime(2026, 12, 1, 9, 0),
    );
    final destinationAccount = OwnedAccount(
      id: correctionDestinationAccountId,
      dealerId: dealerId,
      type: OwnedAccountType.cash,
      label: 'Correction Test Cash',
      bankName: null,
      accountNumber: null,
      isSystemCash: false,
      createdAt: DateTime(2026, 12, 1, 9, 0),
    );
    return ProviderScope(
      overrides: [
        transactionCorrectionServiceProvider.overrideWithValue(
          correctionService,
        ),
        partiesStreamProvider.overrideWith(
          (ref) => Stream.value([supplier, customer]),
        ),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([account, destinationAccount]),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: TransactionCorrectionWizard(originalOperationId: operationId),
      ),
    );
  }

  Future<void> submitStageTwoCorrection(WidgetTester tester) async {
    expect(find.text('Preview before posting'), findsOneWidget);
    final submit = find.byKey(const ValueKey('correction_submit_button'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(
      find.text('Enter at least 5 characters explaining the correction.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('correction_reason_field')),
      'Corrected after checking the original transaction record.',
    );
    await tester.pump();
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('correction_result_dialog')),
      findsOneWidget,
    );
    expect(find.text('Reversal and replacement posted'), findsOneWidget);
  }

  Widget buildHost({
    required DealId dealId,
    required deal_models.DealAggregate aggregate,
  }) {
    return ProviderScope(
      overrides: [
        transactionCorrectionServiceProvider.overrideWithValue(
          correctionService,
        ),
        financialReversalServiceProvider.overrideWithValue(reversalService),
        dealAggregateStreamProvider(dealId)
            .overrideWith((ref) => Stream.value(aggregate)),
        reversibleJournalEntriesStreamProvider.overrideWith(
          (ref) => Stream.value([]),
        ),
        dealSettlementStreamProvider(dealId).overrideWith(
          (ref) => Stream.value(
            DealSettlementProjection(
              dealId: dealId,
              purchasePayable:
                  aggregate.purchase?.totalAmount ?? const PkrAmount.zero(),
              supplierPaidAmount: const PkrAmount.zero(),
              supplierPaymentStatus: DealPaymentStatus.unpaid,
              saleReceivable:
                  aggregate.sale?.totalAmount ?? const PkrAmount.zero(),
              customerCollectedAmount: const PkrAmount.zero(),
              customerCollectionStatus: DealPaymentStatus.unpaid,
            ),
          ),
        ),
        deliveryForDealStreamProvider(dealId)
            .overrideWith((ref) => Stream.value(null)),
        weighmentsForDealProvider(dealId)
            .overrideWith((ref) => Stream.value([])),
        dealDirectExpensesStreamProvider(dealId)
            .overrideWith((ref) => Stream.value([])),
        dealFreightExpensesStreamProvider(dealId)
            .overrideWith((ref) => Stream.value([])),
        partiesStreamProvider.overrideWith(
          (ref) => Stream.value([supplier, customer]),
        ),
        allPartiesStreamProvider.overrideWith(
          (ref) => Stream.value([supplier, customer]),
        ),
        trucksStreamProvider.overrideWith((ref) => Stream.value([truck])),
        allTrucksStreamProvider.overrideWith((ref) => Stream.value([truck])),
        driversStreamProvider.overrideWith((ref) => Stream.value([driver])),
        allDriversStreamProvider.overrideWith((ref) => Stream.value([driver])),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: DealDetailScreen(dealId: dealId),
      ),
    );
  }

  testWidgets(
    'purchase correction form is prefilled, edits values, and posts real replacement',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final deal = await dealService.createDraftDealWithAllocatedNumber();
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: BusinessDate(2026, 12, 1),
        purchasedWeight: WeightMt.fromMt(40),
        ratePaisaPerMt: 3000000,
        mineName: 'Pit 7',
        isDraft: true,
      );
      final purchaseOperationId = uuidService.generateOperationId();
      final aggregate = await dealService.confirmPurchasePosting(
        dealId: deal.id,
        operationId: purchaseOperationId,
      );
      final originalOperationId = aggregate.purchase!.operationId!;
      expect(originalOperationId, isNotEmpty);

      await tester.pumpWidget(buildHost(dealId: deal.id, aggregate: aggregate));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(Tab, 'Buy & Sell'));
      await tester.pumpAndSettle();

      final correctPurchase = find.byKey(
        const ValueKey('correct_purchase_action'),
      );
      expect(correctPurchase, findsOneWidget);
      await tester.tap(correctPurchase);
      await tester.pumpAndSettle();

      expect(
        find.text('Original posted purchase • D-DSK-000001'),
        findsOneWidget,
      );
      expect(find.text('Bolan Coal Mines'), findsWidgets);

      final weightField = tester.widget<TextFormField>(
        find.byKey(const ValueKey('correction_weight_field')),
      );
      final rateField = tester.widget<TextFormField>(
        find.byKey(const ValueKey('correction_rate_field')),
      );
      final mineField = tester.widget<TextFormField>(
        find.byKey(const ValueKey('correction_mine_field')),
      );
      expect(weightField.controller!.text, '40.0');
      expect(rateField.controller!.text, '30000.00');
      expect(mineField.controller!.text, 'Pit 7');

      await tester.enterText(
        find.byKey(const ValueKey('correction_weight_field')),
        '42.5',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_rate_field')),
        '31000.00',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_mine_field')),
        'Pit 8',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_reason_field')),
        'Weight was entered incorrectly from the weighbridge slip.',
      );
      await tester.pump();

      final submit = find.byKey(const ValueKey('correction_submit_button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('correction_result_dialog')),
        findsOneWidget,
      );
      expect(find.text('Reversal and replacement posted'), findsOneWidget);

      final corrections = await db.select(db.transactionCorrections).get();
      expect(corrections.length, 1);
      final correction = corrections.single;
      expect(correction.transactionType, 'purchase');
      expect(correction.originalOperationId, originalOperationId);
      expect(correction.reason, contains('weighbridge slip'));
      expect(correction.reversalJournalEntryId, isNotNull);
      expect(correction.replacementTransactionId, isNotNull);
      expect(correction.replacementDealId, isNotNull);

      final purchases = await db.select(db.purchases).get();
      expect(purchases.length, 2);
      final originalPurchase = purchases.firstWhere(
        (row) => row.dealId == deal.id.value,
      );
      expect(originalPurchase.status, 'reversed');
      expect(originalPurchase.purchasedWeightKg, 40000);
      expect(originalPurchase.ratePaisaPerMt, 3000000);
      expect(originalPurchase.mineName, 'Pit 7');

      final replacementPurchase = purchases.firstWhere(
        (row) => row.dealId == correction.replacementDealId,
      );
      expect(replacementPurchase.status, 'posted');
      expect(replacementPurchase.purchasedWeightKg, 42500);
      expect(replacementPurchase.ratePaisaPerMt, 3100000);
      expect(replacementPurchase.mineName, 'Pit 8');

      final journals = await db.select(db.journalEntries).get();
      expect(journals.length, 3); // original purchase + reversal + replacement
      final originalJournal = journals.firstWhere(
        (row) => row.operationId == originalOperationId,
      );
      expect(
        originalJournal.reversalOfEntryId,
        isNull,
        reason: 'Posted original journal must remain immutable.',
      );
      final reversalJournal = journals.firstWhere(
        (row) => row.reversalOfEntryId == originalJournal.id,
      );
      expect(reversalJournal.operationId, correction.reversalOperationId);

      await tester.tap(find.byKey(const ValueKey('correction_result_done')));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'sale correction form is prefilled, edits values, and posts real replacement',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final deal = await dealService.createDraftDealWithAllocatedNumber();
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: BusinessDate(2026, 12, 1),
        purchasedWeight: WeightMt.fromMt(40),
        ratePaisaPerMt: 3000000,
        mineName: 'Pit 7',
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(
        dealId: deal.id,
        operationId: uuidService.generateOperationId(),
      );
      final saleOperationId = uuidService.generateOperationId();
      final aggregate = await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: BusinessDate(2026, 12, 2),
        soldWeight: WeightMt.fromMt(40),
        ratePaisaPerMt: 4500000,
        mineNo: 'Mine A',
        operationId: saleOperationId,
      );
      final originalOperationId = aggregate.sale!.operationId!;
      expect(originalOperationId, isNotEmpty);

      await tester.pumpWidget(buildHost(dealId: deal.id, aggregate: aggregate));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(Tab, 'Buy & Sell'));
      await tester.pumpAndSettle();

      final correctSale = find.byKey(const ValueKey('correct_sale_action'));
      expect(correctSale, findsOneWidget);
      await tester.tap(correctSale);
      await tester.pumpAndSettle();

      expect(find.text('Original posted sale • D-DSK-000001'), findsOneWidget);
      expect(find.text('Lucky Cement Industries'), findsWidgets);

      final weightField = tester.widget<TextFormField>(
        find.byKey(const ValueKey('correction_weight_field')),
      );
      final rateField = tester.widget<TextFormField>(
        find.byKey(const ValueKey('correction_rate_field')),
      );
      final mineField = tester.widget<TextFormField>(
        find.byKey(const ValueKey('correction_mine_field')),
      );
      expect(weightField.controller!.text, '40.0');
      expect(rateField.controller!.text, '45000.00');
      expect(mineField.controller!.text, 'Mine A');

      await tester.enterText(
        find.byKey(const ValueKey('correction_weight_field')),
        '39.5',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_rate_field')),
        '46000.00',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_mine_field')),
        'Mine B',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_reason_field')),
        'Sold weight and rate were corrected after weighbridge check.',
      );
      await tester.pump();

      final submit = find.byKey(const ValueKey('correction_submit_button'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('correction_result_dialog')),
        findsOneWidget,
      );
      expect(find.text('Reversal and replacement posted'), findsOneWidget);

      final corrections = await db.select(db.transactionCorrections).get();
      expect(corrections.length, 1);
      final correction = corrections.single;
      expect(correction.transactionType, 'sale');
      expect(correction.originalOperationId, originalOperationId);
      expect(correction.reversalJournalEntryId, isNotNull);
      expect(correction.replacementTransactionId, isNotNull);

      final sales = await db.select(db.sales).get();
      expect(sales.length, 2);
      final originalSale = sales.firstWhere(
        (row) => row.operationId == originalOperationId,
      );
      expect(originalSale.status, 'reversed');
      expect(originalSale.soldWeightKg, 40000);
      expect(originalSale.ratePaisaPerMt, 4500000);
      expect(originalSale.mineNo, 'Mine A');

      final replacementSale = sales.firstWhere(
        (row) => row.operationId == correction.replacementOperationId,
      );
      expect(replacementSale.status, 'finalized');
      expect(replacementSale.soldWeightKg, 39500);
      expect(replacementSale.ratePaisaPerMt, 4600000);
      expect(replacementSale.mineNo, 'Mine B');

      final refreshed = await dealService.getDealAggregate(deal.id);
      expect(refreshed!.deal.status, DealStatus.completed);
      expect(refreshed.deal.isReversed, isFalse);
      expect(refreshed.sale!.operationId, correction.replacementOperationId);

      final journals = await db.select(db.journalEntries).get();
      final reversalEntries = journals
          .where((row) => row.reversalOfEntryId != null)
          .toList();
      expect(reversalEntries.length, 1);
      expect(
        reversalEntries.single.operationId,
        correction.reversalOperationId,
      );

      await tester.tap(find.byKey(const ValueKey('correction_result_done')));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'customer receipt correction is prefilled, editable, validated and posted',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await seedCorrectionFinancialContext();
      const operationId = '77777777-7777-4777-8777-777777777777';
      final paymentService = PaymentService(
        db: db,
        unitOfWork: unitOfWork,
        uuidService: uuidService,
      );
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: correctionAccountId,
          partyId: customerPartyId,
          amount: PkrAmount.fromRupees(50000),
          paymentDate: BusinessDate(2026, 12, 3),
          notes: 'Original receipt reference',
        ),
        operationId: OperationId(operationId),
      );
      await tester.pumpWidget(buildCorrectionWizardHost(operationId));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('correction_amount_field')),
            )
            .controller!
            .text,
        '50000.00',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_amount_field')),
        '51000.00',
      );
      await submitStageTwoCorrection(tester);
      final correction =
          (await db.select(db.transactionCorrections).get()).single;
      expect(correction.transactionType, 'customer_receipt');
      expect(correction.replacementSummaryJson, contains('customer_receipt'));
    },
  );

  testWidgets(
    'supplier payment correction is prefilled, editable, validated and posted',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await seedCorrectionFinancialContext();
      const operationId = '88888888-8888-4888-8888-888888888888';
      final paymentService = PaymentService(
        db: db,
        unitOfWork: unitOfWork,
        uuidService: uuidService,
      );
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: correctionAccountId,
          partyId: supplierPartyId,
          amount: PkrAmount.fromRupees(40000),
          paymentDate: BusinessDate(2026, 12, 4),
          notes: 'Original supplier payment',
        ),
        operationId: OperationId(operationId),
      );
      await tester.pumpWidget(buildCorrectionWizardHost(operationId));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('correction_amount_field')),
            )
            .controller!
            .text,
        '40000.00',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_amount_field')),
        '41000.00',
      );
      await submitStageTwoCorrection(tester);
      final correction =
          (await db.select(db.transactionCorrections).get()).single;
      expect(correction.transactionType, 'supplier_payment');
      expect(correction.replacementSummaryJson, contains('supplier_payment'));
    },
  );

  testWidgets(
    'direct expense correction is prefilled, editable, validated and posted',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await seedCorrectionFinancialContext(includeDeal: true);
      const operationId = '99999999-9999-4999-8999-999999999999';
      final expenseService = ExpenseService(
        db: db,
        unitOfWork: unitOfWork,
        uuidService: uuidService,
      );
      await expenseService.postDirectExpenseVoucher(
        draft: ExpenseVoucherDraft(
          accountId: correctionAccountId,
          expenseDate: BusinessDate(2026, 12, 5),
          description: 'Original direct expense',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.freight,
              amount: PkrAmount.fromRupees(120000),
              dealId: correctionDealId,
            ),
          ],
        ),
        dealId: correctionDealId,
        operationId: OperationId(operationId),
      );
      await tester.pumpWidget(buildCorrectionWizardHost(operationId));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('correction_amount_field')),
            )
            .controller!
            .text,
        '120000.00',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_amount_field')),
        '121000.00',
      );
      await submitStageTwoCorrection(tester);
      final correction =
          (await db.select(db.transactionCorrections).get()).single;
      expect(correction.transactionType, 'direct_expense');
      expect(correction.replacementSummaryJson, contains('direct_expense'));
    },
  );

  testWidgets(
    'freight expense correction is prefilled, editable, validated and posted',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await seedCorrectionFinancialContext(includeDeal: true);
      const operationId = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
      final expenseService = ExpenseService(
        db: db,
        unitOfWork: unitOfWork,
        uuidService: uuidService,
      );
      await expenseService.postTransportFreightPayment(
        draft: FreightPaymentDraft(
          dealId: correctionDealId,
          accountId: correctionAccountId,
          amount: PkrAmount.fromRupees(65000),
          paymentDate: BusinessDate(2026, 12, 6),
          truckPlate: 'TK-1001',
          driverName: 'Sher Khan',
          biltyNumber: 'BL-1001',
          transporterName: 'Quetta Goods',
        ),
        operationId: OperationId(operationId),
      );
      await tester.pumpWidget(buildCorrectionWizardHost(operationId));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('correction_amount_field')),
            )
            .controller!
            .text,
        '65000.00',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('correction_bilty_field')),
            )
            .controller!
            .text,
        'BL-1001',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_amount_field')),
        '66000.00',
      );
      await submitStageTwoCorrection(tester);
      final correction =
          (await db.select(db.transactionCorrections).get()).single;
      expect(correction.transactionType, 'direct_expense');
      expect(correction.replacementSummaryJson, contains('freight_expense'));
    },
  );

  testWidgets(
    'internal transfer correction is prefilled, editable, validated and posted',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await seedCorrectionFinancialContext();
      const operationId = 'cccccccc-dddd-4eee-8fff-000000000001';
      final paymentService = PaymentService(
        db: db,
        unitOfWork: unitOfWork,
        uuidService: uuidService,
      );
      await paymentService.postInternalTransferVoucher(
        draft: InternalTransferDraft(
          sourceAccountId: correctionAccountId,
          destinationAccountId: correctionDestinationAccountId,
          amount: PkrAmount.fromRupees(25000),
          transferDate: BusinessDate(2026, 12, 5),
          notes: 'Original cash transfer',
        ),
        operationId: OperationId(operationId),
      );

      await tester.pumpWidget(buildCorrectionWizardHost(operationId));
      await tester.pumpAndSettle();

      expect(find.text('Correct Internal Transfer'), findsOneWidget);
      expect(find.text('Original posted internal transfer'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('correction_transfer_source_account_field')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey('correction_transfer_destination_account_field'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('correction_amount_field')),
            )
            .controller!
            .text,
        '25000.00',
      );

      await tester.enterText(
        find.byKey(const ValueKey('correction_amount_field')),
        '26000.00',
      );
      await submitStageTwoCorrection(tester);

      final correction =
          (await db.select(db.transactionCorrections).get()).single;
      expect(correction.transactionType, 'internal_transfer');
      expect(correction.originalOperationId, operationId);
      expect(correction.reversalJournalEntryId, isNotNull);
      expect(correction.replacementTransactionId, isNotNull);
      expect(correction.replacementSummaryJson, contains('internal_transfer'));

      final vouchers = await db.select(db.paymentVouchers).get();
      expect(vouchers.length, 2);
      expect(
        vouchers
            .where((voucher) => voucher.operationId == operationId)
            .single
            .isReversed,
        isTrue,
      );
      final replacement = vouchers.singleWhere(
        (voucher) => voucher.operationId == correction.replacementOperationId,
      );
      expect(replacement.amountPaisa, 2600000);
      expect(
        replacement.destinationAccountId,
        correctionDestinationAccountId.value,
      );
    },
  );

  testWidgets(
    'general expense correction is prefilled, editable, validated and posted',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      await seedCorrectionFinancialContext();
      const operationId = 'bbbbbbbb-cccc-4ddd-8eee-ffffffffffff';
      final expenseService = ExpenseService(
        db: db,
        unitOfWork: unitOfWork,
        uuidService: uuidService,
      );
      await expenseService.postGeneralExpenseVoucher(
        draft: ExpenseVoucherDraft(
          accountId: correctionAccountId,
          expenseDate: BusinessDate(2026, 12, 7),
          description: 'Original office rent',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.officeRent,
              amount: PkrAmount.fromRupees(30000),
            ),
          ],
        ),
        operationId: OperationId(operationId),
      );
      await tester.pumpWidget(buildCorrectionWizardHost(operationId));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('correction_amount_field')),
            )
            .controller!
            .text,
        '30000.00',
      );
      await tester.enterText(
        find.byKey(const ValueKey('correction_amount_field')),
        '31000.00',
      );
      await submitStageTwoCorrection(tester);
      final correction =
          (await db.select(db.transactionCorrections).get()).single;
      expect(correction.transactionType, 'general_expense');
      expect(correction.replacementSummaryJson, contains('general_expense'));
    },
  );
}
