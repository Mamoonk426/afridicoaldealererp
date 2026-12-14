import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// Shared active direct-expense aggregation for deal cost reports (CT-051 /
/// CT-065) and the deal profitability projection.
///
/// An expense line only counts while its owning `expense_vouchers` row is not
/// reversed (`is_reversed == false`). Reversed vouchers keep their original
/// lines for audit, so reports must join the voucher and filter it out rather
/// than summing `expense_lines` in isolation.
///
/// Settlement mode is intentionally not filtered: on-account ("pay later")
/// expenses are real landed costs and must count exactly like paid ones.
Future<List<ExpenseLine>> getActiveDirectExpenseLines(
  AppDatabase db, {
  Iterable<String>? dealIds,
  String? category,
  String? excludeCategory,
}) async {
  final normalizedDealIds = dealIds
      ?.map((id) => id.toLowerCase())
      .where((id) => id.isNotEmpty)
      .toSet();
  if (normalizedDealIds != null && normalizedDealIds.isEmpty) {
    return const [];
  }

  final query =
      db.select(db.expenseLines).join([
        innerJoin(
          db.expenseVouchers,
          db.expenseVouchers.id.equalsExp(db.expenseLines.expenseVoucherId),
        ),
      ])..where(
        db.expenseVouchers.isReversed.equals(false) &
            db.expenseLines.dealId.isNotNull() &
            (category == null
                ? const Constant(true)
                : db.expenseLines.category.equals(category)) &
            (excludeCategory == null
                ? const Constant(true)
                : db.expenseLines.category.isNotValue(excludeCategory)) &
            (normalizedDealIds == null
                ? const Constant(true)
                : db.expenseLines.dealId.lower().isIn(normalizedDealIds)),
      );

  final rows = await query.get();
  return [for (final row in rows) row.readTable(db.expenseLines)];
}

/// Sums active direct-expense paisa grouped by the line's `deal_id`.
///
/// Only lines with a non-null `deal_id` are considered. Pass [category] to
/// restrict to a single category (for example `freight`) or [excludeCategory]
/// to drop a category (for example the legacy `general` bucket). Pass
/// [dealIds] to scope the aggregation to specific deals.
Future<Map<String, int>> getActiveDirectExpensePaisaByDeal(
  AppDatabase db, {
  Iterable<String>? dealIds,
  String? category,
  String? excludeCategory,
}) async {
  final lines = await getActiveDirectExpenseLines(
    db,
    dealIds: dealIds,
    category: category,
    excludeCategory: excludeCategory,
  );

  final paisaByDeal = <String, int>{};
  for (final line in lines) {
    final dealId = line.dealId!;
    paisaByDeal[dealId] = (paisaByDeal[dealId] ?? 0) + line.amountPaisa;
  }
  return paisaByDeal;
}
