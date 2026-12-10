import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/accounting/financial_reversal_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    show AppDatabase, appDatabaseProvider;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/core/widgets/responsive_data_view.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deals/ui/deal_ledger_details_dialog.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/parties/ui/party_ledger_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'party ledger shows newest movement first with its running balance',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);

      final partyId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
      final party = Party(
        id: partyId,
        dealerId: 'dealer-1',
        name: 'Coal Partner',
        normalizedName: 'coal partner',
        isSupplier: true,
        isCustomer: true,
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 1),
      );
      final statement = PartyLedgerStatement(
        partyId: partyId,
        totalDebits: PkrAmount.fromRupees(1000),
        totalCredits: PkrAmount.fromRupees(400),
        closingSignedBalance: PkrAmount.fromRupees(600),
        totalPurchasedWeight: WeightMt.fromKg(12000),
        totalSoldWeight: WeightMt.fromKg(7000),
        entries: [
          PartyLedgerEntry(
            lineId: 'older-line',
            entryId: 'older-entry',
            operationId: 'older-operation',
            accountingDate: '2026-10-05',
            entryMemo: 'Older sale',
            debit: PkrAmount.fromRupees(1000),
            credit: const PkrAmount.zero(),
            signedEffect: PkrAmount.fromRupees(1000),
            runningSignedBalance: PkrAmount.fromRupees(1000),
            createdAt: DateTime(2026, 10, 5),
          ),
          PartyLedgerEntry(
            lineId: 'newer-line',
            entryId: 'newer-entry',
            operationId: 'newer-operation',
            accountingDate: '2026-10-10',
            entryMemo: 'Newer receipt',
            debit: const PkrAmount.zero(),
            credit: PkrAmount.fromRupees(400),
            signedEffect: PkrAmount.fromRupees(-400),
            runningSignedBalance: PkrAmount.fromRupees(600),
            createdAt: DateTime(2026, 10, 10),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            reversibleJournalEntriesStreamProvider.overrideWith(
              (ref) => Stream.value([]),
            ),
            partyLedgerStatementStreamProvider.overrideWith(
              (ref, id) => Stream.value(statement),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: PartyLedgerScreen(party: party),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Total Ton Sold'), findsOneWidget);
      expect(find.text('7.000 MT'), findsOneWidget);
      expect(find.text('Total Ton Purchased'), findsOneWidget);
      expect(find.text('12.000 MT'), findsOneWidget);

      // Verify KPI cards are arranged in sequence with two cards per row
      final debitsDy = tester.getTopLeft(find.text('Total Debits (+)')).dy;
      final creditsDy = tester.getTopLeft(find.text('Total Credits (-)')).dy;
      expect(debitsDy, equals(creditsDy));

      final balanceDy = tester.getTopLeft(find.text('Closing Net Balance')).dy;
      final txDy = tester.getTopLeft(find.text('Total Transactions')).dy;
      expect(balanceDy, equals(txDy));
      expect(balanceDy, greaterThan(debitsDy));

      final tonSoldDy = tester.getTopLeft(find.text('Total Ton Sold')).dy;
      final tonPurchasedDy = tester
          .getTopLeft(find.text('Total Ton Purchased'))
          .dy;
      expect(tonSoldDy, equals(tonPurchasedDy));
      expect(tonSoldDy, greaterThan(balanceDy));

      expect(
        tester.getTopLeft(find.text('Newer receipt')).dy,
        lessThan(tester.getTopLeft(find.text('Older sale')).dy),
      );
      final table = tester.widget<DataTable>(find.byType(DataTable));
      final runningBalanceIndex = table.columns.indexWhere(
        (column) =>
            column.label is Text &&
            (column.label as Text).data == 'Running Balance',
      );
      expect(runningBalanceIndex, greaterThanOrEqualTo(0));
      expect(
        (table.rows.first.cells[runningBalanceIndex].child as Text).data,
        '+Rs 600.00',
      );
      expect(
        (table.rows.last.cells[runningBalanceIndex].child as Text).data,
        '+Rs 1,000.00',
      );
    },
  );

  testWidgets('party ledger adds 20 rows per load more tap', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final partyId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final party = Party(
      id: partyId,
      dealerId: 'dealer-1',
      name: 'Coal Partner',
      normalizedName: 'coal partner',
      isSupplier: true,
      isCustomer: true,
      createdAt: DateTime(2026, 10, 1),
      updatedAt: DateTime(2026, 10, 1),
    );
    final statement = PartyLedgerStatement(
      partyId: partyId,
      totalDebits: PkrAmount.fromRupees(45),
      totalCredits: const PkrAmount.zero(),
      closingSignedBalance: PkrAmount.fromRupees(45),
      entries: List.generate(45, (index) {
        final date = DateTime.utc(2026, 10, 1).add(Duration(days: index));
        return PartyLedgerEntry(
          lineId: 'line-$index',
          entryId: 'entry-$index',
          operationId: 'operation-$index',
          accountingDate: date.toIso8601String().substring(0, 10),
          entryMemo: 'Transaction $index',
          debit: PkrAmount.fromRupees(1),
          credit: const PkrAmount.zero(),
          signedEffect: PkrAmount.fromRupees(1),
          runningSignedBalance: PkrAmount.fromRupees(index + 1),
          createdAt: date,
        );
      }),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reversibleJournalEntriesStreamProvider.overrideWith(
            (ref) => Stream.value([]),
          ),
          partyLedgerStatementStreamProvider.overrideWith(
            (ref, id) => Stream.value(statement),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: PartyLedgerScreen(party: party),
        ),
      ),
    );
    await tester.pumpAndSettle();

    int cardCount() => find.byType(ExpandableDataCard).evaluate().length;
    final loadMore = find.byKey(const ValueKey('party_ledger_load_more'));
    expect(cardCount(), 20);
    expect(find.text('Transaction 44'), findsOneWidget);
    expect(find.text('Transaction 0'), findsNothing);
    expect(find.text('Showing 20 of 45 transactions'), findsOneWidget);

    await tester.ensureVisible(loadMore);
    await tester.tap(loadMore);
    await tester.pumpAndSettle();
    expect(cardCount(), 40);
    expect(find.text('Showing 40 of 45 transactions'), findsOneWidget);

    await tester.ensureVisible(loadMore);
    await tester.tap(loadMore);
    await tester.pumpAndSettle();
    expect(cardCount(), 45);
    expect(find.text('Transaction 0'), findsOneWidget);
    expect(find.text('Showing 45 of 45 transactions'), findsOneWidget);
    expect(loadMore, findsNothing);
  });

  testWidgets('sale ledger entry opens scrollable recorded deal details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final partyId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final supplierId = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    final dealId = DealId('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
    final now = DateTime.utc(2026, 10, 31);
    final party = Party(
      id: partyId,
      dealerId: 'dealer-1',
      name: 'Customer',
      normalizedName: 'customer',
      isCustomer: true,
      createdAt: now,
      updatedAt: now,
    );
    final supplier = Party(
      id: supplierId,
      dealerId: 'dealer-1',
      name: 'Supplier',
      normalizedName: 'supplier',
      isSupplier: true,
      createdAt: now,
      updatedAt: now,
    );
    final aggregate = DealAggregate(
      deal: Deal(
        id: dealId,
        dealerId: 'dealer-1',
        dealNumber: 'D-DSK-000001',
        devicePrefix: 'DSK',
        localSequence: 1,
        status: DealStatus.completed,
        createdAt: now,
        updatedAt: now,
      ),
      purchase: DealPurchase(
        id: PurchaseId('dddddddd-dddd-4ddd-8ddd-dddddddddddd'),
        dealId: dealId,
        supplierPartyId: supplierId,
        purchaseDate: const BusinessDate(2026, 10, 29),
        purchasedWeight: const WeightMt.fromKg(30000),
        ratePaisaPerMt: 1000000,
        totalAmount: PkrAmount.fromRupees(300000),
        status: 'posted',
        createdAt: now,
      ),
      sale: DealSale(
        id: SaleId('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee'),
        dealId: dealId,
        customerPartyId: partyId,
        saleDate: const BusinessDate(2026, 10, 31),
        soldWeight: const WeightMt.fromKg(30000),
        ratePaisaPerMt: 1200000,
        totalAmount: PkrAmount.fromRupees(360000),
        status: 'finalized',
        paymentStatus: 'unpaid',
        createdAt: now,
      ),
    );
    final statement = PartyLedgerStatement(
      partyId: partyId,
      totalDebits: PkrAmount.fromRupees(360000),
      totalCredits: const PkrAmount.zero(),
      closingSignedBalance: PkrAmount.fromRupees(360000),
      entries: [
        PartyLedgerEntry(
          lineId: 'sale-line',
          entryId: 'sale-entry',
          operationId: 'sale-operation',
          accountingDate: '2026-10-31',
          entryMemo: 'Sale finalization: D-DSK-000001',
          debit: PkrAmount.fromRupees(360000),
          credit: const PkrAmount.zero(),
          signedEffect: PkrAmount.fromRupees(360000),
          runningSignedBalance: PkrAmount.fromRupees(360000),
          createdAt: now,
          saleDealId: dealId,
          saleDealNumber: 'D-DSK-000001',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          reversibleJournalEntriesStreamProvider.overrideWith(
            (ref) => Stream.value([]),
          ),
          partyLedgerStatementStreamProvider.overrideWith(
            (ref, id) => Stream.value(statement),
          ),
          dealAggregateStreamProvider.overrideWith(
            (ref, id) => Stream.value(aggregate),
          ),
          allPartiesStreamProvider.overrideWith(
            (ref) => Stream.value([party, supplier]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: PartyLedgerScreen(party: party),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final link = find.byKey(ValueKey('view_sale_deal_${dealId.value}'));
    expect(link, findsOneWidget);
    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(find.byType(DealLedgerDetailsDialog), findsOneWidget);
    expect(find.text('D-DSK-000001'), findsOneWidget);
    expect(find.text('Supplier'), findsWidgets);
    expect(find.text('Customer'), findsWidgets);
    expect(find.text('Sale total'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DealLedgerDetailsDialog),
        matching: find.byType(SingleChildScrollView),
      ),
      findsOneWidget,
    );
    final purchaseHeading = find.descendant(
      of: find.byType(DealLedgerDetailsDialog),
      matching: find.text('Purchase'),
    );
    final saleHeading = find.descendant(
      of: find.byType(DealLedgerDetailsDialog),
      matching: find.text('Sale'),
    );
    expect(tester.getSize(find.byType(Dialog)).width, greaterThan(900));
    expect(
      tester.getTopLeft(saleHeading).dx,
      greaterThan(tester.getTopLeft(purchaseHeading).dx),
    );
    expect(
      (tester.getTopLeft(saleHeading).dy -
              tester.getTopLeft(purchaseHeading).dy)
          .abs(),
      lessThan(4),
    );

    tester.view.physicalSize = const Size(390, 800);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Dialog)).width, lessThanOrEqualTo(390));
    expect(
      tester.getTopLeft(saleHeading).dy,
      greaterThan(tester.getTopLeft(purchaseHeading).dy),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('purchase ledger entry opens complete recorded deal details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final supplierId = PartyId('91111111-1111-4111-8111-111111111111');
    final dealId = DealId('92222222-2222-4222-8222-222222222222');
    final now = DateTime.utc(2026, 10, 31);
    final supplier = Party(
      id: supplierId,
      dealerId: 'dealer-1',
      name: 'Bolan Coal Supplier',
      normalizedName: 'bolan coal supplier',
      isSupplier: true,
      createdAt: now,
      updatedAt: now,
    );
    final aggregate = DealAggregate(
      deal: Deal(
        id: dealId,
        dealerId: 'dealer-1',
        dealNumber: 'D-DSK-000002',
        devicePrefix: 'DSK',
        localSequence: 2,
        status: DealStatus.pendingSale,
        createdAt: now,
        updatedAt: now,
      ),
      purchase: DealPurchase(
        id: PurchaseId('93333333-3333-4333-8333-333333333333'),
        dealId: dealId,
        supplierPartyId: supplierId,
        purchaseDate: const BusinessDate(2026, 10, 30),
        purchasedWeight: const WeightMt.fromKg(32000),
        ratePaisaPerMt: 1100000,
        totalAmount: PkrAmount.fromRupees(352000),
        status: 'posted',
        mineName: 'Bolan Mine',
        createdAt: now,
      ),
    );
    final statement = PartyLedgerStatement(
      partyId: supplierId,
      totalDebits: const PkrAmount.zero(),
      totalCredits: PkrAmount.fromRupees(352000),
      closingSignedBalance: PkrAmount.fromRupees(-352000),
      entries: [
        PartyLedgerEntry(
          lineId: 'purchase-line',
          entryId: 'purchase-entry',
          operationId: 'purchase-operation',
          accountingDate: '2026-10-30',
          entryMemo: 'Purchase confirmation: D-DSK-000002',
          debit: const PkrAmount.zero(),
          credit: PkrAmount.fromRupees(352000),
          signedEffect: PkrAmount.fromRupees(-352000),
          runningSignedBalance: PkrAmount.fromRupees(-352000),
          createdAt: now,
          purchaseDealId: dealId,
          purchaseDealNumber: 'D-DSK-000002',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          reversibleJournalEntriesStreamProvider.overrideWith(
            (ref) => Stream.value([]),
          ),
          partyLedgerStatementStreamProvider.overrideWith(
            (ref, id) => Stream.value(statement),
          ),
          dealAggregateStreamProvider.overrideWith(
            (ref, id) => Stream.value(aggregate),
          ),
          allPartiesStreamProvider.overrideWith(
            (ref) => Stream.value([supplier]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: PartyLedgerScreen(party: supplier),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final purchaseEntry = find.text('Purchase confirmation: D-DSK-000002');
    await tester.ensureVisible(purchaseEntry);
    await tester.pumpAndSettle();
    await tester.tap(purchaseEntry);
    await tester.pumpAndSettle();

    final link = find.byKey(ValueKey('view_purchase_deal_${dealId.value}'));
    expect(link, findsOneWidget);
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(find.byType(DealLedgerDetailsDialog), findsOneWidget);
    expect(find.text('D-DSK-000002'), findsOneWidget);
    expect(find.text('Bolan Coal Supplier'), findsWidgets);
    expect(find.text('Bolan Mine'), findsOneWidget);
    expect(find.text('Purchased weight'), findsOneWidget);
    expect(find.text('Purchase rate'), findsOneWidget);
    expect(find.text('Purchase total'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
