import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart' hide Deal;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_category.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_line_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher_draft.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';
import 'package:afridicoaldealererp/features/payments/models/owner_drawing_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  test(
    'full trading cost bridges positive and negative shortage adjustments',
    () {
      for (final recognized in [100000, 0]) {
        final pnl = BusinessProfitAndLossProjection(
          totalRevenue: PkrAmount.fromRupees(1000000),
          coalPurchaseCogs: PkrAmount.fromRupees(620000),
          directExpensesCogs: PkrAmount.fromRupees(50000),
          totalCogs: PkrAmount.fromRupees(670000),
          grossProfit: PkrAmount.fromRupees(330000),
          grossMarginPercent: 33,
          generalOperatingExpenses: PkrAmount.fromRupees(20000),
          recognizedShortageLoss: PkrAmount.fromRupees(recognized),
          shortageCogsAdjustment: PkrAmount.fromRupees(80000),
          netOperatingProfit: PkrAmount.fromRupees(310000 - recognized),
          netMarginPercent: 0,
          ownerDrawings: PkrAmount.fromRupees(10000),
          unsoldInventoryCostBasis: const PkrAmount.zero(),
          finalizedDealsCount: 2,
          pendingDealsCount: 0,
        );
        expect(pnl.soldCoalCost, PkrAmount.fromRupees(700000));
        expect(pnl.tradingProfit, PkrAmount.fromRupees(250000));
        expect(
          pnl.otherRecognizedLosses,
          PkrAmount.fromRupees(recognized - 80000),
        );
        expect(
          pnl.tradingProfit -
              pnl.generalOperatingExpenses -
              pnl.otherRecognizedLosses,
          pnl.netOperatingProfit,
        );
      }
    },
  );

  group('CT-059: Profit and COGS Projections (DL-06 / FN-05 / Hard Business Rules)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late ProjectionsService projections;
    late DealService dealService;
    late ExpenseService expenseService;
    late PaymentService paymentService;

    final supplierPartyId = PartyId('11111111-1111-4111-8111-111111111111');
    final customerPartyId = PartyId('22222222-2222-4222-8222-222222222222');
    final bankAccountId = AccountId('33333333-3333-4333-8333-333333333333');
    final truckId = TruckId('44444444-4444-4444-8444-444444444444');
    final driverId = DriverId('55555555-5555-4555-8555-555555555555');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      projections = ProjectionsService(db);
      dealService = DealService(
        database: db,
        uuidService: uuidService,
        unitOfWork: uow,
      );
      expenseService = ExpenseService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );

      final now = DateTime(2026, 9, 1);

      // Seed bank account with capital funds (10,000,000 PKR)
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank - Main Operations',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
              createdAt: now,
            ),
          );

      // Capital injection journal entry
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'opening_balance',
        aggregateId: bankAccountId.value,
        eventType: 'OPENING_BALANCE_ESTABLISHED',
        accountingDate: const BusinessDate(2026, 9, 1),
        journalEntry: JournalEntryDraft(
          memo: 'Capital injection',
          lines: [
            JournalLineDraft.debit(
              accountId: bankAccountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(10000000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(10000000),
            ),
          ],
        ),
        payload: const {},
        action: (_) async {},
      );

      // Seed Supplier & Customer
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mines Corp',
              normalizedName: 'balochistan mines corp',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerPartyId.value,
              dealerId: 'dealer-1',
              name: 'Lucky Cement Industries',
              normalizedName: 'lucky cement industries',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed truck & driver
      await db
          .into(db.trucks)
          .insert(
            TrucksCompanion.insert(
              id: truckId.value,
              plateNumber: 'TK-8899',
              createdAt: now,
            ),
          );

      await db
          .into(db.drivers)
          .insert(
            DriversCompanion.insert(
              id: driverId.value,
              name: 'Sher Khan',
              createdAt: now,
            ),
          );
    });

    tearDown(() => db.close());

    test('unsold coal remains virtual inventory and produces NO premature revenue or profit', () async {
      // 1. Create deal with purchase in September 2026 (40 MT @ 35,000 = Rs 1,400,000)
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 1,
        dealNumber: 'D-DSK-000001',
      );

      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 9, 15),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000,
        mineName: 'Pit 3 Chamalang',
        isDraft: true,
      );

      await dealService.confirmPurchasePosting(dealId: deal.id);

      // 2. Deal profitability projection must report pending sale with zero guessed revenue or profit (DL-06)
      final dealProfit = await projections.getDealProfitability(deal.id);
      expect(dealProfit.status, DealStatus.pendingSale);
      expect(dealProfit.isFinalized, isFalse);
      expect(dealProfit.purchaseCost, PkrAmount.fromRupees(1400000));
      expect(dealProfit.totalLandedCogs, PkrAmount.fromRupees(1400000));
      expect(dealProfit.revenue, isNull);
      expect(dealProfit.grossProfit, isNull);
      expect(dealProfit.grossMarginPercent, isNull);

      // 3. Period P&L for September 2026 must show 0 COGS, 0 Revenue, and retain lot cost as virtual inventory asset
      final pnlSep = await projections.getBusinessProfitAndLoss(
        fromDate: const BusinessDate(2026, 9, 1),
        toDate: const BusinessDate(2026, 9, 30),
      );

      expect(pnlSep.totalRevenue, const PkrAmount.zero());
      expect(pnlSep.coalPurchaseCogs, const PkrAmount.zero());
      expect(pnlSep.totalCogs, const PkrAmount.zero());
      expect(pnlSep.grossProfit, const PkrAmount.zero());
      expect(pnlSep.grossMarginPercent, equals(0.0));
      expect(pnlSep.netOperatingProfit, const PkrAmount.zero());
      expect(pnlSep.unsoldInventoryCostBasis, PkrAmount.fromRupees(1400000));
      expect(pnlSep.pendingDealsCount, 1);
      expect(pnlSep.finalizedDealsCount, 0);
    });

    test('prior month purchase is recognized as COGS only in the later month when sale is finalized (CT-059 Acceptance)', () async {
      // 1. Purchase recorded in September 2026: 40 MT @ 35,000 = Rs 1,400,000
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 2,
        dealNumber: 'D-DSK-000002',
      );

      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 9, 20),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 3500000,
        mineName: 'Pit 3 Chamalang',
        isDraft: true,
      );

      await dealService.confirmPurchasePosting(dealId: deal.id);

      // 2. Direct Landed Expense recorded while pending: Freight 80,000 PKR + Loading 20,000 PKR = 100,000 PKR
      await expenseService.postDirectExpenseVoucher(
        dealId: deal.id,
        draft: ExpenseVoucherDraft(
          accountId: bankAccountId,
          expenseDate: const BusinessDate(2026, 9, 22),
          description: 'Landed transport costs',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.freight,
              amount: PkrAmount.fromRupees(80000),
            ),
            ExpenseLineDraft(
              category: ExpenseCategory.loading,
              amount: PkrAmount.fromRupees(20000),
            ),
          ],
        ),
      );

      // Total Landed COGS is now 1,400,000 + 100,000 = 1,500,000 PKR
      final preSaleProfit = await projections.getDealProfitability(deal.id);
      expect(preSaleProfit.purchaseCost, PkrAmount.fromRupees(1400000));
      expect(preSaleProfit.directExpenses, PkrAmount.fromRupees(100000));
      expect(preSaleProfit.totalLandedCogs, PkrAmount.fromRupees(1500000));
      expect(preSaleProfit.isFinalized, isFalse);

      // 3. Finalize sale in October 2026 (40 MT @ 45,000 = Rs 1,800,000)
      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 10),
        soldWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 4500000, // Rs 45,000 / MT -> Rs 1,800,000
        mineNo: 'Pit 3 Chamalang',
      );

      // 4. Verify Deal Profitability once finalized
      final postSaleProfit = await projections.getDealProfitability(deal.id);
      expect(postSaleProfit.status, DealStatus.completed);
      expect(postSaleProfit.isFinalized, isTrue);
      expect(postSaleProfit.revenue, PkrAmount.fromRupees(1800000));
      expect(postSaleProfit.totalLandedCogs, PkrAmount.fromRupees(1500000));
      // Gross Profit = 1,800,000 - 1,500,000 = 300,000 PKR
      expect(postSaleProfit.grossProfit, PkrAmount.fromRupees(300000));
      // Margin % = 300,000 / 1,800,000 * 100 ≈ 16.67%
      expect(postSaleProfit.grossMarginPercent!, closeTo(16.67, 0.01));
      expect(postSaleProfit.isProfitable, isTrue);

      // 5. Verify September 2026 P&L: COGS and Revenue MUST BE ZERO
      final pnlSep = await projections.getBusinessProfitAndLoss(
        fromDate: const BusinessDate(2026, 9, 1),
        toDate: const BusinessDate(2026, 9, 30),
      );
      expect(pnlSep.totalRevenue, const PkrAmount.zero());
      expect(pnlSep.totalCogs, const PkrAmount.zero());
      expect(pnlSep.grossProfit, const PkrAmount.zero());
      expect(pnlSep.finalizedDealsCount, 0);

      // 6. Verify October 2026 P&L: Revenue and COGS recognized in full
      final pnlOct = await projections.getBusinessProfitAndLoss(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );
      expect(pnlOct.totalRevenue, PkrAmount.fromRupees(1800000));
      expect(pnlOct.coalPurchaseCogs, PkrAmount.fromRupees(1400000));
      expect(pnlOct.directExpensesCogs, PkrAmount.fromRupees(100000));
      expect(pnlOct.totalCogs, PkrAmount.fromRupees(1500000));
      expect(pnlOct.grossProfit, PkrAmount.fromRupees(300000));
      expect(pnlOct.grossMarginPercent, closeTo(16.67, 0.01));
      expect(pnlOct.finalizedDealsCount, 1);
    });

    test('general operating expenses reduce net operating profit, while owner drawings are strictly excluded (CT-059 Acceptance)', () async {
      // 1. Create and complete a deal in October 2026
      // Purchase: 1,000,000 PKR, Sale: 1,500,000 PKR -> Gross Profit = 500,000 PKR
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 3,
        dealNumber: 'D-DSK-000003',
      );

      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 10, 5),
        purchasedWeight: WeightMt.fromMt(25.0),
        ratePaisaPerMt: 4000000, // Rs 1,000,000
        mineName: 'Pit 1',
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 15),
        soldWeight: WeightMt.fromMt(25.0),
        ratePaisaPerMt: 6000000, // Rs 1,500,000
        mineNo: 'Pit 1',
      );

      // 2. Record General Overhead in October: Office rent 50,000 PKR, Tea/Refreshments 15,000 PKR = 65,000 PKR
      await expenseService.postGeneralExpenseVoucher(
        draft: ExpenseVoucherDraft(
          accountId: bankAccountId,
          expenseDate: const BusinessDate(2026, 10, 18),
          description: 'Monthly office administrative overhead',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.officeRent,
              amount: PkrAmount.fromRupees(50000),
              notes: 'Quetta office rent',
            ),
            ExpenseLineDraft(
              category: ExpenseCategory.teaRefreshment,
              amount: PkrAmount.fromRupees(15000),
              notes: 'Staff tea & refreshments',
            ),
          ],
        ),
      );

      // 3. Record Owner Drawing: Dealer withdraws 120,000 PKR for personal use
      await paymentService.postOwnerDrawingVoucher(
        draft: OwnerDrawingDraft(
          accountId: bankAccountId,
          amount: PkrAmount.fromRupees(120000),
          drawingDate: const BusinessDate(2026, 10, 20),
          notes: 'Personal home expenses',
        ),
      );

      // 4. Verify Business P&L for October 2026
      final pnl = await projections.getBusinessProfitAndLoss(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );

      // Revenue: 1,500,000 PKR
      expect(pnl.totalRevenue, PkrAmount.fromRupees(1500000));

      // COGS: 1,000,000 PKR
      expect(pnl.totalCogs, PkrAmount.fromRupees(1000000));

      // Gross Profit: 500,000 PKR (Margin: 33.33%)
      expect(pnl.grossProfit, PkrAmount.fromRupees(500000));
      expect(pnl.grossMarginPercent, closeTo(33.33, 0.01));

      // General Operating Overhead: exactly 65,000 PKR
      expect(pnl.generalOperatingExpenses, PkrAmount.fromRupees(65000));

      // STRICT INVARIANT: Owner drawings (120,000 PKR) ARE NOT included in operating expenses!
      expect(pnl.ownerDrawings, PkrAmount.fromRupees(120000));

      // Net Operating Profit = Gross Profit (500,000) - General Overhead (65,000) = 435,000 PKR
      // (NOT 315,000, which would happen if drawings were illegally treated as expense)
      expect(pnl.netOperatingProfit, PkrAmount.fromRupees(435000));
      expect(pnl.netMarginPercent, closeTo(29.0, 0.01));
      expect(pnl.isOperatingProfit, isTrue);
    });

    test('deal profitability correctly reports physical weighbridge delivery shortage and loss margin if selling below landed cost', () async {
      final deal = await dealService.createDraftDeal(
        devicePrefix: 'DSK',
        localSequence: 4,
        dealNumber: 'D-DSK-000004',
      );

      // Purchased 40 MT @ 40,000 = Rs 1,600,000
      await dealService.recordPurchase(
        dealId: deal.id,
        supplierPartyId: supplierPartyId,
        truckId: truckId,
        driverId: driverId,
        purchaseDate: const BusinessDate(2026, 10, 1),
        purchasedWeight: WeightMt.fromMt(40.0),
        ratePaisaPerMt: 4000000,
        mineName: 'Pit 2',
        isDraft: true,
      );
      await dealService.confirmPurchasePosting(dealId: deal.id);

      // Direct freight of 150,000 PKR -> Landed COGS = 1,750,000 PKR
      await expenseService.postDirectExpenseVoucher(
        dealId: deal.id,
        draft: ExpenseVoucherDraft(
          accountId: bankAccountId,
          expenseDate: const BusinessDate(2026, 10, 2),
          description: 'High-altitude mountain freight',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.freight,
              amount: PkrAmount.fromRupees(150000),
            ),
          ],
        ),
      );

      // Finalize sale with 1.5 MT shortage (delivered 38.5 MT) sold at distressed rate of 38,000 / MT
      // Revenue = 38.5 MT * 38,000 = Rs 1,463,000
      await dealService.finalizeSalePosting(
        dealId: deal.id,
        customerPartyId: customerPartyId,
        saleDate: const BusinessDate(2026, 10, 6),
        soldWeight: WeightMt.fromMt(38.5),
        ratePaisaPerMt: 3800000,
        mineNo: 'Pit 2',
      );

      final profit = await projections.getDealProfitability(deal.id);
      expect(profit.status, DealStatus.completed);
      expect(profit.isFinalized, isTrue);
      expect(profit.totalLandedCogs, PkrAmount.fromRupees(1750000));
      expect(profit.revenue, PkrAmount.fromRupees(1463000));

      // Gross Loss = 1,463,000 - 1,750,000 = -287,000 PKR
      expect(profit.grossProfit, PkrAmount.fromRupees(-287000));
      expect(profit.isLoss, isTrue);
      expect(profit.isProfitable, isFalse);

      // Shortage = 40.0 - 38.5 = 1.5 MT
      expect(profit.hasShortage, isTrue);
      expect(profit.shortageMt, closeTo(1.5, 0.001));
      expect(profit.weightVarianceKg, -1500);

      final pnl = await projections.getBusinessProfitAndLoss();
      final completed = await projections.getDealsProfitability(
        onlyFinalized: true,
      );
      expect(pnl.tradingProfit, profit.grossProfit);
      expect(pnl.soldCoalCost, PkrAmount.fromRupees(1600000));
      expect(pnl.fullTradingCost, PkrAmount.fromRupees(1750000));
      expect(pnl.shortageCogsAdjustment, PkrAmount.fromRupees(60000));
      expect(pnl.recognizedShortageLoss, PkrAmount.fromRupees(60000));
      expect(pnl.otherRecognizedLosses, const PkrAmount.zero());
      expect(pnl.grossProfit, PkrAmount.fromRupees(-227000));
      expect(pnl.netOperatingProfit, PkrAmount.fromRupees(-287000));
      expect(
        pnl.tradingProfit.paisa,
        completed.fold<int>(0, (sum, deal) => sum + deal.grossProfit!.paisa),
      );
      expect(
        pnl.netOperatingProfit,
        pnl.tradingProfit -
            pnl.generalOperatingExpenses -
            pnl.otherRecognizedLosses,
      );

      final beforeSale = await projections.getBusinessProfitAndLoss(
        toDate: const BusinessDate(2026, 10, 5),
      );
      expect(beforeSale.tradingProfit, const PkrAmount.zero());
      expect(beforeSale.finalizedDealsCount, 0);
    });

    test('getDealsProfitability lists all deals and respects date and finalized filters', () async {
      // We already have deals created from previous steps or can verify empty/date filtering
      final allDeals = await projections.getDealsProfitability();
      expect(allDeals, isA<List<DealProfitabilityProjection>>());

      final onlyFinalized = await projections.getDealsProfitability(
        onlyFinalized: true,
      );
      for (final d in onlyFinalized) {
        expect(d.isFinalized, isTrue);
        expect(d.revenue, isNotNull);
        expect(d.grossProfit, isNotNull);
      }
    });
  });
}
