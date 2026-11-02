import 'package:flutter/material.dart';

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/party_ledger_report_screen.dart';
import 'package:afridicoaldealererp/features/reports/export/report_file_saver.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';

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

class FakeReportFileSaver extends Fake implements ReportFileSaver {
  Uint8List? savedBytes;
  String? savedName;

  @override
  Future<String?> saveWorkbook({
    required Uint8List bytes,
    required String suggestedName,
  }) async {
    savedBytes = bytes;
    savedName = suggestedName;
    return '/Downloads/$suggestedName';
  }
}

class FakeDealerProfileService extends Fake implements DealerProfileService {
  @override
  Future<DealerProfile> getProfile() async => DealerProfile(
    id: 'dealer-1',
    businessName: 'Afridi Coal ERP',
    createdAt: DateTime(2026, 10, 1),
    updatedAt: DateTime(2026, 10, 1),
  );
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
    totalPurchasedWeight: WeightMt.fromKg(12000),
    totalSoldWeight: WeightMt.fromKg(7000),
  );

  Widget createWidget({
    PartyId? initialPartyId,
    PartyDetailedLedgerStatement? detailedStatement,
    FakeReportFileSaver? fileSaver,
  }) {
    return ProviderScope(
      overrides: [
        partyLedgerReportServiceProvider.overrideWithValue(
          FakePartyLedgerReportService(),
        ),
        reportFileSaverProvider.overrideWithValue(
          fileSaver ?? FakeReportFileSaver(),
        ),
        dealerProfileServiceProvider.overrideWithValue(
          FakeDealerProfileService(),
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
          (ref, params) =>
              Stream.value(detailedStatement ?? sampleDetailedStatement),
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
        expect(find.text('Unified Party Ledger'), findsOneWidget);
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
        expect(find.text('Party Statement'), findsOneWidget);
        expect(find.text('Fauji Cement Plant'), findsWidgets);
        expect(find.text('TOTAL TON SOLD'), findsOneWidget);
        expect(find.text('7.000 MT'), findsOneWidget);
        expect(find.text('TOTAL TON PURCHASED'), findsOneWidget);
        expect(find.text('12.000 MT'), findsOneWidget);

        // Verify KPI cards are arranged in sequence with two cards per row
        final openingDy = tester.getTopLeft(find.text('OPENING POSITION')).dy;
        final debitsDy = tester.getTopLeft(find.text('TOTAL DEBITS (+)')).dy;
        expect(openingDy, equals(debitsDy));

        final creditsDy = tester.getTopLeft(find.text('TOTAL CREDITS (-)')).dy;
        final closingDy = tester
            .getTopLeft(find.text('NET CLOSING POSITION'))
            .dy;
        expect(creditsDy, equals(closingDy));
        expect(creditsDy, greaterThan(openingDy));

        final tonSoldDy = tester.getTopLeft(find.text('TOTAL TON SOLD')).dy;
        final tonPurchasedDy = tester
            .getTopLeft(find.text('TOTAL TON PURCHASED'))
            .dy;
        expect(tonSoldDy, equals(tonPurchasedDy));
        expect(tonSoldDy, greaterThan(creditsDy));
        expect(
          find.text('Opening Balance (Prior to period window)'),
          findsOneWidget,
        );
        expect(find.text('Coal Sale D-002'), findsOneWidget);
        expect(
          find.text('Unreferenced Party On-Account Payment'),
          findsOneWidget,
        );
        expect(
          tester
              .getTopLeft(find.text('Unreferenced Party On-Account Payment'))
              .dy,
          lessThan(tester.getTopLeft(find.text('Coal Sale D-002')).dy),
        );
        expect(
          tester.getTopLeft(find.text('Coal Sale D-002')).dy,
          lessThan(
            tester
                .getTopLeft(
                  find.text('Opening Balance (Prior to period window)'),
                )
                .dy,
          ),
        );

        // Verify "Receive Payment" action button appears for customer
        expect(find.text('Receive Payment'), findsOneWidget);

        // Tap "All Parties Directory" back button
        await tester.tap(find.text('All Parties Directory'));
        await tester.pumpAndSettle();

        // Returns to directory
        expect(find.text('Unified Party Ledger'), findsOneWidget);
      },
    );

    testWidgets('directory export saves a genuine Excel workbook', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fileSaver = FakeReportFileSaver();
      await tester.pumpWidget(createWidget(fileSaver: fileSaver));
      await tester.pumpAndSettle();

      final exportButton = find.byTooltip(
        'Export Directory Excel (.xlsx) (Pure Read)',
      );
      expect(exportButton, findsOneWidget);
      await tester.tap(exportButton);
      await tester.pumpAndSettle();

      expect(find.textContaining('Excel workbook saved to'), findsOneWidget);
      expect(fileSaver.savedName, endsWith('.xlsx'));
      expect(fileSaver.savedBytes?.take(4).toList(), [0x50, 0x4b, 0x03, 0x04]);
    });

    testWidgets('selected party export saves an Excel workbook', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final fileSaver = FakeReportFileSaver();
      await tester.pumpWidget(
        createWidget(initialPartyId: customerPartyId, fileSaver: fileSaver),
      );
      await tester.pumpAndSettle();

      final exportButton = find.byTooltip('Export Excel (.xlsx) (Pure Read)');
      expect(exportButton, findsOneWidget);
      await tester.tap(exportButton);
      await tester.pumpAndSettle();

      expect(fileSaver.savedName, contains('Fauji Cement Plant'));
      expect(fileSaver.savedBytes?.take(4).toList(), [0x50, 0x4b, 0x03, 0x04]);
    });

    testWidgets('detailed ledger loads 20 more rows and resets on filter', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);

      final detailed = PartyDetailedLedgerStatement(
        partyId: customerPartyId,
        partyName: 'Fauji Cement Plant',
        isCustomer: true,
        isSupplier: false,
        openingSignedBalance: const PkrAmount.zero(),
        entries: List.generate(45, (index) {
          final date = DateTime.utc(2026, 10, 1).add(Duration(days: index));
          return DetailedPartyLedgerEntry(
            lineId: 'line-$index',
            entryId: 'entry-$index',
            operationId: 'op-$index',
            accountingDate: date.toIso8601String().substring(0, 10),
            description: 'Movement $index',
            debit: PkrAmount.fromRupees(1),
            credit: const PkrAmount.zero(),
            signedEffect: PkrAmount.fromRupees(1),
            runningSignedBalance: PkrAmount.fromRupees(index + 1),
            createdAt: date,
          );
        }),
        periodDebits: PkrAmount.fromRupees(45),
        periodCredits: const PkrAmount.zero(),
        closingSignedBalance: PkrAmount.fromRupees(45),
      );

      await tester.pumpWidget(
        createWidget(
          initialPartyId: customerPartyId,
          detailedStatement: detailed,
        ),
      );
      await tester.pumpAndSettle();

      DataTable table() => tester.widget<DataTable>(find.byType(DataTable));
      final loadMore = find.byKey(
        const ValueKey('party_ledger_report_load_more'),
      );
      expect(table().rows, hasLength(20));
      expect(find.text('Movement 44'), findsOneWidget);
      expect(find.text('Movement 0'), findsNothing);

      await tester.ensureVisible(loadMore);
      await tester.tap(loadMore);
      await tester.pumpAndSettle();
      expect(table().rows, hasLength(40));

      await tester.ensureVisible(loadMore);
      await tester.tap(loadMore);
      await tester.pumpAndSettle();
      expect(table().rows, hasLength(46));
      expect(find.text('Movement 0'), findsOneWidget);
      expect(loadMore, findsNothing);

      await tester.ensureVisible(find.text('This Month'));
      await tester.tap(find.text('This Month'));
      await tester.pumpAndSettle();
      expect(table().rows, hasLength(20));
      expect(loadMore, findsOneWidget);
    });

    testWidgets(
      'renders ExpandableDataCard on mobile viewport for directory and statement',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // In directory view on mobile: no DataTable
        expect(find.byType(DataTable), findsNothing);

        // Directory cards should be rendered
        expect(
          find.byKey(ValueKey('party_summary_${customerPartyId.value}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('party_summary_${supplierPartyId.value}')),
          findsOneWidget,
        );

        // Ensure directory card is visible
        await tester.ensureVisible(
          find.byKey(ValueKey('party_summary_${customerPartyId.value}')),
        );
        await tester.pumpAndSettle();

        // Tap card to expand details
        await tester.tap(
          find.byKey(ValueKey('party_summary_${customerPartyId.value}')),
        );
        await tester.pumpAndSettle();

        // Check detail fields
        expect(find.text('Customer'), findsWidgets);
        final statementButton = find.byKey(
          ValueKey('open_statement_${customerPartyId.value}'),
        );
        expect(statementButton, findsOneWidget);

        // Ensure statement button is visible and tap it
        await tester.ensureVisible(statementButton);
        await tester.pumpAndSettle();
        await tester.tap(statementButton);
        await tester.pumpAndSettle();

        // In detailed statement view on mobile: no DataTable
        expect(find.byType(DataTable), findsNothing);

        final ledgerCard = find.byKey(const ValueKey('ledger_entry_line-1'));
        await tester.ensureVisible(ledgerCard);
        await tester.pumpAndSettle();

        // Ledger entry expandable cards should be rendered
        expect(ledgerCard, findsOneWidget);

        // Tap entry card to expand details
        await tester.tap(ledgerCard);
        await tester.pumpAndSettle();

        expect(find.text('Running Balance'), findsWidgets);
        expect(find.text('Coal Sale D-002'), findsWidgets);
      },
    );
  });
}
