import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/party_trade_weight_totals.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/features/reports/services/party_ledger_report_service.dart';

void main() {
  test(
    'party trade tons use recorded sides, active states, and side dates',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime(2026, 10, 20);
      final partyId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
      final otherId = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');

      for (final (id, name) in [
        (partyId.value, 'Both Sides'),
        (otherId.value, 'Other Party'),
      ]) {
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: id,
                dealerId: 'dealer',
                name: name,
                normalizedName: name.toLowerCase(),
                isSupplier: const Value(true),
                isCustomer: const Value(true),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      Future<void> deal(
        String id,
        String status, {
        bool reversed = false,
      }) async {
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: id,
                dealerId: 'dealer',
                dealNumber: 'D-$id',
                devicePrefix: 'DSK',
                localSequence: int.parse(id),
                status: status,
                isReversed: Value(reversed),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      Future<void> purchase(
        String id,
        String supplier,
        String date,
        int kg, {
        String status = 'posted',
      }) async {
        await db
            .into(db.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'purchase-$id',
                dealId: id,
                supplierPartyId: supplier,
                purchaseDate: date,
                purchasedWeightKg: kg,
                ratePaisaPerMt: 100,
                totalAmountPaisa: 100,
                status: status,
                createdAt: now,
              ),
            );
      }

      Future<void> sale(
        String id,
        String customer,
        String date,
        int kg, {
        String status = 'finalized',
      }) async {
        await db
            .into(db.sales)
            .insert(
              SalesCompanion.insert(
                id: 'sale-$id',
                dealId: id,
                customerPartyId: customer,
                saleDate: date,
                soldWeightKg: kg,
                ratePaisaPerMt: 100,
                totalAmountPaisa: 100,
                status: status,
                paymentStatus: 'unpaid',
                createdAt: now,
              ),
            );
      }

      await deal('1', 'completed');
      await purchase('1', partyId.value, '2026-10-01', 30000);
      await sale('1', otherId.value, '2026-10-05', 29000);
      await deal('2', 'pending_sale');
      await purchase('2', partyId.value, '2026-10-08', 12000);
      await deal('3', 'completed');
      await purchase('3', otherId.value, '2026-10-02', 9000);
      await sale('3', partyId.value, '2026-10-12', 7000);
      await deal('4', 'draft');
      await purchase('4', partyId.value, '2026-10-10', 5000, status: 'draft');
      await deal('5', 'completed', reversed: true);
      await purchase('5', partyId.value, '2026-10-11', 11000);
      await sale('5', partyId.value, '2026-10-13', 10000);

      final allTime = await partyTradeWeightTotals(db, partyId);
      expect(allTime.purchased.inKg, 42000);
      expect(allTime.sold.inKg, 7000);

      final statement = await ProjectionsService(db)
          .getPartyLedgerStatement(partyId);
      expect(statement.totalPurchasedWeight.inKg, 42000);
      expect(statement.totalSoldWeight.inKg, 7000);

      final report = await PartyLedgerReportService(db: db)
          .getDetailedPartyLedger(
            partyId: partyId,
            fromDate: const BusinessDate(2026, 10, 7),
            toDate: const BusinessDate(2026, 10, 12),
          );
      expect(report.totalPurchasedWeight.inKg, 12000);
      expect(report.totalSoldWeight.inKg, 7000);

      final csv = PartyLedgerReportService(db: db)
          .generateDetailedCsvReport(report);
      expect(csv, contains('Total Ton Sold,7.000'));
      expect(csv, contains('Total Ton Purchased,12.000'));
    },
  );
}
