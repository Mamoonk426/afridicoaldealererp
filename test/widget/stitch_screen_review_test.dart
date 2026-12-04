// Run with STITCH_CAPTURE_DIR=/tmp/coal-ui-review flutter test
// test/widget/stitch_screen_review_test.dart to export review screenshots.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:afridicoaldealererp/core/supabase_client/providers/supabase_providers.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/app/shell/erp_workspace_route.dart';
import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Party, DealerProfile;
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/authentication/ui/login_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_setup_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_unlock_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/forgot_password_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/check_email_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/create_new_password_screen.dart';
import 'package:afridicoaldealererp/features/dashboard/ui/dashboard_screen.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deals/ui/deals_screen.dart';
import 'package:afridicoaldealererp/features/deals/ui/pending_sales_screen.dart';
import 'package:afridicoaldealererp/features/deals/ui/deal_detail_screen.dart';
import 'package:afridicoaldealererp/features/purchases/ui/purchase_draft_screen.dart';
import 'package:afridicoaldealererp/features/sales/ui/finalize_sale_screen.dart';
import 'package:afridicoaldealererp/features/dispatches/ui/dispatches_screen.dart';
import 'package:afridicoaldealererp/features/weighbridge/ui/record_weighment_screen.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/parties/ui/parties_screen.dart';
import 'package:afridicoaldealererp/features/parties/ui/party_ledger_screen.dart';
import 'package:afridicoaldealererp/features/parties/ui/party_form_screen.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/ui/account_statement_screen.dart';
import 'package:afridicoaldealererp/features/banking/ui/banking_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/receive_payment_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/make_payment_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/transfer_funds_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/owner_drawing_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/expenses_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_general_expense_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_direct_expense_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/pay_freight_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/reports_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/profitability_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/purchase_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/sales_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/pending_sale_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/party_ledger_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/bank_cash_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/expense_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/ui/dispatch_report_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/settings/ui/settings_screen.dart';
import 'package:afridicoaldealererp/features/settings/ui/edit_business_profile_screen.dart';
import 'package:afridicoaldealererp/features/settings/ui/financial_reversal_screen.dart';
import 'package:afridicoaldealererp/features/backup_restore/ui/backup_restore_screen.dart';
import 'package:afridicoaldealererp/features/sync/ui/data_synchronization_screen.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/ui/trucks_drivers_screen.dart';
import 'package:afridicoaldealererp/features/opening_balances/ui/go_live_wizard_screen.dart';
import 'package:afridicoaldealererp/features/opening_balances/ui/opening_balance_adjustment_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/ui/confirm_delivery_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/ui/shortage_review_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/receipts/ui/receipt_view_screen.dart';
import 'package:afridicoaldealererp/features/receipts/models/receipt_variant.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/inter/Inter-Variable.ttf'));
    await font.load();
    final icons = FontLoader('packages/lucide_icons_flutter/Lucide')
      ..addFont(
        rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
      );
    await icons.load();
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
  });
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
          SupabaseClient('http://127.0.0.1:1', 'visual-review'),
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
      name: 'Review Supplier',
      phone: '03001234567',
      address: 'Review address',
      notes: 'Visual review fixture',
    );
    final customer = await parties.createParty(
      name: 'Review Customer',
      phone: '03007654321',
      address: 'Review address',
      notes: 'Visual review fixture',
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
        purchasedWeight: WeightMt.fromMt(30),
        ratePaisaPerMt: 2000000,
      );
      await service.confirmPurchasePosting(dealId: deal.id);
      if (i == 2) {
        completedId = deal.id;
        await service.finalizeSalePosting(
          dealId: deal.id,
          customerPartyId: customer.id,
          saleDate: BusinessDate.today(),
          soldWeight: WeightMt.fromMt(29),
          ratePaisaPerMt: 2300000,
          mineNo: 'Review mine',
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
    '01_login': () => const LoginScreen(),
    '02_pin_setup': () => const PinSetupScreen(),
    '03_pin_unlock': () => const PinUnlockScreen(),
    '03_pin_recovery': () => const PinRecoveryScreen(),
    '04_forgot_password': () => const ForgotPasswordScreen(),
    '05_check_email': () => const CheckEmailScreen(),
    '06_new_password': () => const CreateNewPasswordScreen(),
    '07_dashboard': () => const DashboardScreen(),
    '08_deals': () => const DealsScreen(),
    '09_purchase': () => const PurchaseDraftScreen(),
    '10_pending_sales': () => const PendingSalesScreen(),
    '11_finalize_sale': () => FinalizeSaleScreen(dealId: pendingId),
    '12_deal_detail': () => DealDetailScreen(dealId: completedId),
    '13_dispatch': () => const DispatchesScreen(),
    '14_weighbridge': () => RecordWeighmentScreen(preselectedDealId: pendingId),
    '15_parties': () => const PartiesScreen(),
    '16_ledger': () => PartyLedgerScreen(party: party),
    '17_bank_cash': () => const BankingScreen(),
    '18_statement': () => AccountStatementScreen(account: account),
    '19_transfer': () => const TransferFundsScreen(),
    '20_receive': () => const ReceivePaymentScreen(),
    '21_pay': () => const MakePaymentScreen(),
    '22_expenses': () => const ExpensesScreen(),
    '23_expense_entry': () => const AddGeneralExpenseScreen(),
    '24_reports': () => const ReportsScreen(),
    '25_profitability': () => const ProfitabilityReportScreen(),
    '26_settings': () => const SettingsScreen(),
    '27_party_form': () => const PartyFormScreen(),
    '28_bank_form': () => const BankingScreen(),
    '29_backup': () => const BackupRestoreScreen(),
    '29_drive_connection': () => const BackupRestoreScreen(),
    '30_sync': () => const DataSynchronizationScreen(),
    '31_preferences': () => EditBusinessProfileScreen(profile: profile),
    '32_purchase_report': () => const PurchaseReportScreen(),
    '33_sales_report': () => const SalesReportScreen(),
    '34_pending_report': () => const PendingSalesReportScreen(),
    '35_party_report': () => const PartyLedgerReportScreen(),
    '36_account_report': () => const BankCashReportScreen(),
    '37_expense_report': () => const ExpenseReportScreen(),
    '38_dispatch_report': () => const DispatchReportScreen(),
    'extra_deal_purchase': () => DealDetailScreen(dealId: completedId),
    'extra_deal_payments': () => DealDetailScreen(dealId: completedId),
    'extra_deal_operations': () => DealDetailScreen(dealId: completedId),
    'extra_deal_audit': () => DealDetailScreen(dealId: completedId),
    'extra_drawings': () => const OwnerDrawingScreen(),
    'extra_direct_expense': () =>
        AddDirectExpenseScreen(dealId: pendingId, dealNumber: 'D-DSK-000001'),
    'extra_freight': () =>
        PayFreightScreen(dealId: pendingId, dealNumber: 'D-DSK-000001'),
    'extra_opening': () => const GoLiveWizardScreen(),
    'extra_opening_adjustment': () => const OpeningBalanceAdjustmentScreen(),
    'extra_reversal': () => const FinancialReversalScreen(),
    'extra_directory': () => const TrucksDriversScreen(),
    'extra_truck_form': () => const TrucksDriversScreen(),
    'extra_driver_form': () => const TrucksDriversScreen(),
    'extra_sync_operation': () => const DataSynchronizationScreen(),
    'extra_delivery': () => ConfirmDeliveryScreen(dealId: pendingId),
    'extra_shortage_review': () =>
        ShortageReviewScreen(dealId: completedId, delivery: delivery),
    'extra_receipt': () => ReceiptViewScreen(
      dealId: completedId,
      initialVariant: ReceiptVariant.saleOnly,
    ),
  };
  for (final size in [
    const Size(1440, 900),
    const Size(1366, 768),
    const Size(800, 1000),
    const Size(390, 844),
  ]) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} at ${size.width.toInt()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final boundaryKey = GlobalKey();
        final number = int.tryParse(entry.key.split('_').first) ?? 40;
        final destination = number <= 7
            ? AppNavDestination.dashboard
            : number <= 12
            ? AppNavDestination.coalDeals
            : number <= 14
            ? AppNavDestination.dispatches
            : number <= 16 || number == 27
            ? AppNavDestination.parties
            : number <= 21 || number == 28
            ? AppNavDestination.bankAndCash
            : number <= 23
            ? AppNavDestination.expenses
            : number == 26 || number >= 29 && number <= 31
            ? AppNavDestination.settings
            : AppNavDestination.reports;
        container.read(navigationProvider.notifier).select(destination);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: RepaintBoundary(
              key: boundaryKey,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light,
                home: number <= 6
                    ? entry.value()
                    : ErpWorkspaceRoute(
                        surface: const {
                          7,
                          8,
                          10,
                          13,
                          15,
                          17,
                          22,
                          24,
                          26,
                        }.contains(number),
                        child: entry.value(),
                      ),
              ),
            ),
          ),
        );
        // Bounded pumping also covers screens with live sync/progress indicators.
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        if (entry.key == '28_bank_form') {
          await tester.tap(find.text('Add Bank Account'));
          await tester.pumpAndSettle();
        }
        final openControl = switch (entry.key) {
          '29_drive_connection' when BackupRestoreScreen.enableGoogleDriveOAuth =>
            find.byKey(
              const ValueKey('connect_gdrive_button'),
            ),
          'extra_truck_form' => find.text('Add Truck').first,
          'extra_driver_form' => find.text('Add Driver').first,
          'extra_sync_operation' => find.byTooltip('View change details').first,
          _ => null,
        };
        if (openControl != null) {
          await tester.ensureVisible(openControl);
          await tester.tap(openControl);
          await tester.pumpAndSettle();
        }
        final tab = switch (entry.key) {
          'extra_deal_purchase' => 'Buy & Sell',
          'extra_deal_payments' => 'Payments',
          'extra_deal_operations' => 'Transport',
          _ => null,
        };
        if (tab != null) {
          final tabFinder = find.widgetWithText(Tab, tab);
          expect(tabFinder, findsOneWidget);
          await tester.ensureVisible(tabFinder);
          await tester.tap(tabFinder);
          await tester.pumpAndSettle();
        }
        if (entry.key == 'extra_deal_audit') {
          final menu = find.byTooltip('More options');
          expect(menu, findsOneWidget);
          await tester.tap(menu);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Deal History'));
          await tester.pumpAndSettle();
          expect(find.text('Record Details'), findsOneWidget);
        }
        // Exercise content below the first viewport, including stacked previews.
        for (final scroll
            in tester
                .stateList<ScrollableState>(find.byType(Scrollable))
                .toList()) {
          if (scroll.mounted &&
              axisDirectionToAxis(scroll.axisDirection) == Axis.vertical &&
              scroll.position.hasContentDimensions &&
              scroll.position.maxScrollExtent > 0) {
            scroll.position.jumpTo(scroll.position.maxScrollExtent);
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: '${entry.key} scrolled content',
            );
            if (scroll.mounted) scroll.position.jumpTo(0);
            await tester.pump();
          }
        }
        expect(tester.takeException(), isNull, reason: entry.key);
        final captureDir = Platform.environment['STITCH_CAPTURE_DIR'];
        if (captureDir != null) {
          final boundary =
              boundaryKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final screenshot = await boundary.toImage(pixelRatio: 1);
            final bytes = await screenshot.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final dir = Directory('$captureDir/${size.width.toInt()}');
            await dir.create(recursive: true);
            await File('${dir.path}/${entry.key}.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            screenshot.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
    }
  }
}
