import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/parties/ui/parties_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final p1 = Party(
    id: PartyId('11111111-1111-4111-8111-111111111111'),
    dealerId: 'dealer-1234',
    name: 'Al-Madina Coal Traders',
    normalizedName: 'almadina coal traders',
    phone: '+92 300 1234567',
    address: 'Sariab Road, Quetta',
    notes: 'Major local supplier',
    isSupplier: true,
    isCustomer: true,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final p2 = Party(
    id: PartyId('22222222-2222-4222-8222-222222222222'),
    dealerId: 'dealer-1234',
    name: 'Punjab Cement Factory',
    normalizedName: 'punjab cement factory',
    phone: '+92 345 7654321',
    address: 'Industrial Area, Rawalpindi',
    notes: 'Bulk purchaser',
    isSupplier: false,
    isCustomer: true,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  Widget createWidget({List<Party>? items}) {
    final list = items ?? [p1, p2];

    return ProviderScope(
      overrides: [
        filteredPartiesProvider.overrideWithValue(AsyncData(list)),
        partyBalanceProvider(p1.id).overrideWith(
          (ref) => Stream.value(
            PartyBalanceProjection(
              partyId: p1.id,
              signedNetBalance: PkrAmount.fromRupees(
                -40000,
              ), // Payable: -40,000 PKR
            ),
          ),
        ),
        partyBalanceProvider(p2.id).overrideWith(
          (ref) => Stream.value(
            PartyBalanceProjection(
              partyId: p2.id,
              signedNetBalance: PkrAmount.fromRupees(
                100000,
              ), // Receivable: +100,000 PKR
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: PartiesScreen()),
      ),
    );
  }

  group('PartiesScreen Widget Tests (CT-022)', () {
    testWidgets('renders party list with unified roles and signed balances', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      expect(find.text('Parties & Unified Ledgers'), findsOneWidget);
      expect(find.text('Add Party'), findsOneWidget);

      // Verify parties exist in table
      expect(find.text('Al-Madina Coal Traders'), findsOneWidget);
      expect(find.text('Punjab Cement Factory'), findsOneWidget);

      // Verify roles rendered
      expect(find.text('Supplier'), findsOneWidget);
      expect(find.text('Customer'), findsNWidgets(2));

      // Verify signed balances (FN-01)
      expect(find.textContaining('Payable (We owe)'), findsOneWidget);
      expect(find.textContaining('Receivable (Owed to us)'), findsOneWidget);
    });

    testWidgets('tapping Add Party opens PartyFormDialog modal', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Party'));
      await tester.pumpAndSettle();

      expect(find.text('Add New Trading Party'), findsOneWidget);
      expect(find.text('Party / Business Name *'), findsOneWidget);
      expect(find.text('Contact Phone Number *'), findsOneWidget);
      expect(find.text('Yard / Business Address *'), findsOneWidget);
      expect(find.text('Internal Notes / Remarks *'), findsOneWidget);
      expect(find.text('Create Party'), findsOneWidget);
    });

    testWidgets(
      'tapping View Ledger opens PartyLedgerDialog with deterministic running balance (CT-043)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final statement = PartyLedgerStatement(
          partyId: p1.id,
          entries: [
            PartyLedgerEntry(
              lineId: 'line-1',
              entryId: 'entry-1',
              operationId: 'op-1',
              accountingDate: '2026-10-21',
              entryMemo: 'Purchase coal D-DSK-000001',
              lineMemo: 'Purchase obligation',
              debit: const PkrAmount.zero(),
              credit: PkrAmount.fromRupees(1000000),
              signedEffect: PkrAmount.fromRupees(-1000000),
              runningSignedBalance: PkrAmount.fromRupees(-1000000),
              createdAt: DateTime(2026, 10, 21),
            ),
            PartyLedgerEntry(
              lineId: 'line-2',
              entryId: 'entry-2',
              operationId: 'op-2',
              accountingDate: '2026-10-22',
              entryMemo: 'Partial payment made',
              lineMemo: 'Bank transfer',
              debit: PkrAmount.fromRupees(400000),
              credit: const PkrAmount.zero(),
              signedEffect: PkrAmount.fromRupees(400000),
              runningSignedBalance: PkrAmount.fromRupees(-600000),
              createdAt: DateTime(2026, 10, 22),
            ),
          ],
          totalDebits: PkrAmount.fromRupees(400000),
          totalCredits: PkrAmount.fromRupees(1000000),
          closingSignedBalance: PkrAmount.fromRupees(-600000),
        );

        final widget = ProviderScope(
          overrides: [
            filteredPartiesProvider.overrideWithValue(AsyncData([p1])),
            partyBalanceProvider(p1.id).overrideWith(
              (ref) => Stream.value(
                PartyBalanceProjection(
                  partyId: p1.id,
                  signedNetBalance: PkrAmount.fromRupees(-600000),
                ),
              ),
            ),
            partyLedgerStatementStreamProvider(p1.id)
                .overrideWith((ref) => Stream.value(statement)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: PartiesScreen()),
          ),
        );

        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        // Find and tap the View Ledger icon button
        final ledgerBtn = find.byTooltip('View Ledger Statement');
        expect(ledgerBtn, findsOneWidget);
        await tester.tap(ledgerBtn);
        await tester.pumpAndSettle();

        // Verify PartyLedgerDialog opens
        expect(find.text('Total Debits (+)'), findsOneWidget);
        expect(find.text('Total Credits (-)'), findsOneWidget);
        expect(find.text('Closing Net Balance'), findsOneWidget);

        // Verify table rows
        expect(find.text('Purchase coal D-DSK-000001'), findsOneWidget);
        expect(find.text('Partial payment made'), findsOneWidget);
        expect(find.text('2026-10-21'), findsOneWidget);
        expect(find.text('2026-10-22'), findsOneWidget);
      },
    );
  });
}
