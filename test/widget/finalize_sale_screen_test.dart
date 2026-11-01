import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Deal, Party;
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/sales/ui/finalize_sale_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late UuidService uuidService;
  late DealService dealService;

  final supplierParty = Party(
    id: PartyId('11111111-1111-4111-8111-111111111111'),
    dealerId: 'dealer-1',
    name: 'Balochistan Mines Corp',
    normalizedName: 'balochistan mines corp',
    isSupplier: true,
    isCustomer: false,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final customerParty = Party(
    id: PartyId('22222222-2222-4222-8222-222222222222'),
    dealerId: 'dealer-1',
    name: 'Lucky Cement Industries',
    normalizedName: 'lucky cement industries',
    isSupplier: false,
    isCustomer: true,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final ownedAccount = OwnedAccount(
    id: AccountId('55555555-5555-4555-8555-555555555555'),
    dealerId: 'dealer-1',
    type: OwnedAccountType.bank,
    label: 'Meezan Bank - Main Operations',
    bankName: 'Meezan Bank',
    isSystemCash: false,
    createdAt: DateTime.now(),
  );

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    uuidService = const UuidService();
    dealService = DealService(database: db, uuidService: uuidService);

    // Seed master parties & account
    final now = DateTime.now();
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: supplierParty.id.value,
            dealerId: supplierParty.dealerId,
            name: supplierParty.name,
            normalizedName: supplierParty.normalizedName,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: customerParty.id.value,
            dealerId: customerParty.dealerId,
            name: customerParty.name,
            normalizedName: customerParty.normalizedName,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: ownedAccount.id.value,
            dealerId: ownedAccount.dealerId,
            accountType: 'BANK',
            accountLabel: ownedAccount.label,
            bankName: Value(ownedAccount.bankName),
            createdAt: now,
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  Widget createWidget({required DealId dealId, List<Party>? parties}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        uuidServiceProvider.overrideWithValue(uuidService),
        dealServiceProvider.overrideWithValue(dealService),
        partiesStreamProvider.overrideWith(
          (ref) => Stream.value(parties ?? [supplierParty, customerParty]),
        ),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([ownedAccount]),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: FinalizeSaleScreen(dealId: dealId),
      ),
    );
  }

  group('FinalizeSaleScreen Widget Tests (CT-036)', () {
    testWidgets(
      'supplier is disabled as customer even when registered for both roles',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 1,
          dealNumber: 'D-DSK-000001',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierParty.id,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(30),
          ratePaisaPerMt: 3000000,
          isDraft: false,
        );
        await dealService.transitionDealStatus(deal.id, DealStatus.pendingSale);
        await tester.pumpWidget(
          createWidget(
            dealId: deal.id,
            parties: [supplierParty.copyWith(isCustomer: true), customerParty],
          ),
        );
        await tester.pumpAndSettle();
        final dropdown = tester.widget<DropdownButtonFormField<String>>(
          find.byType(DropdownButtonFormField<String>).first,
        );
        // The rendered menu uses disabled items, rather than relying on role flags.
        final button = tester.widget<DropdownButton<String>>(
          find.byType(DropdownButton<String>).first,
        );
        expect(
          button.items!
              .singleWhere((item) => item.value == supplierParty.id.value)
              .enabled,
          isFalse,
        );
        expect(
          button.items!
              .singleWhere((item) => item.value == customerParty.id.value)
              .enabled,
          isTrue,
        );
        expect(
          dropdown.validator!(supplierParty.id.value),
          'Customer and supplier must be different parties for this deal.',
        );
        expect(
          find.text('Select a party different from this deal’s supplier.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders reference purchase card and verifies sold weight starts completely empty (DL-06)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        // Pre-seed deal with committed purchase
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 1,
          dealNumber: 'D-DSK-000001',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierParty.id,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(40.5),
          ratePaisaPerMt: 3500000,
          mineName: 'Pit 7 Chamalang',
          isDraft: false,
        );
        await dealService.transitionDealStatus(deal.id, DealStatus.pendingSale);

        await tester.pumpWidget(createWidget(dealId: deal.id));
        await tester.pumpAndSettle();

        // Verify Reference Card
        expect(find.text('Committed Purchase: D-DSK-000001'), findsOneWidget);
        expect(
          find.text('40.500 MT'),
          findsOneWidget,
        ); // Read-only purchased weight
        expect(find.text('35000 PKR/MT'), findsOneWidget);
        expect(find.text('Rs 1,417,500.00'), findsOneWidget);
        expect(
          find.textContaining('Enter the actual delivered and billable weight'),
          findsOneWidget,
        );

        // CRITICAL CT-036 INVARIANT: Sold weight input MUST start completely empty!
        final soldWeightFinder = find.widgetWithText(
          TextFormField,
          'Delivered weight (MT) *',
        );
        expect(soldWeightFinder, findsOneWidget);
        final soldWeightWidget = tester.widget<TextFormField>(soldWeightFinder);
        expect(soldWeightWidget.controller?.text, isEmpty);
      },
    );

    testWidgets('validates required fields before allowing submission', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierParty.id,
        purchaseDate: BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(40.5),
        ratePaisaPerMt: 3500000,
        isDraft: false,
      );
      await dealService.transitionDealStatus(deal.id, DealStatus.pendingSale);

      await tester.pumpWidget(createWidget(dealId: deal.id));
      await tester.pumpAndSettle();

      // Tap Confirm without entering data
      await tester.ensureVisible(find.text('Confirm & Finalize Sale'));
      await tester.tap(find.text('Confirm & Finalize Sale'));
      await tester.pumpAndSettle();

      // Form validation errors displayed
      expect(find.text('Please select a customer'), findsOneWidget);
      expect(find.text('Mine No. is required.'), findsOneWidget);
      expect(find.text('Sold weight is required.'), findsOneWidget);
      expect(find.text('Sale rate is required.'), findsOneWidget);
    });

    testWidgets(
      'dynamic preview computes sale total and shortage, and manual confirmation commits sale and posts revenue & COGS (CT-037)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 1,
          dealNumber: 'D-DSK-000001',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierParty.id,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(40.5),
          ratePaisaPerMt: 3500000,
          mineName: 'Pit 7 Chamalang',
          isDraft: true,
        );
        await dealService.confirmPurchasePosting(dealId: deal.id);

        await tester.pumpWidget(createWidget(dealId: deal.id));
        await tester.pumpAndSettle();

        // 1. Select Customer
        await tester.tap(
          find.widgetWithText(DropdownButtonFormField<String>, 'Customer *'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lucky Cement Industries').last);
        await tester.pumpAndSettle();

        // 2. Enter Mine No.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Mine No. *'),
          'Pit 4 Chamalang',
        );

        // 3. Enter Sold Weight (40.20 MT - demonstrating actual delivery shortage)
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Delivered weight (MT) *'),
          '40.20',
        );

        // 4. Enter Sale Rate (42,000 PKR/MT)
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Sale rate (PKR/MT) *'),
          '42000',
        );
        await tester.pump();

        // Live Calculation Preview appears (40.20 * 42,000 = 1,688,400.00)
        expect(find.text('Estimated Billable Sale Total:'), findsOneWidget);
        expect(find.text('Rs 1,688,400.00'), findsOneWidget);
        expect(find.text('Shortage: -0.300 MT (-300 kg)'), findsOneWidget);

        // 5. Tap Confirm & Finalize Sale
        await tester.ensureVisible(find.text('Confirm & Finalize Sale'));
        await tester.tap(find.text('Confirm & Finalize Sale'));
        await tester.pumpAndSettle();

        // Manual Confirmation Modal pops up (CT-036)
        expect(
          find.text('Confirm Sale Finalization (D-DSK-000001)'),
          findsOneWidget,
        );
        expect(find.text('Lucky Cement Industries'), findsWidgets);
        expect(find.text('40.200 MT'), findsOneWidget);
        expect(find.text('Rs 1,688,400.00'), findsWidgets);
        expect(find.text('Shortage: -0.300 MT (-300 kg)'), findsWidgets);

        // 6. Confirm in modal
        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Confirm Finalization'),
        );
        await tester.pump();
        await tester.pumpAndSettle();

        // Verify Sale record saved in SQLite
        final sales = await db.select(db.sales).get();
        expect(sales.length, equals(1));
        expect(sales.first.dealId, equals(deal.id.value));
        expect(sales.first.customerPartyId, equals(customerParty.id.value));
        expect(sales.first.soldWeightKg, equals(40200));
        expect(sales.first.ratePaisaPerMt, equals(4200000));
        expect(sales.first.totalAmountPaisa, equals(168840000));
        expect(sales.first.mineNo, equals('Pit 4 Chamalang'));
        expect(sales.first.status, equals('finalized'));

        // Invariant check (CT-037): Sale posted double-entry journal with receivable, revenue, COGS, and lot relief
        final journalEntries = await db.select(db.journalEntries).get();
        expect(
          journalEntries.length,
          equals(3),
        ); // purchase, sale, and shortage reclassification

        final journalLines = await db.select(db.journalLines).get();
        expect(
          journalLines.length,
          equals(8),
        ); // 2 purchase + 4 sale + 2 shortage lines

        // Verify deal status transitioned to completed
        final updatedDeal = await dealService.getDealById(deal.id);
        expect(updatedDeal?.status, equals(DealStatus.completed));
        expect(updatedDeal?.closedAt, isNotNull);

        // Verify virtual inventory lot released
        final lots = await db.select(db.virtualInventoryLots).get();
        expect(lots.length, equals(1));
        expect(lots.first.isReleased, isTrue);
        expect(lots.first.cogsAmountPaisa, equals(141750000));
      },
    );

    testWidgets(
      'records immediate receipt during sale finalization and marks deal Paid (CT-038)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        // Pre-seed deal with committed purchase
        final deal = await dealService.createDraftDeal(
          devicePrefix: 'DSK',
          localSequence: 2,
          dealNumber: 'D-DSK-000002',
        );
        await dealService.recordPurchase(
          dealId: deal.id,
          supplierPartyId: supplierParty.id,
          purchaseDate: BusinessDate(2026, 10, 25),
          purchasedWeight: WeightMt.fromMt(40.0),
          ratePaisaPerMt: 2500000,
          mineName: 'Pit 2 Chamalang',
          isDraft: true,
        );
        await dealService.confirmPurchasePosting(dealId: deal.id);

        await tester.pumpWidget(createWidget(dealId: deal.id));
        await tester.pumpAndSettle();

        // Fill in customer
        await tester.tap(find.byType(DropdownButtonFormField<String>).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lucky Cement Industries').last);
        await tester.pumpAndSettle();

        // Mine No.
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Mine No. *'),
          'Pit 9 Chamalang',
        );

        // Sold Weight & Rate
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Delivered weight (MT) *'),
          '40.0',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Sale rate (PKR/MT) *'),
          '35000',
        );
        await tester.pumpAndSettle();

        // Verify immediate receipt switch is rendered and scroll into view
        final switchFinder = find.text('Record Immediate Receipt');
        await tester.ensureVisible(switchFinder);
        await tester.pumpAndSettle();
        expect(switchFinder, findsOneWidget);

        // Toggle immediate receipt ON
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        // Verify receipt UI components are visible
        expect(find.text('Receiving Bank/Cash Account *'), findsOneWidget);
        expect(find.text('Receipt Amount (PKR) *'), findsOneWidget);
        expect(find.text('Fill Full Total'), findsOneWidget);

        // Tap 'Fill Full Total'
        final fillTotalFinder = find.text('Fill Full Total');
        await tester.ensureVisible(fillTotalFinder);
        await tester.pumpAndSettle();
        await tester.tap(fillTotalFinder);
        await tester.pumpAndSettle();

        // Submit form
        final submitFinder = find.widgetWithText(
          ElevatedButton,
          'Confirm & Finalize Sale',
        );
        await tester.ensureVisible(submitFinder);
        await tester.pumpAndSettle();
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        // Confirmation dialog shows Paid in Full
        expect(find.textContaining('Paid in Full'), findsOneWidget);
        expect(find.text('Meezan Bank - Main Operations'), findsOneWidget);

        // Confirm in modal
        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Confirm Finalization'),
        );
        await tester.pump();
        await tester.pumpAndSettle();

        // Verify Sale in SQLite has paymentStatus 'paid'
        final sales = await db.select(db.sales).get();
        final sale = sales.firstWhere((s) => s.dealId == deal.id.value);
        expect(sale.status, equals('finalized'));
        expect(sale.paymentStatus, equals('paid'));

        // Verify Payment Voucher in SQLite
        final vouchers = await (db.select(
          db.paymentVouchers,
        )..where((v) => v.dealId.equals(deal.id.value))).get();
        expect(vouchers.length, equals(1));
        expect(vouchers.first.voucherType, equals('party_receipt_received'));
        expect(vouchers.first.amountPaisa, equals(140000000));
      },
    );
  });
}
