import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/accounting/sale_ledger_deal_resolver.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/features/reports/services/party_ledger_report_service.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'posted sale ledger links only to its customer deal without an outbox',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const customer = '11111111-1111-4111-8111-111111111111';
      const otherParty = '22222222-2222-4222-8222-222222222222';
      const dealId = '33333333-3333-4333-8333-333333333333';
      const saleId = '44444444-4444-4444-8444-444444444444';
      const operationId = '55555555-5555-4555-8555-555555555555';
      const journalId = '66666666-6666-4666-8666-666666666666';
      final now = DateTime.utc(2026, 10, 31);

      for (final id in [customer, otherParty]) {
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: id,
                dealerId: 'dealer-1',
                name: id == customer ? 'Customer' : 'Other party',
                normalizedName: id == customer ? 'customer' : 'other party',
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: saleId,
              dealId: dealId,
              customerPartyId: customer,
              saleDate: '2026-10-31',
              soldWeightKg: 30000,
              ratePaisaPerMt: 1000000,
              totalAmountPaisa: 30000000,
              status: 'finalized',
              paymentStatus: 'unpaid',
              createdAt: now,
            ),
          );
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: journalId,
              operationId: operationId,
              accountingDate: '2026-10-31',
              memo: const Value('Sale finalization: D-DSK-000001'),
              createdAt: now,
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: '77777777-7777-4777-8777-777777777777',
              entryId: journalId,
              partyId: const Value(customer),
              accountType: 'asset',
              debitPaisa: const Value(30000000),
            ),
          );

      final statement = await ProjectionsService(db)
          .getPartyLedgerStatement(PartyId(customer));
      expect(statement.entries.single.saleDealId, DealId(dealId));
      expect(statement.entries.single.saleDealNumber, 'D-DSK-000001');
      final report = await PartyLedgerReportService(db: db)
          .getDetailedPartyLedger(partyId: PartyId(customer));
      expect(report.entries.single.saleDealId, DealId(dealId));
      expect(report.entries.single.dealNumber, 'D-DSK-000001');
      expect(await db.select(db.syncOutbox).get(), isEmpty);

      final otherLinks = await finalizedSaleDealsForParty(
        db,
        PartyId(otherParty),
        const ['Sale finalization: D-DSK-000001'],
      );
      expect(otherLinks, isEmpty);
      expect(saleDealNumberFromMemo('Payment received: D-DSK-000001'), isNull);

      await (db.update(db.sales)..where((sale) => sale.id.equals(saleId)))
          .write(const SalesCompanion(status: Value('reversed')));
      final reversedStatement = await ProjectionsService(db)
          .getPartyLedgerStatement(PartyId(customer));
      expect(reversedStatement.entries.single.saleDealId, DealId(dealId));
    },
  );

  test(
    'posted purchase ledger links only to its supplier deal without an outbox',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      const supplier = '81111111-1111-4111-8111-111111111111';
      const otherParty = '82222222-2222-4222-8222-222222222222';
      const dealId = '83333333-3333-4333-8333-333333333333';
      const purchaseId = '84444444-4444-4444-8444-444444444444';
      const operationId = '85555555-5555-4555-8555-555555555555';
      const journalId = '86666666-6666-4666-8666-666666666666';
      final now = DateTime.utc(2026, 10, 31);

      for (final id in [supplier, otherParty]) {
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: id,
                dealerId: 'dealer-1',
                name: id == supplier ? 'Supplier' : 'Other party',
                normalizedName: id == supplier ? 'supplier' : 'other party',
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000002',
              devicePrefix: 'DSK',
              localSequence: 2,
              status: 'pending_sale',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: purchaseId,
              dealId: dealId,
              supplierPartyId: supplier,
              purchaseDate: '2026-10-31',
              purchasedWeightKg: 30000,
              ratePaisaPerMt: 1000000,
              totalAmountPaisa: 30000000,
              status: 'posted',
              createdAt: now,
            ),
          );
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: journalId,
              operationId: operationId,
              accountingDate: '2026-10-31',
              memo: const Value('Purchase confirmation: D-DSK-000002'),
              createdAt: now,
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: '87777777-7777-4777-8777-777777777777',
              entryId: journalId,
              partyId: const Value(supplier),
              accountType: 'liability',
              creditPaisa: const Value(30000000),
            ),
          );

      final statement = await ProjectionsService(db)
          .getPartyLedgerStatement(PartyId(supplier));
      final entry = statement.entries.single;
      expect(entry.purchaseDealId, DealId(dealId));
      expect(entry.purchaseDealNumber, 'D-DSK-000002');
      expect(entry.linkedDealId, DealId(dealId));
      expect(entry.isPurchaseMovement, isTrue);
      expect(await db.select(db.syncOutbox).get(), isEmpty);

      final otherLinks = await postedPurchaseDealsForParty(
        db,
        PartyId(otherParty),
        const ['Purchase confirmation: D-DSK-000002'],
      );
      expect(otherLinks, isEmpty);
      expect(purchaseDealNumberFromMemo('Payment made: D-DSK-000002'), isNull);

      await (db.update(db.purchases)
            ..where((purchase) => purchase.id.equals(purchaseId)))
          .write(const PurchasesCompanion(status: Value('reversed')));
      final reversedStatement = await ProjectionsService(db)
          .getPartyLedgerStatement(PartyId(supplier));
      expect(reversedStatement.entries.single.purchaseDealId, DealId(dealId));
    },
  );
}
