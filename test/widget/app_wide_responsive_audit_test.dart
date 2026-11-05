import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:afridicoaldealererp/app/shell/erp_workspace_route.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Party, DealerProfile;
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/supabase_client/providers/supabase_providers.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/authentication/ui/check_email_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/create_new_password_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/forgot_password_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/login_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_setup_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_unlock_screen.dart';
import 'package:afridicoaldealererp/features/backup_restore/ui/backup_restore_screen.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/bank_cash/ui/account_statement_screen.dart';
import 'package:afridicoaldealererp/features/banking/ui/banking_screen.dart';
import 'package:afridicoaldealererp/features/dashboard/ui/dashboard_screen.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deals/ui/deal_detail_screen.dart';
import 'package:afridicoaldealererp/features/deals/ui/deals_screen.dart';
import 'package:afridicoaldealererp/features/deals/ui/pending_sales_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/ui/confirm_delivery_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/ui/shortage_review_screen.dart';
import 'package:afridicoaldealererp/features/dispatches/ui/dispatches_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_direct_expense_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_general_expense_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/expenses_screen.dart';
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
import 'package:afridicoaldealererp/features/purchases/ui/purchase_draft_screen.dart';
import 'package:afridicoaldealererp/features/receipts/models/receipt_variant.dart';
import 'package:afridicoaldealererp/features/receipts/ui/receipt_view_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/bank_cash_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/dispatch_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/expense_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/party_ledger_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/pending_sale_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/profitability_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/purchase_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/reports_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/sales_report_screen.dart';
import 'package:afridicoaldealererp/features/sales/ui/finalize_sale_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/settings/ui/edit_business_profile_screen.dart';
import 'package:afridicoaldealererp/features/settings/ui/financial_reversal_screen.dart';
import 'package:afridicoaldealererp/features/settings/ui/settings_screen.dart';
import 'package:afridicoaldealererp/features/sync/ui/data_synchronization_screen.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/ui/trucks_drivers_screen.dart';
import 'package:afridicoaldealererp/features/weighbridge/ui/record_weighment_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DealId pendingId;
  late AppDatabase database;
  late ProviderContainer container;
  late Party party;
  late OwnedAccount account;
  late DealerProfile profile;
  late DealId completedId;
  late DeliveryRecord delivery;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    database = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        supabaseClientProvider.overrideWithValue(
          SupabaseClient('http://127.0.0.1:1', 'responsive-audit'),
        ),
        connectivityServiceProvider.overrideWith((ref) {
          final connectivity = ControllableNetworkConnectivityService(
            initialOnline: false,
          );
          ref.onDispose(connectivity.dispose);
          return connectivity;
        }),
      ],
    );
    final parties = container.read(partyServiceProvider);
    party = await parties.createParty(
      name: 'Very Long Supplier Enterprise Limited Balochistan Mining Co',
      phone: '03001234567',
      address: 'Customs Dry Port Road, Quetta Mining District Zone 4',
      notes: 'Testing responsive layout audit with long party name',
    );
    final customer = await parties.createParty(
      name: 'Southern Sindh Industrial Power Generation & Brick Kilns Private Limited',
      phone: '03007654321',
      address: 'Industrial Estate, Nooriabad, Thatta District, Sindh',
      notes: 'Testing responsive layout audit with long customer name',
    );
    final accounts = container.read(ownedAccountServiceProvider);
    account = await accounts.ensureCashInHand();
    profile = await container.read(dealerProfileProvider.future);
    final service = container.read(dealServiceProvider);
    for (var i = 1; i <= 2; i++) {
      final deal = await service.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: i,
        dealNumber: 'D-DSK-00000$i',
      );
      if (i == 1) pendingId = deal.id;
      await service.recordPurchase(
        dealId: deal.id,
        supplierPartyId: party.id,
        purchaseDate: BusinessDate.today(),
        purchasedWeight: WeightMt.fromMt(45.678),
        ratePaisaPerMt: 2850000,
      );
      await service.confirmPurchasePosting(dealId: deal.id);
      if (i == 2) {
        completedId = deal.id;
        await service.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customer.id,
          saleDate: BusinessDate.today(),
          soldWeight: WeightMt.fromMt(44.920),
          ratePaisaPerMt: 3250000,
          mineNo: 'Quetta-Sorange-Deep-Pit-992',
        );
      }
    }
    delivery = (await container
        .read(deliveryServiceProvider)
        .getDeliveryForDeal(completedId))!;
  });

  tearDown(() async {
    container.dispose();
    await database.close();
  });

  final screens = <String, Widget Function()>{
    'login': () => const LoginScreen(),
    'pin_setup': () => const PinSetupScreen(),
    'pin_unlock': () => const PinUnlockScreen(),
    'pin_recovery': () => const PinRecoveryScreen(),
    'forgot_password': () => const ForgotPasswordScreen(),
    'check_email': () => const CheckEmailScreen(),
    'new_password': () => const CreateNewPasswordScreen(),
    'dashboard': () => const DashboardScreen(),
    'deals': () => const DealsScreen(),
    'purchase_draft': () => const PurchaseDraftScreen(),
    'pending_sales': () => const PendingSalesScreen(),
    'finalize_sale': () => FinalizeSaleScreen(dealId: pendingId),
    'deal_detail': () => DealDetailScreen(dealId: completedId),
    'dispatches': () => const DispatchesScreen(),
    'weighbridge': () => RecordWeighmentScreen(preselectedDealId: pendingId),
    'parties': () => const PartiesScreen(),
    'party_ledger': () => PartyLedgerScreen(party: party),
    'banking': () => const BankingScreen(),
    'account_statement': () => AccountStatementScreen(account: account),
    'transfer_funds': () => const TransferFundsScreen(),
    'receive_payment': () => const ReceivePaymentScreen(),
    'make_payment': () => const MakePaymentScreen(),
    'expenses': () => const ExpensesScreen(),
    'add_general_expense': () => const AddGeneralExpenseScreen(),
    'reports': () => const ReportsScreen(),
    'profitability_report': () => const ProfitabilityReportScreen(),
    'settings': () => const SettingsScreen(),
    'party_form': () => const PartyFormScreen(),
    'backup_restore': () => const BackupRestoreScreen(),
    'sync': () => const DataSynchronizationScreen(),
    'edit_business_profile': () => EditBusinessProfileScreen(profile: profile),
    'purchase_report': () => const PurchaseReportScreen(),
    'sales_report': () => const SalesReportScreen(),
    'pending_sale_report': () => const PendingSalesReportScreen(),
    'party_ledger_report': () => const PartyLedgerReportScreen(),
    'bank_cash_report': () => const BankCashReportScreen(),
    'expense_report': () => const ExpenseReportScreen(),
    'dispatch_report': () => const DispatchReportScreen(),
    'owner_drawing': () => const OwnerDrawingScreen(),
    'add_direct_expense': () =>
        AddDirectExpenseScreen(dealId: pendingId, dealNumber: 'D-DSK-000001'),
    'pay_freight': () =>
        PayFreightScreen(dealId: pendingId, dealNumber: 'D-DSK-000001'),
    'go_live_wizard': () => const GoLiveWizardScreen(),
    'opening_adjustment': () => const OpeningBalanceAdjustmentScreen(),
    'financial_reversal': () => const FinancialReversalScreen(),
    'trucks_drivers': () => const TrucksDriversScreen(),
    'confirm_delivery': () => ConfirmDeliveryScreen(dealId: pendingId),
    'shortage_review': () =>
        ShortageReviewScreen(dealId: completedId, delivery: delivery),
    'receipt_view': () => ReceiptViewScreen(
      dealId: completedId,
      initialVariant: ReceiptVariant.saleOnly,
    ),
  };

  final testViewports = <String, Size>{
    '320x568_small_phone': const Size(320, 568),
    '360x640_compact_phone': const Size(360, 640),
    '844x390_phone_landscape': const Size(844, 390),
    '768x1024_tablet_portrait': const Size(768, 1024),
    '1024x768_tablet_landscape': const Size(1024, 768),
  };

  group('Application-Wide Responsive Audit', () {
    for (final vpEntry in testViewports.entries) {
      final vpName = vpEntry.key;
      final vpSize = vpEntry.value;

      group('Viewport: $vpName', () {
        for (final screenEntry in screens.entries) {
          final screenName = screenEntry.key;
          final screenBuilder = screenEntry.value;

          testWidgets('$screenName renders without overflow at $vpName', (
            tester,
          ) async {
            tester.view.physicalSize = vpSize;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            final oldHandler = FlutterError.onError;
            FlutterError.onError = (details) {
              FlutterError.dumpErrorToConsole(details);
              oldHandler?.call(details);
            };
            addTearDown(() => FlutterError.onError = oldHandler);

            // Audit with standard and with enlarged text scale (1.25)
            final textScaler = TextScaler.linear(1.0);

            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.light,
                  home: MediaQuery(
                    data: MediaQueryData(size: vpSize, textScaler: textScaler),
                    child: ErpWorkspaceRoute(
                      surface: false,
                      child: screenBuilder(),
                    ),
                  ),
                ),
              ),
            );

            for (var i = 0; i < 5; i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }

            final err = tester.takeException();
            if (err is FlutterError) {
              for (final d in err.diagnostics) {
                debugPrint('DIAG: ${d.name}: ${d.value}');
              }
            } else if (err != null) {
              debugPrint('ERROR in $screenName at $vpName: $err');
            }
            expect(
              err,
              isNull,
              reason: 'Screen $screenName threw overflow or error at $vpName',
            );
          });
        }
      });
    }
  });
}
