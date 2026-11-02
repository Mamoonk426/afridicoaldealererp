import 'package:excel_plus/excel_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/rate_per_mt.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/reports/export/generic_report_export_engine.dart';
import 'package:afridicoaldealererp/features/reports/export/party_ledger_workbook.dart';
import 'package:afridicoaldealererp/features/reports/models/party_ledger_report_models.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  test(
    'detailed party ledger exports an Excel workbook with trade detail',
    () async {
      final now = DateTime(2026, 11, 1);
      final profile = DealerProfile(
        id: 'dealer-1',
        businessName: 'Afridi Coal ERP',
        createdAt: now,
        updatedAt: now,
      );
      final statement = PartyDetailedLedgerStatement(
        partyId: PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'),
        partyName: 'Sample Party',
        isCustomer: true,
        isSupplier: true,
        openingSignedBalance: const PkrAmount.zero(),
        entries: [
          DetailedPartyLedgerEntry(
            lineId: 'purchase',
            entryId: 'purchase',
            operationId: 'purchase',
            accountingDate: '2026-10-20',
            description: 'Purchase confirmation',
            dealNumber: 'D-DSK-000001',
            purchasedWeight: WeightMt.fromKg(40000),
            ratePerMt: RatePerMt.fromPaisa(3000000),
            debit: const PkrAmount.zero(),
            credit: PkrAmount.fromPaisa(120000000),
            signedEffect: PkrAmount.fromPaisa(-120000000),
            runningSignedBalance: PkrAmount.fromPaisa(-120000000),
            createdAt: now,
          ),
          DetailedPartyLedgerEntry(
            lineId: 'sale',
            entryId: 'sale',
            operationId: 'sale',
            accountingDate: '2026-10-21',
            description: 'Sale finalization',
            dealNumber: 'D-DSK-000002',
            soldWeight: WeightMt.fromKg(39500),
            ratePerMt: RatePerMt.fromPaisa(4200000),
            debit: PkrAmount.fromPaisa(165900000),
            credit: const PkrAmount.zero(),
            signedEffect: PkrAmount.fromPaisa(165900000),
            runningSignedBalance: PkrAmount.fromPaisa(45900000),
            createdAt: now,
          ),
        ],
        periodDebits: PkrAmount.fromPaisa(165900000),
        periodCredits: PkrAmount.fromPaisa(120000000),
        closingSignedBalance: PkrAmount.fromPaisa(45900000),
        totalPurchasedWeight: WeightMt.fromKg(40000),
        totalSoldWeight: WeightMt.fromKg(39500),
      );

      final document = PartyLedgerWorkbook.detailed(
        statement: statement,
        profile: profile,
      );
      expect(
        document.columns.map((c) => c.header),
        containsAll([
          'Sold (MT)',
          'Purchased (MT)',
          'Rate / MT (PKR)',
          'Signed Effect (PKR)',
          'Running Balance (PKR)',
        ]),
      );
      expect(
        document.columns.map((c) => c.header).join(' '),
        isNot(contains('Debit')),
      );
      expect(document.rows[1].cells[4].displayText, '40.000');
      expect(document.rows[2].cells[3].displayText, '39.500');
      expect(document.rows[2].cells[5].displayText, 'Rs 42,000.00');
      expect(document.rows[2].cells[6].displayText, '+Rs 1,659,000.00');

      final bytes = await const GenericReportExportEngine().generateXlsx(
        document,
      );
      expect(bytes.take(4).toList(), [0x50, 0x4b, 0x03, 0x04]);
      final workbook = Excel.decodeBytes(bytes);
      final values = workbook.sheets.values.single.rows
          .expand((row) => row)
          .map((cell) => cell?.value?.toString() ?? '')
          .toList();
      expect(values, contains('40.000'));
      expect(values, contains('39.500'));
      expect(values, contains('Rs 42,000.00'));
      expect(values, contains('+Rs 1,659,000.00'));
    },
  );
}
