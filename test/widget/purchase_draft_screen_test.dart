import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Party, Truck, Driver;
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_direct_expense_screen.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';
import 'package:afridicoaldealererp/features/purchases/ui/purchase_draft_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late UuidService uuidService;
  late DeviceEnrollmentService deviceService;
  late DealService dealService;

  final supplierParty = Party(
    id: PartyId('11111111-1111-4111-8111-111111111111'),
    dealerId: '00000000-0000-0000-0000-000000000001',
    name: 'Balochistan Mines Ltd',
    normalizedName: 'balochistan mines ltd',
    isSupplier: true,
    isCustomer: false,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final customerParty = Party(
    id: PartyId('22222222-2222-4222-8222-222222222222'),
    dealerId: '00000000-0000-0000-0000-000000000001',
    name: 'Coal Customer',
    normalizedName: 'coal customer',
    isSupplier: false,
    isCustomer: true,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final testTruck = Truck(
    id: TruckId('33333333-3333-4333-8333-333333333333'),
    plateNumber: 'TK-9988',
    createdAt: DateTime.now(),
  );

  final testDriver = Driver(
    id: DriverId('44444444-4444-4444-8444-444444444444'),
    name: 'Ahmed Khan',
    createdAt: DateTime.now(),
  );

  final expenseAccountId = AccountId('55555555-5555-4555-8555-555555555555');

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    uuidService = const UuidService();
    deviceService = DeviceEnrollmentService(
      database: db,
      uuidService: uuidService,
      defaultPlatform: DevicePlatform.desktop,
    );
    dealService = DealService(
      database: db,
      uuidService: uuidService,
      deviceEnrollmentService: deviceService,
    );

    // Seed master data
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: supplierParty.id.value,
            dealerId: supplierParty.dealerId,
            name: supplierParty.name,
            normalizedName: supplierParty.normalizedName,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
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
            isSupplier: const Value(false),
            isCustomer: const Value(true),
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
    await db
        .into(db.trucks)
        .insert(
          TrucksCompanion.insert(
            id: testTruck.id.value,
            plateNumber: testTruck.plateNumber,
            createdAt: DateTime.now(),
          ),
        );
    await db
        .into(db.drivers)
        .insert(
          DriversCompanion.insert(
            id: testDriver.id.value,
            name: testDriver.name,
            createdAt: DateTime.now(),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  Widget createWidget({DealId? dealId}) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        uuidServiceProvider.overrideWithValue(uuidService),
        deviceEnrollmentServiceProvider.overrideWithValue(deviceService),
        dealServiceProvider.overrideWithValue(dealService),
        partiesStreamProvider.overrideWith(
          (ref) => Stream.value([supplierParty, customerParty]),
        ),
        trucksStreamProvider.overrideWith((ref) => Stream.value([testTruck])),
        driversStreamProvider.overrideWith((ref) => Stream.value([testDriver])),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([
            OwnedAccount(
              id: expenseAccountId,
              dealerId: supplierParty.dealerId,
              type: OwnedAccountType.bank,
              label: 'Purchase Bank',
              isSystemCash: false,
              createdAt: DateTime.now(),
            ),
          ]),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: PurchaseDraftScreen(dealId: dealId)),
      ),
    );
  }

  group('PurchaseDraftScreen Widget Tests (CT-031)', () {
    testWidgets(
      'saves sale in draft and finalizes it directly from purchase entry',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });
        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(DropdownButtonFormField<String>, 'Supplier *'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Balochistan Mines Ltd').last);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Purchased weight (MT) *'),
          '10',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Purchase rate (PKR/MT) *'),
          '10000',
        );
        await tester.ensureVisible(find.text('Add customer sale details'));
        await tester.tap(find.text('Add customer sale details'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(DropdownButtonFormField<String>, 'Customer *'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Coal Customer').last);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Sale Mine No. *'),
          'Mine 7',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Delivered weight (MT) *'),
          '9',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Sale rate (PKR/MT) *'),
          '15000',
        );
        await tester.ensureVisible(find.text('Save Draft'));
        await tester.tap(find.text('Save Draft'));
        await tester.pumpAndSettle();
        final deal = (await db.select(db.deals).get()).single;
        expect(deal.status, 'draft');
        expect((await db.select(db.sales).get()).single.status, 'draft');
        expect(await db.select(db.journalEntries).get(), isEmpty);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(createWidget(dealId: DealId(deal.id)));
        await tester.pumpAndSettle();
        expect(find.text('Mine 7'), findsOneWidget);
        await tester.ensureVisible(
          find.text('Confirm Purchase & Finalize Sale'),
        );
        await tester.tap(find.text('Confirm Purchase & Finalize Sale'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Confirm & Finalize').last,
        );
        await tester.pumpAndSettle();
        expect((await db.select(db.deals).get()).single.status, 'completed');
        expect((await db.select(db.sales).get()).single.status, 'finalized');
        expect((await db.select(db.journalEntries).get()).length, 3);
      },
    );

    testWidgets('purchase expense entry fits a phone screen', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });
      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add Expense'));
      await tester.tap(find.text('Add Expense'));
      await tester.pumpAndSettle();
      final expenseScreen = find.byType(AddDirectExpenseScreen);
      expect(expenseScreen, findsOneWidget);
      expect(
        tester.widget<AddDirectExpenseScreen>(expenseScreen).stageForPurchase,
        isTrue,
      );
      expect(find.textContaining('Add Direct Landed Cost'), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    });
    testWidgets(
      'stages a paid expense in the purchase form and saves it with the draft',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });

        await db
            .into(db.bankAccounts)
            .insert(
              BankAccountsCompanion.insert(
                id: expenseAccountId.value,
                dealerId: supplierParty.dealerId,
                accountType: 'BANK',
                accountLabel: 'Purchase Bank',
                createdAt: DateTime.now(),
              ),
            );
        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(DropdownButtonFormField<String>, 'Supplier *'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Balochistan Mines Ltd').last);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Purchased weight (MT) *'),
          '20',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Purchase rate (PKR/MT) *'),
          '30000',
        );
        await tester.ensureVisible(find.text('Add Expense'));
        await tester.tap(find.text('Add Expense'));
        await tester.pumpAndSettle();

        final expenseScreen = find.byType(AddDirectExpenseScreen);

        expect(expenseScreen, findsOneWidget);

        expect(

          tester.widget<AddDirectExpenseScreen>(expenseScreen).stageForPurchase,

          isTrue,

        );

        expect(find.textContaining('Add Direct Landed Cost'), findsOneWidget);

        expect(find.byType(AppBar), findsNothing);
        await tester.tap(
          find.widgetWithText(
            DropdownButtonFormField<AccountId>,
            'Paying Bank or Cash Account *',
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Purchase Bank (Bank)').last);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Amount (PKR) *'),
          '100',
        );
        await tester.tap(find.text('Add to Purchase'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Direct expenses to pay on confirmation:'),
          findsOneWidget,
        );
        expect(await db.select(db.expenseVouchers).get(), isEmpty);
        expect(await db.select(db.journalEntries).get(), isEmpty);
        await tester.ensureVisible(find.text('Save Draft'));
        await tester.tap(find.text('Save Draft'));
        await tester.pumpAndSettle();

        final deals = await db.select(db.deals).get();
        final purchases = await db.select(db.purchases).get();
        expect(deals.single.status, 'draft');
        expect(purchases.single.stagedExpensesJson, contains('freight'));
        expect(await db.select(db.expenseVouchers).get(), isEmpty);
        expect(await db.select(db.journalEntries).get(), isEmpty);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(createWidget(dealId: DealId(deals.single.id)));
        await tester.pumpAndSettle();
        expect(find.text('Purchase expenses'), findsOneWidget);
        expect(find.text('Freight / Transport'), findsOneWidget);
        expect(find.textContaining('Rs 100.00'), findsWidgets);

        await db
            .into(db.journalEntries)
            .insert(
              JournalEntriesCompanion.insert(
                id: 'opening-for-expense',
                operationId: 'opening-for-expense',
                accountingDate: BusinessDate.today().formatIso(),
                createdAt: DateTime.now(),
              ),
            );
        await db
            .into(db.journalLines)
            .insert(
              JournalLinesCompanion.insert(
                id: 'opening-bank',
                entryId: 'opening-for-expense',
                accountId: Value(expenseAccountId.value),
                accountType: 'asset',
                debitPaisa: const Value(50000),
              ),
            );
        await db
            .into(db.journalLines)
            .insert(
              JournalLinesCompanion.insert(
                id: 'opening-equity',
                entryId: 'opening-for-expense',
                accountType: 'equity',
                creditPaisa: const Value(50000),
              ),
            );
        await tester.ensureVisible(find.text('Confirm & Post'));
        await tester.tap(find.text('Confirm & Post'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Pay 1 direct expense voucher'),
          findsOneWidget,
        );
        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Confirm & Post').last,
        );
        await tester.pumpAndSettle();

        expect((await db.select(db.deals).get()).single.status, 'pending_sale');
        expect((await db.select(db.expenseVouchers).get()).length, 1);
        expect((await db.select(db.journalEntries).get()).length, 3);
        expect(
          (await db.select(db.syncOutbox).get())
              .where((event) => event.eventType != 'MUTABLE_RECORD_CHANGED')
              .length,
          2,
        );
      },
    );
    testWidgets('renders all fields and validates required inputs', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      expect(find.text('New Purchase Draft'), findsOneWidget);
      expect(find.text('Purchase details'), findsOneWidget);
      expect(
        find.textContaining('Drafts are editable and post no payable'),
        findsOneWidget,
      );

      // Attempt to save empty form
      await tester.ensureVisible(find.text('Save Draft'));
      await tester.tap(find.text('Save Draft'));
      await tester.pumpAndSettle();

      // Form validation errors
      expect(find.text('Purchased weight is required.'), findsOneWidget);
      expect(find.text('Purchase rate is required.'), findsOneWidget);
    });

    testWidgets('saves new draft purchase with zero ledger postings', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // 1. Select Supplier
      await tester.tap(
        find.widgetWithText(DropdownButtonFormField<String>, 'Supplier *'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Balochistan Mines Ltd').last);
      await tester.pumpAndSettle();

      // 2. Enter Weight and Rate
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Purchased weight (MT) *'),
        '40.5',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Purchase rate (PKR/MT) *'),
        '35000',
      );
      await tester.pump();

      // Dynamic total calculation preview appears
      expect(find.text('Estimated Purchase Total:'), findsOneWidget);
      expect(find.text('Rs 1,417,500.00'), findsOneWidget);

      // 3. Enter optional mine name
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mine / source (optional)'),
        'Pit 7 Chamalang',
      );

      // 4. Click Save Draft
      await tester.ensureVisible(find.text('Save Draft'));
      await tester.tap(find.text('Save Draft'));
      await tester.pump();
      await tester.pumpAndSettle();

      // Verify draft saved in SQLite with DSK prefix
      final deals = await db.select(db.deals).get();
      expect(deals.length, equals(1));
      expect(deals.first.dealNumber, equals('D-DSK-000001'));
      expect(deals.first.status, equals('draft'));

      final purchases = await db.select(db.purchases).get();
      expect(purchases.length, equals(1));
      expect(purchases.first.purchasedWeightKg, equals(40500));
      expect(purchases.first.totalAmountPaisa, equals(141750000));
      expect(purchases.first.mineName, equals('Pit 7 Chamalang'));
      expect(purchases.first.status, equals('draft'));

      // Invariant check: Strictly zero journal entries or lines
      expect(await db.select(db.journalEntries).get(), isEmpty);
      expect(await db.select(db.journalLines).get(), isEmpty);
    });

    testWidgets('edits existing draft purchase without ledger side effects', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      // Pre-seed draft deal and purchase
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierParty.id,
        purchaseDate: BusinessDate(2026, 10, 27),
        purchasedWeight: WeightMt.fromMt(30.0),
        ratePaisaPerMt: 3000000,
        mineName: 'Initial Pit',
        isDraft: true,
      );

      await tester.pumpWidget(createWidget(dealId: deal.id));
      await tester.pumpAndSettle();

      // Verify Edit mode loaded
      expect(find.text('Edit Purchase Draft (D-DSK-000001)'), findsOneWidget);
      expect(find.text('Delete Draft'), findsOneWidget);

      // Revise weight to 50.0 MT and rate to 32000
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Purchased weight (MT) *'),
        '50.0',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Purchase rate (PKR/MT) *'),
        '32000',
      );
      await tester.pump();

      // Verify live updated total
      expect(find.text('Rs 1,600,000.00'), findsOneWidget);

      // Click Update Draft
      await tester.ensureVisible(find.text('Update Draft'));
      await tester.tap(find.text('Update Draft'));
      await tester.pump();
      await tester.pumpAndSettle();

      // Verify updated values in SQLite
      final purchases = await db.select(db.purchases).get();
      expect(purchases.first.purchasedWeightKg, equals(50000));
      expect(purchases.first.ratePaisaPerMt, equals(3200000));
      expect(purchases.first.totalAmountPaisa, equals(160000000));

      // Ledger still 0
      expect(await db.select(db.journalEntries).get(), isEmpty);
      expect(await db.select(db.journalLines).get(), isEmpty);
    });

    testWidgets('deletes draft deal with confirmation modal', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 2,
        dealNumber: 'D-DSK-000002',
      );
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierParty.id,
        purchaseDate: BusinessDate(2026, 10, 27),
        purchasedWeight: WeightMt.fromMt(25.0),
        ratePaisaPerMt: 2500000,
        isDraft: true,
      );

      await tester.pumpWidget(createWidget(dealId: deal.id));
      await tester.pumpAndSettle();

      // Tap Delete Draft
      await tester.ensureVisible(find.text('Delete Draft').first);
      await tester.tap(find.text('Delete Draft').first);
      await tester.pumpAndSettle();

      // Modal prompt confirms zero financial consequences
      expect(find.text('Delete Draft Deal?'), findsOneWidget);
      expect(
        find.textContaining(
          'deleting it has zero financial or inventory consequences',
        ),
        findsOneWidget,
      );

      // Confirm deletion
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Draft'));
      await tester.pump();
      await tester.pumpAndSettle();

      // Verify completely deleted from SQLite
      final deals = await db.select(db.deals).get();
      final purchases = await db.select(db.purchases).get();
      expect(deals, isEmpty);
      expect(purchases, isEmpty);
    });

    testWidgets('cancel button leaves database completely untouched', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Purchased weight (MT) *'),
        '100.0',
      );

      // Tap Cancel
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // DB remains empty
      expect(await db.select(db.deals).get(), isEmpty);
      expect(await db.select(db.purchases).get(), isEmpty);
    });

    testWidgets(
      'confirm and post purchase commits journal, virtual lot, and transitions to PendingSale (CT-033)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Select supplier
        await tester.tap(
          find.widgetWithText(DropdownButtonFormField<String>, 'Supplier *'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Balochistan Mines Ltd').last);
        await tester.pumpAndSettle();

        // Enter weight and rate
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Purchased weight (MT) *'),
          '40.0',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Purchase rate (PKR/MT) *'),
          '30000',
        );
        await tester.pump();

        // Tap Confirm & Post
        await tester.ensureVisible(find.text('Confirm & Post'));
        await tester.tap(find.text('Confirm & Post'));
        await tester.pumpAndSettle();

        // Modal prompt confirms double-entry journal and virtual inventory
        expect(find.text('Confirm Purchase Posting?'), findsOneWidget);
        expect(
          find.textContaining('Post a balanced double-entry journal'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Recognize virtual coal inventory lot'),
          findsOneWidget,
        );

        // Confirm dialog submission
        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Confirm & Post').last,
        );
        await tester.pump();
        await tester.pumpAndSettle();

        // Verify deal status changed to pending_sale
        final deals = await db.select(db.deals).get();
        expect(deals.first.status, equals('pending_sale'));

        // Verify purchase status changed to posted
        final purchases = await db.select(db.purchases).get();
        expect(purchases.first.status, equals('posted'));

        // Verify virtual inventory lot created
        final lots = await db.select(db.virtualInventoryLots).get();
        expect(lots.length, equals(1));
        expect(lots.first.weightKg, equals(40000));
        expect(
          lots.first.costBasisPaisa,
          equals(120000000),
        ); // 40 MT * 30,000 = 1,200,000 PKR

        // Verify balanced double-entry journal
        final journals = await db.select(db.journalEntries).get();
        final lines = await db.select(db.journalLines).get();
        expect(journals.length, equals(1));
        expect(lines.length, equals(2));

        final debit = lines.firstWhere((l) => l.debitPaisa > 0);
        final credit = lines.firstWhere((l) => l.creditPaisa > 0);
        expect(debit.debitPaisa, equals(120000000));
        expect(credit.creditPaisa, equals(120000000));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}
