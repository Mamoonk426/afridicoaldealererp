import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Party, DealerProfile;
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/opening_balances/providers/opening_balance_providers.dart';
import 'package:afridicoaldealererp/features/opening_balances/ui/opening_balance_adjustment_screen.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';

class MockOpeningBalanceService extends OpeningBalanceService {
  MockOpeningBalanceService(AppDatabase db) : super(db: db);

  OpeningBalanceAdjustmentDraft? lastDraft;
  bool shouldThrowLockedPeriod = false;

  @override
  Future<OpeningBalanceAdjustment> postOpeningAdjustment({
    required OpeningBalanceAdjustmentDraft draft,
    OperationId? operationId,
  }) async {
    if (shouldThrowLockedPeriod) {
      throw const LockedPeriodFailure(
        periodName: '2026-10',
        message: 'Cannot post adjustment in closed period 2026-10.',
      );
    }
    lastDraft = draft;
    return OpeningBalanceAdjustment(
      id: 'adj-01',
      operationId: operationId ?? OperationId('op-01'),
      targetType: draft.targetType,
      partyId: draft.partyId,
      accountId: draft.accountId,
      targetLabel: draft.targetLabel,
      difference: draft.difference,
      adjustmentDate: draft.adjustmentDate,
      reason: draft.reason,
      createdAt: DateTime.now(),
    );
  }
}

class MockProjectionsService extends ProjectionsService {
  MockProjectionsService(super.db);

  final Map<PartyId, PartyBalanceProjection> partyBalances = {};
  final Map<AccountId, AccountBalanceProjection> accountBalances = {};

  @override
  Future<PartyBalanceProjection> getPartyBalance(PartyId partyId) async {
    return partyBalances[partyId] ??
        PartyBalanceProjection(
          partyId: partyId,
          signedNetBalance: PkrAmount.zero(),
        );
  }

  @override
  Stream<PartyBalanceProjection> watchPartyBalance(PartyId partyId) {
    return Stream.value(
      partyBalances[partyId] ??
          PartyBalanceProjection(
            partyId: partyId,
            signedNetBalance: PkrAmount.zero(),
          ),
    );
  }

  @override
  Future<AccountBalanceProjection> getAccountBalance(
    AccountId accountId,
  ) async {
    return accountBalances[accountId] ??
        AccountBalanceProjection(
          accountId: accountId,
          currentBalance: PkrAmount.zero(),
        );
  }

  @override
  Stream<AccountBalanceProjection> watchAccountBalance(AccountId accountId) {
    return Stream.value(
      accountBalances[accountId] ??
          AccountBalanceProjection(
            accountId: accountId,
            currentBalance: PkrAmount.zero(),
          ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final cashAccountId = AccountId('11111111-1111-4111-8111-111111111111');
  final customerPartyId = PartyId('22222222-2222-4222-8222-222222222222');

  final sampleAccount = OwnedAccount(
    id: cashAccountId,
    dealerId: 'dealer-1',
    type: OwnedAccountType.cash,
    label: 'Main Office Cash Drawer',
    isSystemCash: true,
    createdAt: DateTime(2026, 1, 1),
  );

  final sampleParty = Party(
    id: customerPartyId,
    dealerId: 'dealer-1',
    name: 'Lucky Cement Industries',
    normalizedName: 'lucky cement industries',
    isCustomer: true,
    isSupplier: false,
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );

  Widget createTestWidget({
    required MockOpeningBalanceService mockService,
    required MockProjectionsService mockProjections,
  }) {
    return ProviderScope(
      overrides: [
        openingBalanceServiceProvider.overrideWithValue(mockService),
        projectionsServiceProvider.overrideWithValue(mockProjections),
        allPartiesStreamProvider.overrideWith(
          (ref) => Stream.value([sampleParty]),
        ),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([sampleAccount]),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: OpeningBalanceAdjustmentScreen()),
      ),
    );
  }

  testWidgets('renders opening balance adjustment dialog correctly (CT-055)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());

    final mockService = MockOpeningBalanceService(db);
    final mockProjections = MockProjectionsService(db);

    await tester.pumpWidget(
      createTestWidget(
        mockService: mockService,
        mockProjections: mockProjections,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Opening-Balance Adjustment'), findsOneWidget);
    expect(find.text('Target Type'), findsOneWidget);
    expect(find.text('Customer / Supplier'), findsOneWidget);
    expect(find.text('Bank / Cash Account'), findsOneWidget);
    expect(find.text('Adjustment Reason / Audit Note *'), findsOneWidget);
    expect(find.text('Post Adjustment Voucher'), findsOneWidget);
  });

  testWidgets('party adjustment validates input and posts delta journal', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());

    final mockService = MockOpeningBalanceService(db);
    final mockProjections = MockProjectionsService(db);
    mockProjections.partyBalances[customerPartyId] = PartyBalanceProjection(
      partyId: customerPartyId,
      signedNetBalance: PkrAmount.fromRupees(400000), // Rs. 400,000 receivable
    );

    await tester.pumpWidget(
      createTestWidget(
        mockService: mockService,
        mockProjections: mockProjections,
      ),
    );
    await tester.pumpAndSettle();

    // Select Party
    await tester.tap(find.byType(DropdownButtonFormField<Party>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lucky Cement Industries (Customer)').last);
    await tester.pumpAndSettle();

    // Current balance should be visible
    expect(find.textContaining('400,000.00'), findsOneWidget);

    // Enter corrected balance 500000
    final amountFinder = find.widgetWithText(
      TextFormField,
      'Corrected Opening Amount (PKR) *',
    );
    await tester.enterText(amountFinder, '500000');
    await tester.pumpAndSettle();

    // Enter audit reason
    final reasonFinder = find.widgetWithText(
      TextFormField,
      'Adjustment Reason / Audit Note *',
    );
    await tester.enterText(
      reasonFinder,
      'Audit reconciliation confirmed higher opening balance',
    );
    await tester.pumpAndSettle();

    // Tap submit
    await tester.ensureVisible(find.text('Post Adjustment Voucher'));
    await tester.tap(find.text('Post Adjustment Voucher'));
    await tester.pumpAndSettle();

    expect(mockService.lastDraft, isNotNull);
    expect(
      mockService.lastDraft!.targetType,
      OpeningAdjustmentTargetType.party,
    );
    expect(mockService.lastDraft!.partyId, customerPartyId);
    expect(mockService.lastDraft!.currentBalance, PkrAmount.fromRupees(400000));
    expect(
      mockService.lastDraft!.adjustedBalance,
      PkrAmount.fromRupees(500000),
    );
    expect(mockService.lastDraft!.difference, PkrAmount.fromRupees(100000));
    expect(
      mockService.lastDraft!.reason,
      'Audit reconciliation confirmed higher opening balance',
    );
  });

  testWidgets('bank account adjustment posts delta correctly', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());

    final mockService = MockOpeningBalanceService(db);
    final mockProjections = MockProjectionsService(db);
    mockProjections.accountBalances[cashAccountId] = AccountBalanceProjection(
      accountId: cashAccountId,
      currentBalance: PkrAmount.fromRupees(100000), // Rs. 100,000
    );

    await tester.pumpWidget(
      createTestWidget(
        mockService: mockService,
        mockProjections: mockProjections,
      ),
    );
    await tester.pumpAndSettle();

    // Switch to Bank / Cash Account segment
    await tester.tap(find.text('Bank / Cash Account'));
    await tester.pumpAndSettle();

    // Select Account
    await tester.tap(find.byType(DropdownButtonFormField<OwnedAccount>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Main Office Cash Drawer (CASH)').last);
    await tester.pumpAndSettle();

    // Enter corrected balance 125000
    final amountFinder = find.widgetWithText(
      TextFormField,
      'Corrected Opening Balance (PKR) *',
    );
    await tester.enterText(amountFinder, '125000');
    await tester.pumpAndSettle();

    // Enter audit reason
    final reasonFinder = find.widgetWithText(
      TextFormField,
      'Adjustment Reason / Audit Note *',
    );
    await tester.enterText(
      reasonFinder,
      'Counted unrecorded cash envelope in safe',
    );
    await tester.pumpAndSettle();

    // Tap submit
    await tester.ensureVisible(find.text('Post Adjustment Voucher'));
    await tester.tap(find.text('Post Adjustment Voucher'));
    await tester.pumpAndSettle();

    expect(mockService.lastDraft, isNotNull);
    expect(
      mockService.lastDraft!.targetType,
      OpeningAdjustmentTargetType.account,
    );
    expect(mockService.lastDraft!.accountId, cashAccountId);
    expect(mockService.lastDraft!.currentBalance, PkrAmount.fromRupees(100000));
    expect(
      mockService.lastDraft!.adjustedBalance,
      PkrAmount.fromRupees(125000),
    );
    expect(mockService.lastDraft!.difference, PkrAmount.fromRupees(25000));
  });

  testWidgets(
    'displays error banner when closed-period lock triggers (CT-055 Policy)',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() => db.close());

      final mockService = MockOpeningBalanceService(db);
      mockService.shouldThrowLockedPeriod = true;

      final mockProjections = MockProjectionsService(db);
      mockProjections.partyBalances[customerPartyId] = PartyBalanceProjection(
        partyId: customerPartyId,
        signedNetBalance: PkrAmount.fromRupees(400000),
      );

      await tester.pumpWidget(
        createTestWidget(
          mockService: mockService,
          mockProjections: mockProjections,
        ),
      );
      await tester.pumpAndSettle();

      // Select Party
      await tester.tap(find.byType(DropdownButtonFormField<Party>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lucky Cement Industries (Customer)').last);
      await tester.pumpAndSettle();

      // Enter corrected balance
      final amountFinder = find.widgetWithText(
        TextFormField,
        'Corrected Opening Amount (PKR) *',
      );
      await tester.enterText(amountFinder, '450000');
      await tester.pumpAndSettle();

      // Enter audit reason
      final reasonFinder = find.widgetWithText(
        TextFormField,
        'Adjustment Reason / Audit Note *',
      );
      await tester.enterText(reasonFinder, 'Reconciliation correction');
      await tester.pumpAndSettle();

      // Submit
      await tester.ensureVisible(find.text('Post Adjustment Voucher'));
      await tester.tap(find.text('Post Adjustment Voucher'));
      await tester.pumpAndSettle();

      // Expect error banner
      expect(
        find.text('Cannot post adjustment in closed period 2026-10.'),
        findsOneWidget,
      );
    },
  );
}
