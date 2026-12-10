import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/financial_reversal_providers.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Deal, ExpenseLine, ExpenseVoucher, Party, PaymentVoucher;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/core/widgets/erp_components.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/banking/ui/banking_screen.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deals/ui/deal_detail_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/expenses/providers/expense_providers.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_direct_expense_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/expenses_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/pay_freight_screen.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/parties/ui/parties_screen.dart';
import 'package:afridicoaldealererp/features/parties/ui/party_form_screen.dart';
import 'package:afridicoaldealererp/features/parties/ui/party_ledger_screen.dart';
import 'package:afridicoaldealererp/features/payments/providers/payment_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/expense_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/expense_report_screen.dart';
import 'package:afridicoaldealererp/features/settings/ui/financial_reversal_screen.dart';
import 'package:afridicoaldealererp/features/sync/models/sync_summary_stats.dart';
import 'package:afridicoaldealererp/features/sync/providers/sync_dashboard_providers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';
import 'package:afridicoaldealererp/features/weighbridge/providers/weighbridge_providers.dart';

class _FakeExpenseService extends ExpenseService {
  _FakeExpenseService(AppDatabase db) : super(db: db);

  ExpenseVoucherDraft? lastDirectDraft;
  FreightPaymentDraft? lastFreightDraft;
  DealId? lastDealId;

  @override
  Future<ExpenseVoucher> postDirectExpenseVoucher({
    required ExpenseVoucherDraft draft,
    required DealId dealId,
    OperationId? operationId,
    String customEventType = 'DIRECT_EXPENSE_POSTED',
    Map<String, dynamic>? extraPayload,
  }) async {
    lastDirectDraft = draft;
    lastDealId = dealId;
    return ExpenseVoucher(
      id: 'exp-v-1',
      operationId: operationId ?? OperationId('op-1'),
      dealerId: 'dealer-1',
      accountId: draft.accountId,
      settlementMode: draft.settlementMode,
      payeeId: draft.payeeId,
      totalAmount: draft.totalAmount,
      expenseDate: draft.expenseDate,
      description: draft.description,
      isReversed: false,
      createdAt: DateTime(2026, 11, 1),
      lines: [
        for (final line in draft.lines)
          ExpenseLine(
            id: 'line-${line.category.name}',
            expenseVoucherId: 'exp-v-1',
            category: line.category,
            dealId: dealId,
            amount: line.amount,
            notes: line.notes,
          ),
      ],
    );
  }

  @override
  Future<ExpenseVoucher> postTransportFreightPayment({
    required FreightPaymentDraft draft,
    OperationId? operationId,
  }) async {
    lastFreightDraft = draft;
    return ExpenseVoucher(
      id: 'fr-v-1',
      operationId: operationId ?? OperationId('op-2'),
      dealerId: 'dealer-1',
      accountId: draft.accountId,
      settlementMode: draft.isOnAccount ? 'on_account' : 'paid',
      payeeId: draft.payeeId,
      totalAmount: draft.amount,
      expenseDate: draft.paymentDate,
      description: 'Transport Freight',
      isReversed: false,
      createdAt: DateTime(2026, 11, 1),
      lines: const [],
    );
  }
}

class _FakePaymentService extends PaymentService {
  _FakePaymentService(AppDatabase db) : super(db: db);

  MakePaymentDraft? lastDraft;

  @override
  Future<PaymentVoucher> postMakePaymentVoucher({
    required MakePaymentDraft draft,
    OperationId? operationId,
  }) async {
    lastDraft = draft;
    return PaymentVoucher(
      id: VoucherId('99999999-9999-4999-8999-999999999999'),
      operationId:
          operationId ?? OperationId('88888888-8888-4888-8888-888888888888'),
      dealerId: 'dealer-1',
      voucherType: PaymentVoucherType.partyPaymentMade,
      accountId: draft.accountId,
      partyId: draft.partyId,
      dealId: draft.dealId,
      amount: draft.amount,
      paymentDate: draft.paymentDate,
      notes: draft.notes,
      isReversed: false,
      createdAt: DateTime(2026, 11, 1),
    );
  }
}

class _FakePartyService extends PartyService {
  _FakePartyService(AppDatabase db)
    : super(database: db, uuidService: UuidService());

  bool? capturedIsServiceProvider;

  @override
  Future<List<Party>> findPotentialDuplicates({
    required String name,
    PartyId? excludePartyId,
  }) async => const [];

  @override
  Future<Party> createParty({
    required String name,
    String? phone,
    String? email,
    String? address,
    String? notes,
    bool isSupplier = true,
    bool isCustomer = true,
    bool isTransporter = false,
    bool isMiner = false,
    bool isServiceProvider = false,
  }) async {
    capturedIsServiceProvider = isServiceProvider;
    return Party(
      id: PartyId('77777777-7777-4777-8777-777777777777'),
      dealerId: 'dealer-1',
      name: name,
      normalizedName: Party.normalize(name),
      phone: phone,
      address: address,
      notes: notes,
      isSupplier: isSupplier,
      isCustomer: isCustomer,
      isTransporter: isTransporter,
      isMiner: isMiner,
      isServiceProvider: isServiceProvider,
      createdAt: DateTime(2026, 11, 1),
      updatedAt: DateTime(2026, 11, 1),
    );
  }
}

class _FakeExpenseReportService extends Fake implements ExpenseReportService {
  @override
  String generateCsvReport({
    required List<ExpenseReportItem> items,
    required ExpenseReportSummary summary,
    String? dealerName,
  }) => 'CSV';
}

class _WarningFinancialReversalService extends FinancialReversalService {
  _WarningFinancialReversalService(AppDatabase db) : super(db: db);

  bool called = false;

  final entry = JournalEntry(
    id: '11111111-1111-4111-8111-111111111111',
    operationId: '22222222-2222-4222-8222-222222222222',
    accountingDate: '2026-11-05',
    memo: 'On-account direct expense voucher',
    createdAt: DateTime(2026, 11, 5),
    isReversed: false,
  );

  @override
  Stream<List<JournalEntry>> watchReversibleJournalEntries() =>
      Stream.value([entry]);

  @override
  Stream<List<JournalLine>> watchJournalLines(JournalEntryId entryId) =>
      Stream.value(const []);

  @override
  Future<bool> isEntryPeriodClosed(JournalEntry entry) async => false;

  @override
  Future<FinancialReversalResult> reverseAndReissue(
    FinancialReversalRequest request, {
    OperationId? operationId,
    DealId? completeDealId,
    OperationId? previousReversalOperationId,
  }) async {
    called = true;
    return FinancialReversalResult(
      originalEntryId: request.originalEntryId,
      reversalEntryId: JournalEntryId('99999999-9999-4999-8999-999999999999'),
      operationId:
          operationId ?? OperationId('00000000-0000-4000-8000-000000000099'),
      postingDate: const BusinessDate(2026, 11, 6),
      isClosedPeriodAdjustment: false,
      hasReplacement: false,
      warning: 'Payee Quetta Crane Services had already been paid Rs 25,000.00; their balance is now an advance.',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final accountId = AccountId('11111111-1111-4111-8111-111111111111');
  final dealId = DealId('22222222-2222-4222-8222-222222222222');
  final serviceProviderId = PartyId('33333333-3333-4333-8333-333333333333');
  final dualRolePayeeId = PartyId('44444444-4444-4444-8444-444444444444');
  final customerOnlyId = PartyId('55555555-5555-4555-8555-555555555555');

  final cashAccount = OwnedAccount(
    id: accountId,
    dealerId: 'dealer-1',
    type: OwnedAccountType.cash,
    label: 'Main Cash',
    isSystemCash: true,
    createdAt: DateTime(2026, 10, 1),
  );

  final serviceProvider = Party(
    id: serviceProviderId,
    dealerId: 'dealer-1',
    name: 'Quetta Crane Services',
    normalizedName: 'quetta crane services',
    isServiceProvider: true,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
  );

  final dualRolePayee = Party(
    id: dualRolePayeeId,
    dealerId: 'dealer-1',
    name: 'Khyber Mine & Haulage',
    normalizedName: 'khyber mine haulage',
    isSupplier: true,
    isTransporter: true,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
  );

  final customerOnly = Party(
    id: customerOnlyId,
    dealerId: 'dealer-1',
    name: 'Lahore Bricks Co',
    normalizedName: 'lahore bricks co',
    isCustomer: true,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
  );

  group('Pay-later direct expense UI tests', () {
    testWidgets(
      'AddDirectExpenseScreen supports Pay later on mobile, hides account, shows summary & posts on_account',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeExpense = _FakeExpenseService(db);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              expenseServiceProvider.overrideWithValue(fakeExpense),
              ownedAccountsStreamProvider.overrideWith(
                (ref) => Stream.value([cashAccount]),
              ),
              accountBalanceProvider(accountId).overrideWith(
                (ref) => Stream.value(
                  AccountBalanceProjection(
                    accountId: accountId,
                    currentBalance: const PkrAmount.zero(), // zero cash
                  ),
                ),
              ),
              partiesStreamProvider.overrideWith(
                (ref) => Stream.value([serviceProvider, customerOnly]),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: AddDirectExpenseScreen(
                  dealId: dealId,
                  dealNumber: 'D-DSK-000101',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pay now'), findsOneWidget);
        expect(find.text('Pay later'), findsOneWidget);
        expect(find.text('Paying Bank or Cash Account *'), findsOneWidget);

        // Switch to Pay later
        await tester.tap(find.text('Pay later'));
        await tester.pumpAndSettle();

        expect(find.text('Paying Bank or Cash Account *'), findsNothing);
        expect(find.byType(ErpSelectFormField<PartyId>), findsOneWidget);
        expect(find.text('Add new'), findsOneWidget);

        // Enter amount
        final amountField = find.widgetWithText(
          TextFormField,
          'Amount (PKR) *',
        );
        await tester.enterText(amountField, '25000');
        await tester.pumpAndSettle();

        // Select service provider payee (customerOnly should not appear)
        await tester.ensureVisible(find.byType(ErpSelectFormField<PartyId>));
        await tester.tap(find.byType(ErpSelectFormField<PartyId>));
        await tester.pumpAndSettle();
        expect(find.text('Lahore Bricks Co'), findsNothing);
        await tester.tap(find.text('Quetta Crane Services'));
        await tester.pumpAndSettle();

        // Review summary required wording
        expect(
          find.text(
            'Added to payable: Quetta Crane Services. No cash moves now.',
          ),
          findsOneWidget,
        );

        // Submit should succeed even with zero cash
        await tester.ensureVisible(find.text('Post Direct Expense'));
        await tester.tap(find.text('Post Direct Expense'));
        await tester.pumpAndSettle();

        expect(fakeExpense.lastDirectDraft, isNotNull);
        expect(fakeExpense.lastDirectDraft!.accountId, isNull);
        expect(fakeExpense.lastDirectDraft!.payeeId, equals(serviceProviderId));
        expect(
          fakeExpense.lastDirectDraft!.settlementMode,
          equals('on_account'),
        );
      },
    );

    testWidgets(
      'PayFreightScreen supports Pay later on desktop, hides account, shows summary & Add new opens PartyFormScreen',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeExpense = _FakeExpenseService(db);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              expenseServiceProvider.overrideWithValue(fakeExpense),
              ownedAccountsStreamProvider.overrideWith(
                (ref) => Stream.value([cashAccount]),
              ),
              accountBalanceProvider(accountId).overrideWith(
                (ref) => Stream.value(
                  AccountBalanceProjection(
                    accountId: accountId,
                    currentBalance: const PkrAmount.zero(),
                  ),
                ),
              ),
              partiesStreamProvider.overrideWith(
                (ref) => Stream.value([dualRolePayee, customerOnly]),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: PayFreightScreen(
                  dealId: dealId,
                  dealNumber: 'D-DSK-000102',
                  truckPlate: 'QTA-909',
                  driverName: 'Sher Khan',
                  loadingWeight: WeightMt.fromMt(30.0),
                  deliveredWeight: WeightMt.fromMt(30.0),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Pay later
        await tester.tap(find.text('Pay later'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Paid freight reduces the selected'),
          findsNothing,
        );
        expect(
          find.text('Payee (Transporter / Service Provider) *'),
          findsOneWidget,
        );

        // Verify Add new opens PartyFormScreen with Service provider chip
        await tester.tap(find.text('Add new'));
        await tester.pumpAndSettle();
        expect(find.text('Service provider'), findsOneWidget);
        // Close PartyFormScreen back to PayFreightScreen
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Enter freight rate
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Freight Rate (Rs / MT) *'),
          '1000',
        );
        await tester.pumpAndSettle();

        // Pick payee
        await tester.tap(find.byType(DropdownButtonFormField<PartyId>));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Khyber Mine & Haulage').last);
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Added to payable: Khyber Mine & Haulage. No cash moves now.',
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('Post Freight Payment'));
        await tester.pumpAndSettle();

        expect(fakeExpense.lastFreightDraft, isNotNull);
        expect(fakeExpense.lastFreightDraft!.accountId, isNull);
        expect(fakeExpense.lastFreightDraft!.payeeId, equals(dualRolePayeeId));
        expect(fakeExpense.lastFreightDraft!.isOnAccount, isTrue);
      },
    );

    testWidgets(
      'PartyFormScreen displays Service provider checkbox and persists isServiceProvider=true',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeParty = _FakePartyService(db);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [partyServiceProvider.overrideWithValue(fakeParty)],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const PartyFormScreen(
                defaultSupplier: false,
                defaultCustomer: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Service provider'), findsOneWidget);
        await tester.tap(find.text('Service provider'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Party / Business Name *'),
          'Gwadar Port Weighing Co',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Contact Phone Number *'),
          '03001234567',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Yard / Business Address *'),
          'Port Road, Gwadar',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Internal Notes / Remarks *'),
          'Weighbridge contractor',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Create Party'));
        await tester.pumpAndSettle();

        expect(fakeParty.capturedIsServiceProvider, isTrue);
      },
    );

    testWidgets(
      'PartyLedgerScreen shows We owe / Advance for payee and Pay button opens MakePayment with dealId == null even for dual-role supplier + transporter',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePayment = _FakePaymentService(db);

        final dualRoleStatement = PartyLedgerStatement(
          partyId: dualRolePayeeId,
          entries: [
            PartyLedgerEntry(
              lineId: 'l1',
              entryId: 'e1',
              operationId: 'op1',
              accountingDate: '2026-10-20',
              entryMemo: 'Freight payable on D-KBL-000042',
              lineMemo: 'On-account freight',
              debit: const PkrAmount.zero(),
              credit: PkrAmount.fromRupees(50000),
              signedEffect: PkrAmount.fromRupees(-50000),
              runningSignedBalance: PkrAmount.fromRupees(-50000),
              createdAt: DateTime(2026, 10, 20),
            ),
            PartyLedgerEntry(
              lineId: 'l2',
              entryId: 'e2',
              operationId: 'op2',
              accountingDate: '2026-10-25',
              entryMemo: 'Overpayment test row',
              lineMemo: 'Advance',
              debit: PkrAmount.fromRupees(60000),
              credit: const PkrAmount.zero(),
              signedEffect: PkrAmount.fromRupees(60000),
              runningSignedBalance: PkrAmount.fromRupees(10000),
              createdAt: DateTime(2026, 10, 25),
            ),
          ],
          totalDebits: PkrAmount.fromRupees(60000),
          totalCredits: PkrAmount.fromRupees(50000),
          closingSignedBalance: PkrAmount.fromRupees(-40000),
        );

        // Deal where dualRolePayee IS also the coal supplier — Pay from ledger
        // must still NOT preselect a deal (dealId == null).
        final supplierDeal = Deal(
          id: dealId,
          dealerId: 'dealer-1',
          dealNumber: 'D-KBL-000042',
          devicePrefix: 'KBL',
          localSequence: 42,
          status: DealStatus.completed,
          isReversed: false,
          createdAt: DateTime(2026, 10, 19),
          updatedAt: DateTime(2026, 10, 19),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              syncSummaryStatsProvider.overrideWithValue(
                const SyncSummaryStats.empty(isOnline: false),
              ),
              paymentServiceProvider.overrideWithValue(fakePayment),
              ownedAccountsStreamProvider.overrideWith(
                (ref) => Stream.value([cashAccount]),
              ),
              accountBalanceProvider(accountId).overrideWith(
                (ref) => Stream.value(
                  AccountBalanceProjection(
                    accountId: accountId,
                    currentBalance: PkrAmount.fromRupees(500000),
                  ),
                ),
              ),
              partiesStreamProvider.overrideWith(
                (ref) => Stream.value([dualRolePayee]),
              ),
              dealsStreamProvider.overrideWith(
                (ref) => Stream.value([supplierDeal]),
              ),
              dealSupplierMapProvider.overrideWith(
                (ref) async => {dealId: dualRolePayeeId},
              ),
              partyBalanceProvider(dualRolePayeeId).overrideWith(
                (ref) => Stream.value(
                  PartyBalanceProjection(
                    partyId: dualRolePayeeId,
                    signedNetBalance: PkrAmount.fromRupees(-40000),
                  ),
                ),
              ),
              partyLedgerStatementStreamProvider(dualRolePayeeId)
                  .overrideWith((ref) => Stream.value(dualRoleStatement)),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: PartyLedgerScreen(party: dualRolePayee),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Check We owe and Advance labels
        expect(find.text('We owe Rs 40,000.00'), findsOneWidget);
        expect(find.text('We owe Rs 50,000.00'), findsOneWidget);
        expect(find.text('Advance Rs 10,000.00'), findsOneWidget);

        // Tap Pay button on ledger
        final payButton = find.text('Pay');
        expect(payButton, findsOneWidget);
        await tester.tap(payButton);
        await tester.pumpAndSettle();

        // MakePaymentScreen is now open with dualRolePayee prefilled & no deal preselected
        expect(find.text('Make Payment Voucher'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField).first, '15000');
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Post Make Voucher'));
        await tester.tap(find.text('Post Make Voucher'));
        await tester.pumpAndSettle();

        expect(fakePayment.lastDraft, isNotNull);
        expect(fakePayment.lastDraft!.partyId, equals(dualRolePayeeId));
        expect(fakePayment.lastDraft!.dealId, isNull);
        expect(
          fakePayment.lastDraft!.amount,
          equals(PkrAmount.fromRupees(15000)),
        );

        // Dispose the provider scope so drift's stream-close timer fires
        // before the test's fake-async zone ends.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 10));
      },
    );

    testWidgets(
      'DealDetailScreen shows On account badge with payee on direct expense lines',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final deal = Deal(
          id: dealId,
          dealerId: 'dealer-1',
          dealNumber: 'D-DSK-000105',
          devicePrefix: 'DSK',
          localSequence: 105,
          status: DealStatus.pendingSale,
          isReversed: false,
          createdAt: DateTime(2026, 11, 1),
          updatedAt: DateTime(2026, 11, 1),
        );
        final purchase = DealPurchase(
          id: PurchaseId('66666666-6666-4666-8666-666666666661'),
          dealId: dealId,
          supplierPartyId: dualRolePayeeId,
          truckId: TruckId('66666666-6666-4666-8666-666666666662'),
          driverId: DriverId('66666666-6666-4666-8666-666666666663'),
          purchaseDate: const BusinessDate(2026, 11, 1),
          purchasedWeight: WeightMt.fromMt(20),
          ratePaisaPerMt: 1000000,
          totalAmount: PkrAmount.fromRupees(200000),
          status: 'posted',
          createdAt: DateTime(2026, 11, 1),
        );
        final line = ExpenseLine(
          id: 'dl-1',
          expenseVoucherId: 'dv-1',
          category: ExpenseCategory.loading,
          dealId: dealId,
          amount: PkrAmount.fromRupees(12000),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              reversibleJournalEntriesStreamProvider.overrideWith(
                (ref) => Stream.value(const []),
              ),
              dealAggregateStreamProvider(dealId).overrideWith(
                (ref) => Stream.value(
                  DealAggregate(deal: deal, purchase: purchase, sale: null),
                ),
              ),
              allPartiesStreamProvider.overrideWith(
                (ref) => Stream.value([dualRolePayee]),
              ),
              partiesStreamProvider.overrideWith(
                (ref) => Stream.value([dualRolePayee]),
              ),
              trucksStreamProvider.overrideWith(
                (ref) => Stream.value(const []),
              ),
              driversStreamProvider.overrideWith(
                (ref) => Stream.value(const []),
              ),
              weighmentsForDealProvider(dealId)
                  .overrideWith((ref) => Stream.value(const [])),
              deliveryForDealStreamProvider(dealId)
                  .overrideWith((ref) => Stream.value(null)),
              dealDirectExpensesStreamProvider(dealId)
                  .overrideWith((ref) => Stream.value([line])),
              dealDirectExpenseDisplayProvider(dealId).overrideWith(
                (ref) async => [
                  DealDirectExpenseLineView(
                    line: line,
                    isOnAccount: true,
                    payeeName: 'Quetta Crane Services',
                  ),
                ],
              ),
              dealFreightExpensesStreamProvider(dealId)
                  .overrideWith((ref) => Stream.value(const [])),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: DealDetailScreen(dealId: dealId),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('On account (Quetta Crane Services)'), findsOneWidget);
      },
    );

    testWidgets(
      'ExpensesScreen and ExpenseReportScreen show On account badge on desktop & mobile',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fakeExpense = _FakeExpenseService(db);
        final line = ExpenseLine(
          id: 'dl-1',
          expenseVoucherId: 'v-on-acct',
          category: ExpenseCategory.loading,
          dealId: dealId,
          amount: PkrAmount.fromRupees(12000),
        );
        final onAccountVoucher = ExpenseVoucher(
          id: 'v-on-acct',
          operationId: OperationId('00000000-0000-4000-8000-000000000011'),
          dealerId: 'dealer-1',
          accountId: null,
          settlementMode: 'on_account',
          payeeId: serviceProviderId,
          totalAmount: PkrAmount.fromRupees(12000),
          expenseDate: const BusinessDate(2026, 11, 2),
          description: 'Crane unloading',
          createdAt: DateTime(2026, 11, 2),
          lines: [line],
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              reversibleJournalEntriesStreamProvider.overrideWith(
                (ref) => Stream.value(const []),
              ),
              expenseServiceProvider.overrideWithValue(fakeExpense),
              ownedAccountsStreamProvider.overrideWith(
                (ref) => Stream.value([cashAccount]),
              ),
              generalExpensesStreamProvider.overrideWith(
                (ref) => Stream.value([onAccountVoucher]),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: ExpensesScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('On account'), findsOneWidget);
        expect(find.text('PAID'), findsNothing);

        // ExpenseReportScreen On account badge on desktop and mobile
        final reportItem = ExpenseReportItem(
          lineId: 'el-oa',
          voucherId: 'v-on-acct',
          operationId: 'op-oa',
          expenseDate: const BusinessDate(2026, 11, 2),
          isDirect: true,
          dealId: dealId,
          dealNumber: 'D-DSK-000105',
          category: ExpenseCategory.loading,
          categoryDisplayName: 'Loading / Labour',
          amount: PkrAmount.fromRupees(12000),
          payeeId: serviceProviderId,
          payingAccountLabel: 'On account: Quetta Crane Services',
          isCapitalizedInventory: true,
          isRecognizedCogs: false,
          isOperatingOverhead: false,
          createdAt: DateTime(2026, 11, 2),
        );
        const reportSummary = ExpenseReportSummary(
          totalExpenses: PkrAmount.zero(),
          totalDirectExpenses: PkrAmount.zero(),
          totalGeneralExpenses: PkrAmount.zero(),
          directExpensesRatio: 100,
          generalExpensesRatio: 0,
          capitalizedInventoryDirectTotal: PkrAmount.zero(),
          recognizedCogsDirectTotal: PkrAmount.zero(),
          ownerDrawingsExcludedTotal: PkrAmount.zero(),
          totalLineCount: 1,
          totalVouchersCount: 1,
          categoryBreakdowns: [],
        );

        for (final size in const [Size(1440, 900), Size(390, 844)]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                expenseReportServiceProvider.overrideWithValue(
                  _FakeExpenseReportService(),
                ),
                expenseReportStreamProvider.overrideWith(
                  (ref, filter) => Stream.value((
                    items: [reportItem],
                    summary: reportSummary,
                  )),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.light,
                home: const Scaffold(body: ExpenseReportScreen()),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('On account'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'BankingScreen links to Payables and PartiesScreen Payables view shows total outstanding & negative payees on mobile & desktop',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final container = ProviderContainer(
          overrides: [
            ownedAccountsStreamProvider.overrideWith(
              (ref) => Stream.value([cashAccount]),
            ),
            accountBalanceProvider(cashAccount.id).overrideWith(
              (ref) => Stream.value(
                AccountBalanceProjection(
                  accountId: cashAccount.id,
                  currentBalance: PkrAmount.fromRupees(100000),
                ),
              ),
            ),
            accountStatementStreamProvider.overrideWith(
              (ref, filter) => Stream.value(
                AccountStatement(
                  accountId: filter.accountId,
                  entries: const [],
                  openingBalance: const PkrAmount.zero(),
                  totalDebits: const PkrAmount.zero(),
                  totalCredits: const PkrAmount.zero(),
                  closingBalance: const PkrAmount.zero(),
                ),
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            key: UniqueKey(),
            container: container,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: BankingScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Payables'), findsOneWidget);
        await tester.tap(find.text('Payables'));
        await tester.pumpAndSettle();

        expect(container.read(partyRoleFilterProvider), equals('payables'));
        expect(
          container.read(navigationProvider),
          equals(AppNavDestination.parties),
        );

        // Render PartiesScreen filtered to Payables on mobile & desktop (no overflow!)
        for (final size in const [Size(390, 844), Size(1280, 900)]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                partyRoleFilterProvider.overrideWith((ref) => 'payables'),
                partiesStreamProvider.overrideWith(
                  (ref) => Stream.value([serviceProvider, customerOnly]),
                ),
                allPartyBalancesStreamProvider.overrideWith(
                  (ref) => Stream.value({
                    serviceProviderId.value
                        .toLowerCase(): PartyBalanceProjection(
                      partyId: serviceProviderId,
                      signedNetBalance: PkrAmount.fromRupees(-35000),
                    ),
                    customerOnlyId.value.toLowerCase(): PartyBalanceProjection(
                      partyId: customerOnlyId,
                      signedNetBalance: PkrAmount.fromRupees(20000),
                    ),
                  }),
                ),
                partyBalanceProvider(serviceProviderId).overrideWith(
                  (ref) => Stream.value(
                    PartyBalanceProjection(
                      partyId: serviceProviderId,
                      signedNetBalance: PkrAmount.fromRupees(-35000),
                    ),
                  ),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.light,
                home: const Scaffold(body: PartiesScreen()),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Total Outstanding Payables'), findsOneWidget);
          expect(find.text('Rs 35,000.00'), findsOneWidget);
          expect(find.text('Quetta Crane Services'), findsOneWidget);
          expect(find.text('Lahore Bricks Co'), findsNothing);
        }
      },
    );

    testWidgets(
      'FinancialReversalScreen surfaces advance warning returned by service',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final reversalService = _WarningFinancialReversalService(db);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              financialReversalServiceProvider.overrideWithValue(
                reversalService,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: FinancialReversalScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(DropdownButtonFormField<JournalEntry>));
        await tester.pumpAndSettle();
        await tester.tap(
          find.textContaining('On-account direct expense voucher').last,
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Reversal Reason / Audit Note *'),
          'Duplicate entry correction',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Post Reversal Voucher'));
        await tester.tap(find.text('Post Reversal Voucher'));
        // The screen keeps its submit spinner running while the advance
        // warning dialog is open, so pumpAndSettle would never settle.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(reversalService.called, isTrue);
        expect(
          find.textContaining(
            'Payee Quetta Crane Services had already been paid Rs 25,000.00; their balance is now an advance.',
          ),
          findsOneWidget,
        );

        // Tear the tree down so the spinner ticker stops before teardown.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}
