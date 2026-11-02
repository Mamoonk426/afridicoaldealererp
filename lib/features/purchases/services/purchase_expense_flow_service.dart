import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../deals/models/deal_aggregate.dart';
import '../../deals/services/deal_service.dart';
import '../../expenses/models/expense_voucher_draft.dart';
import '../../expenses/services/expense_service.dart';
import '../models/purchase_expense_drafts.dart';

/// Keeps optional paid landed costs with an unposted purchase draft, then
/// confirms the purchase and all vouchers in one local transaction.
class PurchaseExpenseFlowService {
  const PurchaseExpenseFlowService({
    required this.db,
    required this.dealService,
    required this.expenseService,
  });

  final AppDatabase db;
  final DealService dealService;
  final ExpenseService expenseService;

  Future<List<ExpenseVoucherDraft>> getDraftExpenses(DealId dealId) async {
    final purchase =
        await (db.select(db.purchases)
              ..where((p) => p.dealId.equals(dealId.value.toLowerCase())))
            .getSingleOrNull();
    if (purchase == null) return const [];
    return decodePurchaseExpenseDrafts(purchase.stagedExpensesJson);
  }

  Future<void> saveDraftExpenses(
    DealId dealId,
    List<ExpenseVoucherDraft> drafts,
  ) async {
    final aggregate = await dealService.getDealAggregate(dealId);
    if (aggregate == null ||
        !aggregate.deal.isDraft ||
        aggregate.purchase == null ||
        !aggregate.purchase!.isDraft) {
      throw const ValidationFailure(
        message: 'Purchase expenses can only be edited before confirmation.',
      );
    }
    final encoded = encodePurchaseExpenseDrafts(drafts);
    await db.transaction(() async {
      await (db.update(db.purchases)
            ..where((p) => p.dealId.equals(dealId.value.toLowerCase())))
          .write(PurchasesCompanion(stagedExpensesJson: Value(encoded)));
      await dealService.queueDraftSnapshot(dealId);
    });
  }

  Future<DealAggregate> confirmPurchaseWithExpenses(DealId dealId) =>
      db.transaction(() async {
        return _confirmPurchaseWithExpenses(dealId);
      });

  Future<DealAggregate> confirmPurchaseWithExpensesAndSale(DealId dealId) =>
      db.transaction(() async {
        final draftSale = (await dealService.getDealAggregate(dealId))?.sale;
        if (draftSale == null || draftSale.status != 'draft') {
          throw const ValidationFailure(
            message: 'Enter and save customer sale details before finalizing.',
          );
        }
        await _confirmPurchaseWithExpenses(dealId);
        return dealService.finalizeSalePosting(
          dealId: dealId,
          customerPartyId: draftSale.customerPartyId,
          saleDate: draftSale.saleDate,
          soldWeight: draftSale.soldWeight,
          ratePaisaPerMt: draftSale.ratePaisaPerMt,
          mineNo: draftSale.mineNo,
        );
      });

  Future<DealAggregate> _confirmPurchaseWithExpenses(DealId dealId) async {
    final drafts = await getDraftExpenses(dealId);
    final aggregate = await dealService.confirmPurchasePosting(dealId: dealId);
    for (final draft in drafts) {
      await expenseService.postDirectExpenseVoucher(
        draft: draft,
        dealId: dealId,
      );
    }
    await (db.update(db.purchases)
          ..where((p) => p.dealId.equals(dealId.value.toLowerCase())))
        .write(const PurchasesCompanion(stagedExpensesJson: Value(null)));
    return aggregate;
  }
}
