import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Party, DealerProfile;
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/opening_balances/providers/opening_balance_providers.dart';
import 'package:afridicoaldealererp/features/opening_balances/ui/go_live_wizard_dialog.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/settings/ui/settings_screen.dart';

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._initial);
  final DealerProfile _initial;

  @override
  Future<DealerProfile> build() async => _initial;
}

class FakeOpeningBalanceService extends OpeningBalanceService {
  FakeOpeningBalanceService(AppDatabase db) : super(db: db);

  OpeningBalanceSetup? lastSetup;
  BusinessDate? currentGoLiveDate;

  @override
  Future<bool> isGoLiveConfigured() async => currentGoLiveDate != null;

  @override
  Future<BusinessDate?> getGoLiveDate() async => currentGoLiveDate;

  @override
  Future<OpeningBalanceSummary> postOpeningBalances(
    OpeningBalanceSetup setup,
  ) async {
    lastSetup = setup;
    currentGoLiveDate = setup.goLiveDate;
    return OpeningBalanceSummary(
      goLiveDate: setup.goLiveDate,
      accountsCount: setup.accountBalances.length,
      totalAccountFunds: setup.totalAccountFunds,
      partiesCount: setup.partyBalances.length,
      totalReceivables: setup.totalReceivables,
      totalPayables: setup.totalPayables,
      inventoryLotsCount: setup.inventoryLots.length,
      totalInventoryValuation: setup.totalInventoryValuation,
      netOpeningEquity: setup.netOpeningEquity,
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

  final sampleProfile = DealerProfile(
    id: 'dealer-1',
    businessName: 'Afridi Coal Traders',
    currency: 'PKR',
    weightUnit: 'MT',
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );

  Widget createWidget({required FakeOpeningBalanceService fakeService}) {
    return ProviderScope(
      overrides: [
        openingBalanceServiceProvider.overrideWithValue(fakeService),
        goLiveDateProvider.overrideWith((ref) => fakeService.getGoLiveDate()),
        isGoLiveConfiguredProvider.overrideWith(
          (ref) => fakeService.isGoLiveConfigured(),
        ),
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(sampleProfile),
        ),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([sampleAccount]),
        ),
        partiesStreamProvider.overrideWith(
          (ref) => Stream.value([sampleParty]),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: SettingsScreen()),
      ),
    );
  }

  testWidgets('SettingsScreen displays unconfigured card and launches wizard', (
    tester,
  ) async {
    final fakeService = FakeOpeningBalanceService(AppDatabase());

    await tester.pumpWidget(createWidget(fakeService: fakeService));
    await tester.pumpAndSettle();

    expect(find.text('Go-Live & Opening Balances'), findsOneWidget);
    expect(find.text('Opening Balances Not Configured'), findsOneWidget);
    expect(find.text('Setup Opening Balances'), findsOneWidget);

    // Scroll and tap to launch wizard
    await tester.scrollUntilVisible(find.text('Setup Opening Balances'), 300);
    await tester.tap(find.text('Setup Opening Balances'));
    await tester.pumpAndSettle();

    expect(find.byType(GoLiveWizardDialog), findsOneWidget);
    expect(find.text('Go-Live Opening-Balance Wizard'), findsOneWidget);
    expect(
      find.text('Step 1: Set Go-Live Accounting Cutoff Date'),
      findsOneWidget,
    );
  });

  testWidgets(
    'GoLiveWizardDialog steps through dates, accounts, parties, and establishes balances',
    (tester) async {
      final fakeService = FakeOpeningBalanceService(AppDatabase());

      await tester.pumpWidget(createWidget(fakeService: fakeService));
      await tester.pumpAndSettle();

      // Scroll and open wizard
      await tester.scrollUntilVisible(find.text('Setup Opening Balances'), 300);
      await tester.tap(find.text('Setup Opening Balances'));
      await tester.pumpAndSettle();

      // Step 1: Click Next to go to Bank & Cash
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(
        find.text('Step 2: Bank & Cash Starting Balances'),
        findsOneWidget,
      );
      expect(find.text('Main Office Cash Drawer'), findsOneWidget);

      // Enter starting cash: Rs 150,000
      await tester.enterText(find.byType(TextFormField).first, '150000');
      await tester.pumpAndSettle();

      // Click Next to go to Parties
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(
        find.text('Step 3: Supplier & Customer Signed Balances'),
        findsOneWidget,
      );
      expect(find.text('Lucky Cement Industries'), findsOneWidget);

      // Enter starting receivable: Rs 200,000
      await tester.enterText(find.byType(TextFormField).first, '200000');
      await tester.pumpAndSettle();

      // Click Next to go to Inventory
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Step 4: Legacy Unsold Coal Inventory'), findsOneWidget);

      // Click Next to go to Review
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(
        find.text('Step 5: Review Opening Trial Balance & Equity'),
        findsOneWidget,
      );
      expect(find.text('Cash & Bank Starting Funds (Asset):'), findsOneWidget);
      expect(find.text('Customer Receivables (Asset):'), findsOneWidget);

      // Tap "Establish Go-Live Balances"
      await tester.tap(find.text('Establish Go-Live Balances'));
      await tester.pumpAndSettle();

      // Wizard should close and service should receive setup
      expect(find.byType(GoLiveWizardDialog), findsNothing);
      expect(fakeService.lastSetup, isNotNull);
      expect(
        fakeService.lastSetup!.totalAccountFunds,
        PkrAmount.fromRupees(150000),
      );
      expect(
        fakeService.lastSetup!.totalReceivables,
        PkrAmount.fromRupees(200000),
      );
      expect(
        fakeService.lastSetup!.netOpeningEquity,
        PkrAmount.fromRupees(350000),
      );
    },
  );

  testWidgets(
    'SettingsScreen shows LOCKED badge when go-live is already established',
    (tester) async {
      final fakeService = FakeOpeningBalanceService(AppDatabase());
      fakeService.currentGoLiveDate = const BusinessDate(2026, 10, 1);

      await tester.pumpWidget(createWidget(fakeService: fakeService));
      await tester.pumpAndSettle();

      expect(find.text('Go-Live & Opening Balances'), findsOneWidget);
      expect(find.textContaining('Go-Live Cutoff Established'), findsOneWidget);
      expect(find.text('LOCKED'), findsOneWidget);
      expect(find.text('Setup Opening Balances'), findsNothing);
    },
  );
}
