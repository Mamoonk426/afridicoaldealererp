import 'package:afridicoaldealererp/app/shell/erp_workflow_screen.dart';
import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';
import 'package:afridicoaldealererp/app/shell/erp_workspace_route.dart';
import 'package:afridicoaldealererp/app/shell/widgets/desktop_sidebar.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Party, DealerProfile;
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/supabase_client/providers/supabase_providers.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/core/widgets/erp_selectors.dart';
import 'package:afridicoaldealererp/core/widgets/responsive_data_view.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_unlock_screen.dart';
import 'package:afridicoaldealererp/features/authentication/providers/session_inactivity_provider.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/bank_cash/ui/account_statement_screen.dart';
import 'package:afridicoaldealererp/features/banking/ui/banking_screen.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/ui/confirm_delivery_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/ui/shortage_review_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_direct_expense_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_general_expense_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/pay_freight_screen.dart';
import 'package:afridicoaldealererp/features/opening_balances/ui/go_live_wizard_screen.dart';
import 'package:afridicoaldealererp/features/opening_balances/ui/opening_balance_adjustment_screen.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/parties/ui/parties_screen.dart';
import 'package:afridicoaldealererp/features/parties/ui/party_form_screen.dart';
import 'package:afridicoaldealererp/features/parties/ui/party_ledger_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/make_payment_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/owner_drawing_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/receive_payment_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/transfer_funds_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/settings/ui/edit_business_profile_screen.dart';
import 'package:afridicoaldealererp/features/settings/ui/financial_reversal_screen.dart';
import 'package:afridicoaldealererp/features/weighbridge/ui/record_weighment_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late AppDatabase database;
  late ProviderContainer container;
  late Party party;
  late OwnedAccount account;
  late DealerProfile profile;
  late DealId dealId;
  late DeliveryRecord delivery;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    database = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        supabaseClientProvider.overrideWithValue(
          SupabaseClient('http://127.0.0.1:1', 'navigation-test'),
        ),
        connectivityServiceProvider.overrideWith((ref) {
          final service = ControllableNetworkConnectivityService(
            initialOnline: false,
          );
          ref.onDispose(service.dispose);
          return service;
        }),
      ],
    );
    party = await container
        .read(partyServiceProvider)
        .createParty(
          name: 'Navigation test party',
          phone: '03001234567',
          address: 'Fixture address',
          notes: 'Navigation test fixture',
        );
    account = await container
        .read(ownedAccountServiceProvider)
        .ensureCashInHand();
    profile = await container.read(dealerProfileProvider.future);
    await container.read(currentDeviceProvider.future);
    final service = container.read(dealServiceProvider);
    final deal = await service.createDraftDeal(
      devicePrefix: 'TEST',
      localSequence: 1,
      dealNumber: 'D-TEST-000001',
    );
    dealId = deal.id;
    await service.recordPurchase(
      dealId: dealId,
      supplierPartyId: party.id,
      purchaseDate: BusinessDate.today(),
      purchasedWeight: WeightMt.fromMt(30),
      ratePaisaPerMt: 2000000,
    );
    await service.confirmPurchasePosting(dealId: dealId);
    delivery = await container
        .read(deliveryServiceProvider)
        .confirmDelivery(
          draft: DeliveryDraft(
            dealId: dealId,
            deliveredWeight: WeightMt.fromMt(29),
            deliveryDate: BusinessDate.today(),
          ),
        );
  });
  tearDown(() async {
    container.dispose();
    await database.close();
  });

  Future<List<int>> financialRows() async => [
    (await database.select(database.journalEntries).get()).length,
    (await database.select(database.journalLines).get()).length,
    (await database.select(database.paymentVouchers).get()).length,
    (await database.select(database.expenseVouchers).get()).length,
    (await database.select(database.syncOutbox).get()).length,
  ];

  Future<void> mount(WidgetTester tester, Widget home, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.light, home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectPage(WidgetTester tester) {
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(ErpWorkflowScreen), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(
      ModalRoute.of(tester.element(find.byType(ErpWorkflowScreen))),
      isA<MaterialPageRoute<dynamic>>(),
    );
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byType(DesktopSidebar), findsNothing);
    expect(find.byType(Drawer), findsNothing);
    for (final label in [
      'Expand navigation',
      'Collapse navigation',
      'Open navigation',
    ]) {
      expect(find.byTooltip(label), findsNothing);
    }
  }

  for (final width in [1440.0, 1366.0]) {
    testWidgets(
      'details hide navigation and Back preserves either surface state at $width',
      (tester) async {
        await mount(
          tester,
          const ErpWorkspaceRoute(surface: true, child: PartiesScreen()),
          Size(width, 900),
        );
        final before = await financialRows();
        for (final collapsed in [false, true]) {
          final expectedWidth = collapsed
              ? DesktopSidebar.collapsedWidth
              : DesktopSidebar.expandedWidth;
          expect(
            tester.getSize(find.byType(DesktopSidebar)).width,
            expectedWidth,
          );
          await tester.ensureVisible(find.byTooltip('View Ledger Statement'));
          await tester.tap(find.byTooltip('View Ledger Statement'));
          await tester.pumpAndSettle();
          expectPage(tester);
          await tester.ensureVisible(find.text('Receive Payment'));
          await tester.tap(find.text('Receive Payment'));
          await tester.pumpAndSettle();
          expectPage(tester);
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          expectPage(tester);
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          expect(
            tester.getSize(find.byType(DesktopSidebar)).width,
            expectedWidth,
          );
          if (!collapsed) {
            await tester.tap(find.byTooltip('Collapse navigation'));
            await tester.pumpAndSettle();
          }
        }
        await tester.tap(find.byTooltip('Expand navigation'));
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(DesktopSidebar)).width,
          DesktopSidebar.expandedWidth,
        );
        expect(await financialRows(), before);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  }

  testWidgets(
    'surface sidebar controls persist across folders and stay absent on details',
    (tester) async {
      container
          .read(navigationProvider.notifier)
          .select(AppNavDestination.parties);
      await mount(tester, const AppShell(), const Size(1440, 900));
      final before = await financialRows();
      await tester.tap(find.byTooltip('Collapse navigation'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(DesktopSidebar)).width,
        DesktopSidebar.collapsedWidth,
      );
      await tester.tap(find.byTooltip('Bank & Cash'));
      await tester.pumpAndSettle();
      expect(find.byType(BankingScreen), findsOneWidget);
      expect(container.read(navigationProvider), AppNavDestination.bankAndCash);
      expect(
        tester.getSize(find.byType(DesktopSidebar)).width,
        DesktopSidebar.collapsedWidth,
      );
      await tester.ensureVisible(find.text('Statement'));
      await tester.tap(find.text('Statement'));
      await tester.pumpAndSettle();
      expectPage(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(DesktopSidebar)).width,
        DesktopSidebar.collapsedWidth,
      );
      await tester.tap(find.byTooltip('Expand navigation'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(DesktopSidebar)).width,
        DesktopSidebar.expandedWidth,
      );
      expect(
        ModalRoute.of(tester.element(find.byType(AppShell)))!.isFirst,
        isTrue,
      );
      expect(await financialRows(), before);
      await tester.pumpWidget(const SizedBox.shrink());
      container.read(sessionInactivityServiceProvider).dispose();
      await tester.pump();
    },
  );

  testWidgets('mobile surface and details do not expose a sidebar drawer', (
    tester,
  ) async {
    container
        .read(navigationProvider.notifier)
        .select(AppNavDestination.parties);
    await mount(tester, const AppShell(), const Size(390, 1000));
    expect(find.byTooltip('Open navigation'), findsNothing);
    expect(find.byType(Drawer), findsNothing);
    expect(find.byType(DesktopSidebar), findsNothing);
    if (find.byType(ExpandableDataCard).evaluate().isNotEmpty) {
      await tester.tap(find.byType(ExpandableDataCard).first);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.byTooltip('View Ledger Statement'));
    await tester.tap(find.byTooltip('View Ledger Statement'));
    await tester.pumpAndSettle();
    expectPage(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Open navigation'), findsNothing);
    expect(find.byType(Drawer), findsNothing);
    expect(find.byType(DesktopSidebar), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    container.read(sessionInactivityServiceProvider).dispose();
    await tester.pump();
  });

  testWidgets('tablet drawer works only on the surface', (tester) async {
    container
        .read(navigationProvider.notifier)
        .select(AppNavDestination.parties);
    await mount(tester, const AppShell(), const Size(800, 1000));
    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    expect(find.byType(DesktopSidebar), findsOneWidget);
    tester.state<ScaffoldState>(find.byType(Scaffold).first).closeDrawer();
    await tester.pumpAndSettle();
    if (find.byType(ExpandableDataCard).evaluate().isNotEmpty) {
      await tester.tap(find.byType(ExpandableDataCard).first);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.byTooltip('View Ledger Statement'));
    await tester.tap(find.byTooltip('View Ledger Statement'));
    await tester.pumpAndSettle();
    expectPage(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Open navigation'), findsOneWidget);
    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    expect(find.byType(DesktopSidebar), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    container.read(sessionInactivityServiceProvider).dispose();
    await tester.pump();
  });

  for (final size in [const Size(1440, 900), const Size(390, 844)]) {
    testWidgets(
      'party list → ledger → receipt → ledger → list at ${size.width}',
      (tester) async {
        await mount(
          tester,
          const ErpWorkspaceRoute(surface: true, child: PartiesScreen()),
          size,
        );
        final before = await financialRows();
        if (find.byType(ExpandableDataCard).evaluate().isNotEmpty) {
          await tester.tap(find.byType(ExpandableDataCard).first);
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(find.byTooltip('View Ledger Statement'));
        await tester.tap(find.byTooltip('View Ledger Statement'));
        await tester.pumpAndSettle();
        expectPage(tester);
        expect(find.byType(PartyLedgerScreen), findsOneWidget);
        expect(
          ModalRoute.of(tester.element(find.byType(PartyLedgerScreen)))!
              .settings
              .name,
          '/parties/${party.id.value}/ledger',
        );
        final position = tester.state(
          find.byType(PartiesScreen, skipOffstage: false),
        );
        await tester.ensureVisible(find.text('Receive Payment'));
        await tester.tap(find.text('Receive Payment'));
        await tester.pumpAndSettle();
        expectPage(tester);
        expect(find.byType(ReceivePaymentScreen), findsOneWidget);
        final erpSelectFinder = find.byType(ErpSelectFormField<PartyId>);
        if (erpSelectFinder.evaluate().isNotEmpty) {
          final selected = tester.widget<ErpSelectFormField<PartyId>>(
            erpSelectFinder,
          );
          expect(selected.initialValue, party.id);
        } else {
          final selected = tester.widget<DropdownButtonFormField<PartyId>>(
            find.byType(DropdownButtonFormField<PartyId>),
          );
          expect(selected.initialValue, party.id);
        }
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(PartyLedgerScreen), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(PartiesScreen), findsOneWidget);
        expect(tester.state(find.byType(PartiesScreen)), same(position));
        expect(await financialRows(), before);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'bank account → statement → transfer → statement → accounts at ${size.width}',
      (tester) async {
        await mount(
          tester,
          const ErpWorkspaceRoute(surface: true, child: BankingScreen()),
          size,
        );
        final before = await financialRows();
        if (find.byType(ExpandableDataCard).evaluate().isNotEmpty) {
          await tester.tap(find.byType(ExpandableDataCard).first);
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(find.text('Statement'));
        await tester.tap(find.text('Statement'));
        await tester.pumpAndSettle();
        expectPage(tester);
        expect(find.byType(AccountStatementScreen), findsOneWidget);
        expect(
          ModalRoute.of(tester.element(find.byType(AccountStatementScreen)))!
              .settings
              .name,
          '/bank-cash/${account.id.value}/statement',
        );
        await tester.ensureVisible(find.text('Transfer'));
        await tester.tap(find.text('Transfer'));
        await tester.pumpAndSettle();
        expectPage(tester);
        expect(find.byType(TransferFundsScreen), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(AccountStatementScreen), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(BankingScreen), findsOneWidget);
        expect(await financialRows(), before);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  }

  final workflows = <String, void Function(BuildContext)>{
    'party ledger': (context) {
      PartyLedgerScreen.open(context, party: party);
    },
    'account statement': (context) {
      AccountStatementScreen.open(context, account: account);
    },
    'new party': (context) {
      PartyFormScreen.open(context);
    },
    'make payment': (context) {
      MakePaymentScreen.open(context);
    },
    'receive payment': (context) {
      ReceivePaymentScreen.open(context);
    },
    'transfer funds': (context) {
      TransferFundsScreen.open(context);
    },
    'owner drawing': (context) {
      OwnerDrawingScreen.open(context);
    },
    'general expense': (context) {
      AddGeneralExpenseScreen.open(context);
    },
    'direct expense': (context) {
      AddDirectExpenseScreen.open(
        context,
        dealId: dealId,
        dealNumber: 'D-TEST-000001',
      );
    },
    'freight': (context) {
      PayFreightScreen.open(
        context,
        dealId: dealId,
        dealNumber: 'D-TEST-000001',
      );
    },
    'opening balances': (context) {
      GoLiveWizardScreen.open(context);
    },
    'opening adjustment': (context) {
      OpeningBalanceAdjustmentScreen.open(context);
    },
    'financial reversal': (context) {
      FinancialReversalScreen.open(context);
    },
    'business profile': (context) {
      EditBusinessProfileScreen.open(context, profile);
    },
    'delivery': (context) {
      ConfirmDeliveryScreen.open(context, dealId: dealId);
    },
    'weighment': (context) {
      RecordWeighmentScreen.open(context, preselectedDealId: dealId);
    },
    'shortage review': (context) {
      ShortageReviewScreen.open(context, dealId: dealId, delivery: delivery);
    },
  };
  for (final entry in workflows.entries) {
    testWidgets('${entry.key} opens a normal page and Back posts nothing', (
      tester,
    ) async {
      await mount(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => entry.value(context),
              child: const Text('Open workflow'),
            ),
          ),
        ),
        const Size(1440, 900),
      );
      final before = await financialRows();
      await tester.tap(find.text('Open workflow'));
      await tester.pumpAndSettle();
      expectPage(tester);
      expect(find.byType(DesktopSidebar), findsNothing);
      expect(
        ModalRoute.of(tester.element(find.byType(ErpWorkflowScreen)))!
            .settings
            .name,
        isNotEmpty,
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Open workflow'), findsOneWidget);
      expect(await financialRows(), before);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  testWidgets(
    'locked PIN recovery has Back navigation without protected workspace controls',
    (tester) async {
      await mount(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => ErpWorkflowScreen.open<void>(
                context,
                workspace: false,
                builder: (_) => const PinRecoveryScreen(),
              ),
              child: const Text('Recover'),
            ),
          ),
        ),
        const Size(390, 844),
      );
      await tester.tap(find.text('Recover'));
      await tester.pumpAndSettle();
      expectPage(tester);
      expect(find.byType(DesktopSidebar), findsNothing);
      expect(find.byType(ErpWorkspaceRoute), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Recover'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('expense entry remains scrollable with the phone keyboard open', (
    tester,
  ) async {
    await mount(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => AddGeneralExpenseScreen.open(context),
            child: const Text('Open expense'),
          ),
        ),
      ),
      const Size(390, 844),
    );
    final before = await financialRows();
    await tester.tap(find.text('Open expense'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Post General Expense'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Post General Expense').hitTestable(), findsOneWidget);
    expect(await financialRows(), before);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('workflow routes return typed save results to their caller', (
    tester,
  ) async {
    String? result;
    await mount(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await ErpWorkflowScreen.open<String>(
                context,
                builder: (context) => ErpWorkflowScreen(
                  title: 'Result test',
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop('saved'),
                    child: const Text('Save result'),
                  ),
                ),
              );
            },
            child: const Text('Open result workflow'),
          ),
        ),
      ),
      const Size(1440, 900),
    );
    await tester.tap(find.text('Open result workflow'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save result'));
    await tester.pumpAndSettle();
    expect(result, 'saved');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
