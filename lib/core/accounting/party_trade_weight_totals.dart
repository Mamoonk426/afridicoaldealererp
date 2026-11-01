import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../identity/identifiers.dart';
import '../types/business_date.dart';
import '../types/weight_mt.dart';

/// Recorded trade quantities for one party. Purchase and sale weights are
/// independent measurements and are never inferred from payments or delivery.
class PartyTradeWeightTotals {
  const PartyTradeWeightTotals({required this.purchased, required this.sold});

  final WeightMt purchased;
  final WeightMt sold;
}

/// Reads active recorded trades, using each side's own transaction date when
/// a report period is supplied.
Future<PartyTradeWeightTotals> partyTradeWeightTotals(
  AppDatabase db,
  PartyId partyId, {
  BusinessDate? fromDate,
  BusinessDate? toDate,
}) async {
  final id = partyId.value.toLowerCase();
  final from = fromDate?.formatIso();
  final to = toDate?.formatIso();

  final purchases =
      await (db.select(db.purchases).join([
            innerJoin(db.deals, db.deals.id.equalsExp(db.purchases.dealId)),
          ])..where(
            db.purchases.supplierPartyId.equals(id) &
                db.purchases.status.equals('posted') &
                db.deals.status.isNotIn(['draft', 'reversed']) &
                db.deals.isReversed.equals(false) &
                (from == null
                    ? const Constant(true)
                    : db.purchases.purchaseDate.isBiggerOrEqualValue(from)) &
                (to == null
                    ? const Constant(true)
                    : db.purchases.purchaseDate.isSmallerOrEqualValue(to)),
          ))
          .get();

  final sales =
      await (db.select(db.sales).join([
            innerJoin(db.deals, db.deals.id.equalsExp(db.sales.dealId)),
          ])..where(
            db.sales.customerPartyId.equals(id) &
                db.sales.status.equals('finalized') &
                db.deals.status.equals('completed') &
                db.deals.isReversed.equals(false) &
                (from == null
                    ? const Constant(true)
                    : db.sales.saleDate.isBiggerOrEqualValue(from)) &
                (to == null
                    ? const Constant(true)
                    : db.sales.saleDate.isSmallerOrEqualValue(to)),
          ))
          .get();

  return PartyTradeWeightTotals(
    purchased: WeightMt.fromKg(
      purchases.fold<int>(
        0,
        (total, row) => total + row.readTable(db.purchases).purchasedWeightKg,
      ),
    ),
    sold: WeightMt.fromKg(
      sales.fold<int>(
        0,
        (total, row) => total + row.readTable(db.sales).soldWeightKg,
      ),
    ),
  );
}
