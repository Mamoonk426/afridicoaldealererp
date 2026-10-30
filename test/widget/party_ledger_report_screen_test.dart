import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/party_ledger_report_screen.dart';

class FakePartyLedgerReportService extends Fake
    implements PartyLedgerReportService {
  @override
  String generateDetailedCsvReport(
    PartyDetailedLedgerStatement statement, {
    String? dealerName,
  }) {
    return 'CSV_STATEMENT\nParty,Fauji Cement Plant\nBalance,160000';
  }

  @override
  String generateAllPartiesCsvReport({
    required List<PartyBalanceSummaryItem> items,
    required DealershipPartyLedgerSummary summary,
    String? dealerName,
  }) {
    return 'CSV_DIRECTORY\nParties,2\nReceivables,160000';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final customerPartyId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
  final supplierPartyId = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');

  final customerParty = Party(
    id: customerPartyId,
    dealerId: 'dealer-1',
    name: 'Fauji Cement Plant',
    normalizedName: 'fauji cement plant',
    phone: '0300-1111111',
    address: 'Rawalpindi',
    isCustomer: true,
    isSupplier: false,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
  );

  final supplierParty = Party(
    id: supplierPartyId,
    dealerId: 'dealer-1',
    name: 'Quetta Mining Co',
    normalizedName: 'quetta mining co',
    phone: '0300-2222222',
    address: 'Quetta',
    isCustomer: false,
    isSupplier: true,
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
  );

  final summaryItem1 = PartyBalanceSummaryItem(
    partyId: customerPartyId,
    partyName: 'Fauji Cement Plant',
    phone: '0300-1111111',
    address: 'Rawalpindi',
    isCustomer: true,
    isSupplier: false,
    totalDebits: PkrAmount.fromRupees(250000),
    totalCredits: PkrAmount.fromRupees(90000),
    signedBalance: PkrAmount.fromRupees(160000), // +160k receivable
    lastActivityDate: const BusinessDate(2026, 10, 10),
  );

  final summaryItem2 = PartyBalanceSummaryItem(
    partyId: supplierPartyId,
    partyName: 'Quetta Mining Co',
    phone: '0300-2222222',
    address: 'Quetta',
    isCustomer: false,
    isSupplier: true,
    totalDebits: PkrAmount.fromRupees(100000),
    totalCredits: PkrAmount.fromRupees(300000),
    signedBalance: PkrAmount.fromRupees(-200000), // -200k payable
    lastActivityDate: const BusinessDate(2026, 10, 12),
  );

  final sampleDealershipSummary = DealershipPartyLedgerSummary.fromPartyItems([
    summaryItem1,
    summaryItem2,
  ]);

  final sampleDetailedStatement = PartyDetailedLedgerStatement(
    partyId: customerPartyId,
    partyName: 'Fauji Cement Plant',
    phone: '0300-1111111',
    address: 'Rawalpindi',
    isCustomer: true,
    isSupplier: false,
    fromDate: const BusinessDate(2026, 10, 1),
    toDate: const BusinessDate(2026, 10, 31),
    openingSignedBalance: PkrAmount.fromRupees(60000),
    entries: [
      DetailedPartyLedgerEntry(
        lineId: 'line-1',
        entryId: 'entry-1',
        operationId: 'op-1',
        accountingDate: '2026-10-05',
        description: 'Coal Sale D-002',
        dealNumber: 'D-002',
        debit: PkrAmount.fromRupees(150000),
        credit: const PkrAmount.zero(),
        signedEffect: PkrAmount.fromRupees(150000),
        runningSignedBalance: PkrAmount.fromRupees(210000),
        createdAt: DateTime(2026, 10, 5),
      ),
      DetailedPartyLedgerEntry(
        lineId: 'line-2',
        entryId: 'entry-2',
        operationId: 'op-2',
        accountingDate: '2026-10-10',
        description: 'Unreferenced Party On-Account Payment',
        dealNumber: null,
        debit: const PkrAmount.zero(),
        credit: PkrAmount.fromRupees(50000),
        signedEffect: PkrAmount.fromRupees(-50000),
        runningSignedBalance: PkrAmount.fromRupees(160000),
        createdAt: DateTime(2026, 10, 10),
      ),
    ],
    periodDebits: PkrAmount.fromRupees(150000),
    periodCredits: PkrAmount.fromRupees(50000),
    closingSignedBalance: PkrAmount.fromRupees(160000),
  );

  Widget createWidget({PartyId? initialPartyId}) {
    return ProviderScope(
      overrides: [
        partyLedgerReportServiceProvider.overrideWithValue(
          FakePartyLedgerReportService(),
        ),
        partiesStreamProvider.overrideWith(
          (ref) => Stream.value([customerParty, supplierParty]),
        ),
        allPartiesSummaryStreamProvider.overrideWith(
          (ref, filter) => Stream.value((
            items: [summaryItem1, summaryItem2],
            summary: sampleDealershipSummary,
          )),
        ),
        partyDetailedLedgerStreamProvider.overrideWith(
          (ref, params) => Stream.value(sampleDetailedStatement),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: PartyLedgerReportScreen(initialPartyId: initialPartyId),
        ),
      ),
    );
  }

  group('PartyLedgerReportScreen Widget Tests (CT-072)', () {
    testWidgets(
      'renders all parties directory view with KPI cards and directory table',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Title & Guidance
        expect(find.text('Unified Party Ledger (CT-072)'), findsOneWidget);
        expect(
          find.textContaining('Positive (+) = Receivable from Party'),
          findsOneWidget,
        );

        // KPI summary cards
        expect(find.text('TOTAL PARTIES'), findsOneWidget);
        expect(find.text('TOTAL RECEIVABLES'), findsOneWidget);
        expect(find.text('TOTAL PAYABLES'), findsOneWidget);
        expect(find.text('NET DEALERSHIP POSITION'), findsOneWidget);

        // Directory table rows
        expect(find.text('Fauji Cement Plant'), findsOneWidget);
        expect(find.text('Quetta Mining Co'), findsOneWidget);
        expect(find.text('Receivable'), findsOneWidget);
        expect(find.text('Payable'), findsOneWidget);
      },
    );

    testWidgets(
      'selecting a party switches to detailed running statement view',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Tap on "Statement" button for Fauji Cement Plant
        final statementButtons = find.text('Statement');
        expect(statementButtons, findsNWidgets(2));
        await tester.ensureVisible(statementButtons.first);
        await tester.pumpAndSettle();
        await tester.tap(statementButtons.first);
        await tester.pumpAndSettle();

        // Statement view verification
        expect(find.text('Party Statement (CT-072)'), findsOneWidget);
        expect(find.text('Fauji Cement Plant'), findsWidgets);
        expect(
          find.text('Opening Balance (Prior to period window)'),
          findsOneWidget,
        );
        expect(find.text('Coal Sale D-002'), findsOneWidget);
        expect(
          find.text('Unreferenced Party On-Account Payment'),
          findsOneWidget,
        );

        // Verify "Receive Payment" action button appears for customer
        expect(find.text('Receive Payment'), findsOneWidget);

        // Tap "All Parties Directory" back button
        await tester.tap(find.text('All Parties Directory'));
        await tester.pumpAndSettle();

        // Returns to directory
        expect(find.text('Unified Party Ledger (CT-072)'), findsOneWidget);
      },
    );

    testWidgets('export CSV shows confirmation snackbar', (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Find and tap Export CSV button in directory view
      final csvButton = find.byTooltip('Export Directory CSV (Pure Read)');
      expect(csvButton, findsOneWidget);
      await tester.tap(csvButton);
      await tester.pump();

      // Check snackbar
      expect(
        find.textContaining('Exported directory of 2 party balances to CSV'),
        findsOneWidget,
      );
    });
  });
}
