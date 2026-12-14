import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/financial_reversal_providers.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/parties/ui/party_ledger_screen.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

class FakePartyLedgerReportService extends Fake
    implements PartyLedgerReportService {
  PartyDetailedLedgerStatement? capturedStatement;
  int callCount = 0;

  @override
  Future<Uint8List> generateDetailedPdfReport({
    required PartyDetailedLedgerStatement statement,
    required DealerProfile profile,
    PdfPageFormat? pageFormat,
  }) async {
    callCount++;
    capturedStatement = statement;
    return Uint8List.fromList(const [0x25, 0x50, 0x44, 0x46]);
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

  const printingChannel = MethodChannel('net.nfet.printing');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    messenger.setMockMethodCallHandler(printingChannel, (call) async {
      if (call.method == 'printPdf') {
        final job = (call.arguments as Map)['job'] as int;
        Future<void>.microtask(() {
          messenger.handlePlatformMessage(
            printingChannel.name,
            const StandardMethodCodec().encodeMethodCall(
              MethodCall('onCompleted', {'job': job, 'completed': true}),
            ),
            (_) {},
          );
        });
        return job;
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(printingChannel, null);
  });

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
        lineId: 'line-1',
        entryId: 'entry-1',
        operationId: 'operation-1',
        accountingDate: '2026-10-05',
        entryMemo: 'Coal Sale D-002',
        debit: PkrAmount.fromRupees(1000),
        credit: const PkrAmount.zero(),
        signedEffect: PkrAmount.fromRupees(1000),
        runningSignedBalance: PkrAmount.fromRupees(1000),
        createdAt: DateTime(2026, 10, 5),
      ),
    ],
  );

  final detailedStatement = PartyDetailedLedgerStatement(
    partyId: partyId,
    partyName: 'Coal Partner',
    isCustomer: true,
    isSupplier: true,
    openingSignedBalance: const PkrAmount.zero(),
    entries: [
      DetailedPartyLedgerEntry(
        lineId: 'line-1',
        entryId: 'entry-1',
        operationId: 'operation-1',
        accountingDate: '2026-10-05',
        description: 'Coal Sale D-002',
        dealNumber: 'D-002',
        debit: PkrAmount.fromRupees(1000),
        credit: const PkrAmount.zero(),
        signedEffect: PkrAmount.fromRupees(1000),
        runningSignedBalance: PkrAmount.fromRupees(1000),
        createdAt: DateTime(2026, 10, 5),
      ),
    ],
    periodDebits: PkrAmount.fromRupees(1000),
    periodCredits: const PkrAmount.zero(),
    closingSignedBalance: PkrAmount.fromRupees(1000),
    totalPurchasedWeight: WeightMt.fromKg(12000),
    totalSoldWeight: WeightMt.fromKg(7000),
  );

  testWidgets(
    'detailed statement PDF button calls the shared helper for the selected party',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);

      final service = FakePartyLedgerReportService();
      ({PartyId partyId, dynamic fromDate, dynamic toDate})? requestedParams;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            reversibleJournalEntriesStreamProvider.overrideWith(
              (ref) => Stream.value([]),
            ),
            partyLedgerStatementStreamProvider.overrideWith(
              (ref, id) => Stream.value(statement),
            ),
            partyLedgerReportServiceProvider.overrideWithValue(service),
            dealerProfileServiceProvider.overrideWithValue(
              FakeDealerProfileService(),
            ),
            partyDetailedLedgerStreamProvider.overrideWith((ref, params) {
              requestedParams = params;
              return Stream.value(detailedStatement);
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: PartyLedgerScreen(party: party),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final detailedPdfButton = find.byKey(
        const ValueKey('party_ledger_detailed_pdf_button'),
      );
      expect(detailedPdfButton, findsOneWidget);

      // Generic Export dialog button remains present alongside it.
      expect(find.byKey(const ValueKey('btn_export_report')), findsOneWidget);

      await tester.tap(detailedPdfButton);
      await tester.pumpAndSettle();

      expect(service.callCount, 1);
      expect(service.capturedStatement, same(detailedStatement));
      expect(requestedParams, isNotNull);
      expect(requestedParams!.partyId, partyId);
      expect(requestedParams!.fromDate, isNull);
      expect(requestedParams!.toDate, isNull);
    },
  );
}
