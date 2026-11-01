import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../identity/identifiers.dart';

final _saleMemoPattern = RegExp(
  r'^(?:Sale finalization|Deal delivered):\s*(D-[A-Za-z0-9_-]+-[0-9]{6,})$',
);

String? saleDealNumberFromMemo(String? memo) =>
    memo == null ? null : _saleMemoPattern.firstMatch(memo)?.group(1);

/// Resolves a posted sale ledger memo only when the deal has a sale for the
/// party whose ledger is being displayed. Reversed sales remain inspectable.
Future<Map<String, DealId>> finalizedSaleDealsForParty(
  AppDatabase db,
  PartyId partyId,
  Iterable<String?> memos,
) async {
  final numbers = memos.map(saleDealNumberFromMemo).whereType<String>().toSet();
  if (numbers.isEmpty) return const {};

  final deals = await (db.select(
    db.deals,
  )..where((deal) => deal.dealNumber.isIn(numbers))).get();
  if (deals.isEmpty) return const {};
  final dealIds = deals.map((deal) => deal.id).toSet();
  final sales =
      await (db.select(db.sales)..where(
            (sale) =>
                sale.dealId.isIn(dealIds) &
                sale.customerPartyId.equals(partyId.value.toLowerCase()) &
                sale.status.isIn(const ['finalized', 'reversed']),
          ))
          .get();
  final finalizedIds = sales.map((sale) => sale.dealId).toSet();
  return {
    for (final deal in deals)
      if (finalizedIds.contains(deal.id)) deal.dealNumber: DealId(deal.id),
  };
}
