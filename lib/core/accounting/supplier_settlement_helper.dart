import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// Shared supplier-settlement aggregation across deal settlement projections
/// and reports (CT-046 / FN-04).
///
/// Sums `payment_vouchers.amount_paisa` grouped by lowercase `deal_id` ONLY for
/// vouchers matching all of:
/// - `voucher_type == 'party_payment_made'`
/// - `is_reversed == false`
/// - `deal_id != null` (unreferenced payments never alter deal status)
/// - `party_id != null` AND matches `purchases.supplier_party_id` for that deal.
///
/// Payments carrying a `dealId` to any other party (e.g., transporter, service
/// provider) are excluded so they cannot mark a coal purchase as paid/partial.
///
/// Dual-role party note: `payment_vouchers` does not store a purpose/role tag.
/// If a single party acts as both the deal's `supplier_party_id` AND its
/// transporter/service provider, a `party_payment_made` to that `party_id`
/// carrying that `dealId` matches `purchases.supplier_party_id` and counts as
/// a supplier payment (preserving today's behavior). Expense settlements for
/// such dual-role parties must omit `dealId`.
Future<Map<String, int>> getSupplierPaidPaisaByDeal(
  AppDatabase db, {
  Iterable<String>? dealIds,
}) async {
  final normalizedDealIds = dealIds
      ?.map((id) => id.toLowerCase())
      .where((id) => id.isNotEmpty)
      .toSet();
  if (normalizedDealIds != null && normalizedDealIds.isEmpty) {
    return const {};
  }

  final query =
      db.select(db.paymentVouchers).join([
          innerJoin(
            db.purchases,
            db.purchases.dealId.lower().equalsExp(
              db.paymentVouchers.dealId.lower(),
            ),
          ),
        ])
        ..where(
          db.paymentVouchers.voucherType.equals('party_payment_made') &
              db.paymentVouchers.dealId.isNotNull() &
              db.paymentVouchers.partyId.isNotNull() &
              db.paymentVouchers.isReversed.equals(false) &
              db.paymentVouchers.partyId.lower().equalsExp(
                db.purchases.supplierPartyId.lower(),
              ) &
              (normalizedDealIds == null
                  ? const Constant(true)
                  : db.paymentVouchers.dealId.lower().isIn(normalizedDealIds)),
        );

  final rows = await query.get();
  final paidByDeal = <String, int>{};
  for (final row in rows) {
    final pv = row.readTable(db.paymentVouchers);
    final dealId = pv.dealId!.toLowerCase();
    paidByDeal[dealId] = (paidByDeal[dealId] ?? 0) + pv.amountPaisa;
  }
  return paidByDeal;
}
