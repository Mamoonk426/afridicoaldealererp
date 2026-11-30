import 'dart:async';

import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Test client simulating the cloud events stream published by other devices.
class MockCloudPullClient implements CloudPullClient {
  final List<CloudSyncEvent> cloudStream = [];

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    var filtered = cloudStream.where((e) => e.dealerId == dealerId).toList();

    if (afterCursor != null && afterCursor.isNotEmpty) {
      final afterIdx = filtered.indexWhere((e) => e.cursor == afterCursor);
      if (afterIdx != -1) {
        filtered = filtered.sublist(afterIdx + 1);
      }
    }

    return filtered.take(limit).toList();
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('CT-080 Cloud Pull and Projection Replay Tests', () {
    late AppDatabase dbDevice1;
    late AppDatabase dbDevice2;
    late MockCloudPullClient mockCloud;
    late ControllableNetworkConnectivityService connectivity2;
    late CloudPullService pullServiceDevice2;
    late ProjectionsService projectionsDevice1;
    late ProjectionsService projectionsDevice2;
    const uuidService = UuidService();

    final supplierPartyId = uuidService.generatePartyId();
    final customerPartyId = uuidService.generatePartyId();
    final bankAccountId = uuidService.generateAccountId();
    const dealerId = 'dealer-quetta-01';

    setUp(() async {
      dbDevice1 = AppDatabase.forTesting(NativeDatabase.memory());
      dbDevice2 = AppDatabase.forTesting(NativeDatabase.memory());
      mockCloud = MockCloudPullClient();
      connectivity2 = ControllableNetworkConnectivityService(
        initialOnline: true,
      );
      projectionsDevice1 = ProjectionsService(dbDevice1);
      projectionsDevice2 = ProjectionsService(dbDevice2);

      pullServiceDevice2 = CloudPullService(
        db: dbDevice2,
        pullClient: mockCloud,
        projectionsService: projectionsDevice2,
        connectivityService: connectivity2,
      );

      // Pre-seed Master Data in both devices
      for (final db in [dbDevice1, dbDevice2]) {
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: supplierPartyId.value,
                dealerId: dealerId,
                name: 'Bolan Coal Mines',
                normalizedName: 'bolan coal mines',
                isSupplier: const Value(true),
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            );

        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: customerPartyId.value,
                dealerId: dealerId,
                name: 'Pioneer Cement Works',
                normalizedName: 'pioneer cement works',
                isCustomer: const Value(true),
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            );

        await db
            .into(db.bankAccounts)
            .insert(
              BankAccountsCompanion.insert(
                id: bankAccountId.value,
                dealerId: dealerId,
                accountType: 'BANK',
                accountLabel: 'Meezan Bank Quetta',
                createdAt: DateTime.now(),
              ),
            );
      }
    });

    tearDown(() async {
      await dbDevice1.close();
      await dbDevice2.close();
    });

    test('Cross-device convergence: pulling cloud stream converges projections without overwriting balances (ACCEPTANCE)', () async {
      // -----------------------------------------------------------------------
      // Step 1: Device 1 posts a Purchase of Rs. 1,400,000 from Supplier
      // -----------------------------------------------------------------------
      final purchaseOpId = uuidService.generateOperationId();
      final purchaseJeId = uuidService.generate();

      await dbDevice1
          .into(dbDevice1.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: purchaseJeId,
              operationId: purchaseOpId.value.toLowerCase(),
              accountingDate: '2026-10-29',
              memo: const Value('Purchase coal 40 MT from Bolan Mines'),
              createdAt: DateTime(2026, 10, 29, 10, 0),
            ),
          );

      // Debit Virtual Coal Inventory Rs. 1,400,000
      await dbDevice1
          .into(dbDevice1.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: purchaseJeId,
              accountType: 'asset',
              debitPaisa: const Value(140000000),
              creditPaisa: const Value(0),
              memo: const Value('Virtual Inventory Lot'),
            ),
          );

      // Credit Supplier Payable Rs. 1,400,000
      await dbDevice1
          .into(dbDevice1.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: purchaseJeId,
              partyId: Value(supplierPartyId.value.toLowerCase()),
              accountType: 'liability',
              debitPaisa: const Value(0),
              creditPaisa: const Value(140000000),
              memo: const Value('Supplier Payable'),
            ),
          );

      // -----------------------------------------------------------------------
      // Step 2: Device 1 posts a Payment to Supplier of Rs. 500,000
      // -----------------------------------------------------------------------
      final paymentOpId = uuidService.generateOperationId();
      final paymentJeId = uuidService.generate();

      await dbDevice1
          .into(dbDevice1.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: paymentJeId,
              operationId: paymentOpId.value.toLowerCase(),
              accountingDate: '2026-10-29',
              memo: const Value('Bank payment to Bolan Mines'),
              createdAt: DateTime(2026, 10, 29, 11, 0),
            ),
          );

      // Debit Supplier Payable Rs. 500,000
      await dbDevice1
          .into(dbDevice1.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: paymentJeId,
              partyId: Value(supplierPartyId.value.toLowerCase()),
              accountType: 'liability',
              debitPaisa: const Value(50000000),
              creditPaisa: const Value(0),
              memo: const Value('Supplier Payment Reduction'),
            ),
          );

      // Credit Bank Account Rs. 500,000
      await dbDevice1
          .into(dbDevice1.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: paymentJeId,
              accountId: Value(bankAccountId.value.toLowerCase()),
              accountType: 'asset',
              debitPaisa: const Value(0),
              creditPaisa: const Value(50000000),
              memo: const Value('Meezan Bank Outflow'),
            ),
          );

      // Verify Device 1 Projection for Supplier: -Rs. 900,000 (Dealer owes 900k)
      final dev1SupplierBal = await projectionsDevice1.getPartyBalance(
        supplierPartyId,
      );
      expect(
        dev1SupplierBal.signedNetBalance,
        equals(PkrAmount.fromRupees(-900000)),
      );

      // -----------------------------------------------------------------------
      // Step 3: Cloud receives published sync events from Device 1
      // -----------------------------------------------------------------------
      mockCloud.cloudStream.add(
        CloudSyncEvent(
          id: 'cloud-evt-1',
          operationId: purchaseOpId.value.toLowerCase(),
          dealerId: dealerId,
          aggregateType: 'DEAL',
          aggregateId: 'deal-001',
          eventType: 'DEAL_PURCHASE_CONFIRMED',
          payload: {
            'deal_id': 'deal-001',
            'supplier_id': supplierPartyId.value,
          },
          createdAt: DateTime(2026, 10, 29, 10, 0),
          cursor: 'cursor-001',
          journalEntry: CloudJournalEntryDto(
            id: purchaseJeId,
            operationId: purchaseOpId.value.toLowerCase(),
            accountingDate: '2026-10-29',
            memo: 'Purchase coal 40 MT from Bolan Mines',
            lines: [
              CloudJournalLineDto(
                id: 'jl-101',
                accountType: 'asset',
                debitPaisa: 140000000,
                creditPaisa: 0,
                memo: 'Virtual Inventory Lot',
              ),
              CloudJournalLineDto(
                id: 'jl-102',
                partyId: supplierPartyId.value.toLowerCase(),
                accountType: 'liability',
                debitPaisa: 0,
                creditPaisa: 140000000,
                memo: 'Supplier Payable',
              ),
            ],
          ),
        ),
      );

      mockCloud.cloudStream.add(
        CloudSyncEvent(
          id: 'cloud-evt-2',
          operationId: paymentOpId.value.toLowerCase(),
          dealerId: dealerId,
          aggregateType: 'PAYMENT_VOUCHER',
          aggregateId: 'pv-001',
          eventType: 'PAYMENT_MADE',
          payload: {
            'voucher_id': 'pv-001',
            'account_id': bankAccountId.value,
            'party_id': supplierPartyId.value,
            'amount_paisa': 50000000,
          },
          createdAt: DateTime(2026, 10, 29, 11, 0),
          cursor: 'cursor-002',
          journalEntry: CloudJournalEntryDto(
            id: paymentJeId,
            operationId: paymentOpId.value.toLowerCase(),
            accountingDate: '2026-10-29',
            memo: 'Bank payment to Bolan Mines',
            lines: [
              CloudJournalLineDto(
                id: 'jl-201',
                partyId: supplierPartyId.value.toLowerCase(),
                accountType: 'liability',
                debitPaisa: 50000000,
                creditPaisa: 0,
                memo: 'Supplier Payment Reduction',
              ),
              CloudJournalLineDto(
                id: 'jl-202',
                accountId: bankAccountId.value.toLowerCase(),
                accountType: 'asset',
                debitPaisa: 0,
                creditPaisa: 50000000,
                memo: 'Meezan Bank Outflow',
              ),
            ],
          ),
        ),
      );

      // -----------------------------------------------------------------------
      // Step 4: Device 2 has an independent local transaction for Customer Q
      // -----------------------------------------------------------------------
      // Customer Q has an advance receipt of Rs. 300,000 on Device 2
      final dev2LocalOpId = uuidService.generateOperationId();
      final dev2LocalJeId = uuidService.generate();
      await dbDevice2
          .into(dbDevice2.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: dev2LocalJeId,
              operationId: dev2LocalOpId.value.toLowerCase(),
              accountingDate: '2026-10-29',
              memo: const Value('Customer advance receipt'),
              createdAt: DateTime(2026, 10, 29, 9, 30),
            ),
          );
      await dbDevice2
          .into(dbDevice2.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: uuidService.generate(),
              entryId: dev2LocalJeId,
              partyId: Value(customerPartyId.value.toLowerCase()),
              accountType: 'liability',
              debitPaisa: const Value(0),
              creditPaisa: const Value(30000000), // Customer advance credit
            ),
          );

      // Prior to pull on Device 2:
      // Supplier P balance is 0
      // Customer Q balance is -Rs. 300,000
      final preSupplierBalDev2 = await projectionsDevice2.getPartyBalance(
        supplierPartyId,
      );
      expect(
        preSupplierBalDev2.signedNetBalance,
        equals(const PkrAmount.zero()),
      );

      final preCustomerBalDev2 = await projectionsDevice2.getPartyBalance(
        customerPartyId,
      );
      expect(
        preCustomerBalDev2.signedNetBalance,
        equals(PkrAmount.fromRupees(-300000)),
      );

      // -----------------------------------------------------------------------
      // Step 5: Device 2 pulls events from cloud via CloudPullService
      // -----------------------------------------------------------------------
      final pullResult = await pullServiceDevice2.pullAndReplay(
        dealerId: dealerId,
      );

      expect(pullResult.isSuccess, isTrue);
      expect(pullResult.eventsPulled, equals(2));
      expect(pullResult.eventsApplied, equals(2));
      expect(pullResult.eventsSkippedDuplicate, equals(0));
      expect(pullResult.lastCursor, equals('cursor-002'));

      // -----------------------------------------------------------------------
      // VERIFY ACCEPTANCE CRITERION:
      // 1. Cross-Device Convergence: Supplier P's projection on Device 2 converges exactly to Device 1 (-Rs. 900,000)
      // -----------------------------------------------------------------------
      final postSupplierBalDev2 = await projectionsDevice2.getPartyBalance(
        supplierPartyId,
      );
      expect(
        postSupplierBalDev2.signedNetBalance,
        equals(PkrAmount.fromRupees(-900000)),
      );
      expect(
        postSupplierBalDev2.signedNetBalance,
        equals(dev1SupplierBal.signedNetBalance),
      );

      // 2. NO ABSOLUTE BALANCES OVERWRITTEN:
      // Customer Q's local balance on Device 2 is completely unmolested at -Rs. 300,000
      final postCustomerBalDev2 = await projectionsDevice2.getPartyBalance(
        customerPartyId,
      );
      expect(
        postCustomerBalDev2.signedNetBalance,
        equals(PkrAmount.fromRupees(-300000)),
      );

      // 3. Meezan Bank Account balance on Device 2 derived from credit lines:
      final bankBalDev2 = await projectionsDevice2.getAccountBalance(
        bankAccountId,
      );
      expect(bankBalDev2.currentBalance, equals(PkrAmount.fromRupees(-500000)));

      // 4. Watermark tracking updated on Device 2
      final watermarkDev2 = await pullServiceDevice2.getPullWatermark();
      expect(watermarkDev2, isNotNull);
      expect(watermarkDev2!.streamName, equals('cloud_pull'));
      expect(watermarkDev2.lastCursor, equals('cursor-002'));
      expect(
        watermarkDev2.lastAckOperationId,
        equals(paymentOpId.value.toLowerCase()),
      );

      // -----------------------------------------------------------------------
      // Step 6: Subsequent pull without new events reports 0 applied
      // -----------------------------------------------------------------------
      final secondPull = await pullServiceDevice2.pullAndReplay(
        dealerId: dealerId,
      );
      expect(secondPull.eventsPulled, equals(0));
      expect(secondPull.eventsApplied, equals(0));

      // -----------------------------------------------------------------------
      // Step 7: Idempotent replay: if pull stream is replayed from the beginning,
      // local inbox_dedup prevents duplicate postings and balance remains identical
      // -----------------------------------------------------------------------
      // Force pull client to return all events regardless of cursor
      final replayEvents = await mockCloud.pullEvents(
        dealerId: dealerId,
        afterCursor: null,
      );
      expect(replayEvents.length, equals(2));

      // Reset watermark cursor to null to force re-evaluation of stream
      await (dbDevice2.update(dbDevice2.syncWatermarks)
            ..where((tbl) => tbl.streamName.equals('cloud_pull')))
          .write(const SyncWatermarksCompanion(lastCursor: Value(null)));

      final replayResult = await pullServiceDevice2.pullAndReplay(
        dealerId: dealerId,
      );
      expect(replayResult.eventsPulled, equals(2));
      expect(replayResult.eventsApplied, equals(0)); // 0 applied!
      expect(
        replayResult.eventsSkippedDuplicate,
        equals(2),
      ); // Both skipped as duplicates!

      // Supplier P balance remains strictly -Rs. 900,000 without double-counting!
      final replaySupplierBal = await projectionsDevice2.getPartyBalance(
        supplierPartyId,
      );
      expect(
        replaySupplierBal.signedNetBalance,
        equals(PkrAmount.fromRupees(-900000)),
      );
    });

    test('sale reversal event converges deal, sale, and inventory state on the second device', () async {
      const dealId = 'deal-reversal-sync';
      const saleId = 'sale-reversal-sync';
      final originalOperationId = uuidService.generateOperationId().value;
      final reversalOperationId = uuidService.generateOperationId().value;
      final originalJournalId = uuidService.generate();
      final now = DateTime(2026, 11, 10, 10);

      await dbDevice2
          .into(dbDevice2.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId,
              dealerId: dealerId,
              dealNumber: 'D-MOB-000010',
              devicePrefix: 'MOB',
              localSequence: 10,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
              closedAt: Value(now),
            ),
          );
      await dbDevice2
          .into(dbDevice2.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'purchase-reversal-sync',
              dealId: dealId,
              supplierPartyId: supplierPartyId.value,
              purchaseDate: '2026-11-09',
              purchasedWeightKg: 10000,
              ratePaisaPerMt: 3000000,
              totalAmountPaisa: 30000000,
              status: 'posted',
              createdAt: now,
            ),
          );
      await dbDevice2
          .into(dbDevice2.sales)
          .insert(
            SalesCompanion.insert(
              id: saleId,
              operationId: Value(originalOperationId),
              dealId: dealId,
              customerPartyId: customerPartyId.value,
              saleDate: '2026-11-10',
              soldWeightKg: 10000,
              ratePaisaPerMt: 4000000,
              totalAmountPaisa: 40000000,
              status: 'finalized',
              paymentStatus: 'unpaid',
              createdAt: now,
            ),
          );
      await dbDevice2
          .into(dbDevice2.virtualInventoryLots)
          .insert(
            VirtualInventoryLotsCompanion.insert(
              id: 'lot-reversal-sync',
              dealId: dealId,
              weightKg: 10000,
              costBasisPaisa: 30000000,
              isReleased: const Value(true),
              releasedAt: Value(now),
              cogsAmountPaisa: const Value(30000000),
              createdAt: now,
            ),
          );
      await dbDevice2
          .into(dbDevice2.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: originalJournalId,
              operationId: originalOperationId,
              accountingDate: '2026-11-10',
              memo: const Value('Original sale'),
              createdAt: now,
            ),
          );

      mockCloud.cloudStream.add(
        CloudSyncEvent(
          id: 'event-reversal-sync',
          operationId: reversalOperationId,
          dealerId: dealerId,
          aggregateType: 'deal',
          aggregateId: dealId,
          eventType: 'FINANCIAL_REVERSAL_POSTED',
          payload: {
            'original_entry_id': originalJournalId,
            'original_operation_id': originalOperationId,
            'reason': 'Customer sale cancelled by agreement',
            'domain_target_type': 'sale',
            'domain_target_id': saleId,
            'deal_id': dealId,
            'deal_number': 'D-MOB-000010',
            'has_replacement': false,
          },
          createdAt: now.add(const Duration(hours: 1)),
          cursor: 'cursor-reversal-sync',
          journalEntry: CloudJournalEntryDto(
            id: uuidService.generate(),
            operationId: reversalOperationId,
            accountingDate: '2026-11-10',
            memo: 'Reversal of sale',
            reversalOfEntryId: originalJournalId,
            lines: const [
              CloudJournalLineDto(
                id: 'reversal-line-1',
                accountType: 'revenue',
                debitPaisa: 40000000,
                creditPaisa: 0,
              ),
              CloudJournalLineDto(
                id: 'reversal-line-2',
                accountType: 'asset',
                debitPaisa: 0,
                creditPaisa: 40000000,
              ),
            ],
          ),
        ),
      );

      final result = await pullServiceDevice2.pullAndReplay(dealerId: dealerId);
      expect(result.isSuccess, isTrue);
      expect(result.eventsApplied, 1);

      final deal = await dbDevice2.select(dbDevice2.deals).getSingle();
      final sale = await dbDevice2.select(dbDevice2.sales).getSingle();
      final lot = await dbDevice2
          .select(dbDevice2.virtualInventoryLots)
          .getSingle();
      expect(deal.status, 'reversed');
      expect(deal.isReversed, isTrue);
      expect(deal.reversalReason, 'Customer sale cancelled by agreement');
      expect(sale.status, 'reversed');
      expect(lot.isReleased, isFalse);
      expect(lot.releasedAt, isNull);
      expect(lot.cogsAmountPaisa, isNull);
    });

    test(
      'repairs a previously processed legacy reversal without new journals',
      () async {
        // Historical replay still uses valid domain UUIDs. Local/cloud
        // journal IDs intentionally differ to verify operation-based matching.
        const dealId = 'e0000000-0000-4000-8000-000000000012';
        const saleId = 'e0000000-0000-4000-8000-000000000013';
        const originalOp = 'e0000000-0000-4000-8000-000000000014';
        const reversalOp = 'e0000000-0000-4000-8000-000000000015';
        const localOriginal = 'local-original-journal';
        const localReversal = 'local-reversal-journal';
        final now = DateTime(2026, 11, 10);
        await dbDevice2
            .into(dbDevice2.deals)
            .insert(
              DealsCompanion.insert(
                id: dealId,
                dealerId: dealerId,
                dealNumber: 'D-DSK-000012',
                devicePrefix: 'DSK',
                localSequence: 12,
                status: 'completed',
                createdAt: now,
                updatedAt: now,
                closedAt: Value(now),
              ),
            );
        await dbDevice2
            .into(dbDevice2.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'legacy-purchase',
                dealId: dealId,
                supplierPartyId: supplierPartyId.value,
                purchaseDate: '2026-11-10',
                purchasedWeightKg: 20000,
                ratePaisaPerMt: 3500000,
                totalAmountPaisa: 70000000,
                status: 'posted',
                createdAt: now,
              ),
            );
        await dbDevice2
            .into(dbDevice2.sales)
            .insert(
              SalesCompanion.insert(
                id: saleId,
                operationId: const Value(originalOp),
                dealId: dealId,
                customerPartyId: customerPartyId.value,
                saleDate: '2026-11-10',
                soldWeightKg: 18200,
                ratePaisaPerMt: 4800000,
                totalAmountPaisa: 87360000,
                status: 'finalized',
                paymentStatus: 'unpaid',
                createdAt: now,
              ),
            );
        await dbDevice2
            .into(dbDevice2.virtualInventoryLots)
            .insert(
              VirtualInventoryLotsCompanion.insert(
                id: 'legacy-lot',
                dealId: dealId,
                weightKg: 20000,
                costBasisPaisa: 70000000,
                isReleased: const Value(true),
                releasedAt: Value(now),
                cogsAmountPaisa: const Value(70000000),
                createdAt: now,
              ),
            );

        final originalLines = [
          CloudJournalLineDto(
            id: 'remote-original-1',
            partyId: customerPartyId.value,
            accountType: 'asset',
            debitPaisa: 87360000,
            creditPaisa: 0,
          ),
          const CloudJournalLineDto(
            id: 'remote-original-2',
            accountType: 'revenue',
            debitPaisa: 0,
            creditPaisa: 87360000,
          ),
          const CloudJournalLineDto(
            id: 'remote-original-3',
            accountType: 'expense',
            debitPaisa: 70000000,
            creditPaisa: 0,
          ),
          const CloudJournalLineDto(
            id: 'remote-original-4',
            accountType: 'asset',
            debitPaisa: 0,
            creditPaisa: 70000000,
          ),
        ];
        final inverseLines = [
          for (final line in originalLines)
            CloudJournalLineDto(
              id: 'inverse-${line.id}',
              accountId: line.accountId,
              partyId: line.partyId,
              accountType: line.accountType,
              debitPaisa: line.creditPaisa,
              creditPaisa: line.debitPaisa,
            ),
        ];
        for (final (id, op, lines, parent) in [
          (localOriginal, originalOp, originalLines, null),
          (localReversal, reversalOp, inverseLines, localOriginal),
        ]) {
          await dbDevice2
              .into(dbDevice2.journalEntries)
              .insert(
                JournalEntriesCompanion.insert(
                  id: id,
                  operationId: op,
                  accountingDate: '2026-11-10',
                  reversalOfEntryId: Value(parent),
                  createdAt: now,
                ),
              );
          for (final line in lines) {
            await dbDevice2
                .into(dbDevice2.journalLines)
                .insert(
                  JournalLinesCompanion.insert(
                    id: 'local-${line.id}',
                    entryId: id,
                    accountId: Value(line.accountId),
                    partyId: Value(line.partyId),
                    accountType: line.accountType,
                    debitPaisa: Value(line.debitPaisa),
                    creditPaisa: Value(line.creditPaisa),
                  ),
                );
          }
          await dbDevice2
              .into(dbDevice2.inboxDedup)
              .insert(
                InboxDedupCompanion.insert(operationId: op, processedAt: now),
              );
        }

        mockCloud.cloudStream.addAll([
          CloudSyncEvent(
            id: 'legacy-original-event',
            operationId: originalOp,
            dealerId: dealerId,
            aggregateType: 'deal',
            aggregateId: dealId,
            eventType: 'SALE_FINALIZED',
            payload: const {'deal_id': dealId, 'sale_id': saleId},
            createdAt: now,
            cursor: 'legacy-original-cursor',
            journalEntry: CloudJournalEntryDto(
              id: 'remote-original-journal',
              operationId: originalOp,
              accountingDate: '2026-11-10',
              lines: originalLines,
            ),
          ),
          CloudSyncEvent(
            id: 'legacy-reversal-event',
            operationId: reversalOp,
            dealerId: dealerId,
            aggregateType: 'journal_entry',
            aggregateId: localOriginal,
            eventType: 'FINANCIAL_REVERSAL_POSTED',
            payload: const {
              'original_operation_id': originalOp,
              'original_entry_id': localOriginal,
              'has_replacement': false,
              'reason': 'Wrong data entry',
            },
            createdAt: now,
            cursor: 'legacy-reversal-cursor',
            journalEntry: CloudJournalEntryDto(
              id: 'remote-reversal-journal',
              operationId: reversalOp,
              accountingDate: '2026-11-10',
              reversalOfEntryId: 'remote-original-journal',
              lines: inverseLines,
            ),
          ),
        ]);
        await dbDevice2
            .into(dbDevice2.syncWatermarks)
            .insert(
              SyncWatermarksCompanion.insert(
                streamName: 'cloud_pull',
                lastCursor: const Value('legacy-reversal-cursor'),
                updatedAt: now,
              ),
            );

        expect(
          (await projectionsDevice2.getBusinessProfitAndLoss())
              .grossProfit
              .paisa,
          17360000,
        );
        final journalBefore = await dbDevice2
            .select(dbDevice2.journalEntries)
            .get();
        final linesBefore = await dbDevice2
            .select(dbDevice2.journalLines)
            .get();
        final result = await pullServiceDevice2.pullAndReplay(
          dealerId: dealerId,
        );
        expect(result.isSuccess, isTrue, reason: result.errorMessage);
        expect(result.eventsApplied, 0);
        expect(
          (await dbDevice2.select(dbDevice2.sales).getSingle()).status,
          'reversed',
        );
        expect(
          (await dbDevice2.select(dbDevice2.deals).getSingle()).status,
          'reversed',
        );
        expect(
          (await dbDevice2.select(dbDevice2.virtualInventoryLots).getSingle())
              .isReleased,
          isFalse,
        );
        expect(
          (await projectionsDevice2.getBusinessProfitAndLoss())
              .grossProfit
              .paisa,
          0,
        );
        expect(
          await dbDevice2.select(dbDevice2.journalEntries).get(),
          journalBefore,
        );
        expect(
          await dbDevice2.select(dbDevice2.journalLines).get(),
          linesBefore,
        );
        expect(
          await pullServiceDevice2.repairHistoricalDealReversals(
            dealerId: dealerId,
          ),
          0,
        );
      },
    );

    test(
      'offline pull returns offline status without mutating watermark',
      () async {
        connectivity2.setOnline(false);

        final result = await pullServiceDevice2.pullAndReplay(
          dealerId: dealerId,
        );
        expect(result.isSuccess, isFalse);
        expect(result.errorMessage, contains('offline'));

        final watermark = await pullServiceDevice2.getPullWatermark();
        expect(watermark, isNull);
      },
    );

    test('overlapping pullAndReplay call during in-flight pull does not start another', () async {
      final firstStarted = Completer<void>();
      final releaseFirst = Completer<List<CloudSyncEvent>>();
      var pullClientCalls = 0;
      var blockNextCall = false;

      final blockingClient = _BlockingPullClient(
        onPull: () {
          pullClientCalls++;
          if (blockNextCall) {
            blockNextCall = false;
            firstStarted.complete();
            return releaseFirst.future;
          }
          return Future.value(const []);
        },
      );

      final guardedPullService = CloudPullService(
        db: dbDevice2,
        pullClient: blockingClient,
        projectionsService: projectionsDevice2,
        connectivityService: connectivity2,
      );

      // Warm up initial dealer reconciliation audit so subsequent pulls perform 1 pullEvents call
      await guardedPullService.pullAndReplay(dealerId: dealerId);
      pullClientCalls = 0;
      blockNextCall = true;

      final firstPull = guardedPullService.pullAndReplay(dealerId: dealerId);
      await firstStarted.future;
      expect(guardedPullService.isPulling, isTrue);

      // Second call while first pull is still in flight must reuse without starting another pull
      final secondPull = guardedPullService.pullAndReplay(dealerId: dealerId);
      expect(identical(firstPull, secondPull), isTrue);
      expect(pullClientCalls, equals(1));

      releaseFirst.complete(const []);
      final results = await Future.wait([firstPull, secondPull]);
      expect(results[0].isSuccess, isTrue);
      expect(results[1].isSuccess, isTrue);
      expect(pullClientCalls, equals(1));
      expect(guardedPullService.isPulling, isFalse);

      // Once completed, a subsequent call runs normally
      final thirdResult = await guardedPullService.pullAndReplay(
        dealerId: dealerId,
      );
      expect(thirdResult.isSuccess, isTrue);
      expect(pullClientCalls, equals(2));
    });
  });
}

class _BlockingPullClient implements CloudPullClient {
  _BlockingPullClient({required this.onPull});

  final Future<List<CloudSyncEvent>> Function() onPull;

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) => onPull();
}
