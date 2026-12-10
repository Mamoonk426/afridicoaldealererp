import 'dart:convert';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../expenses/models/expense_category.dart';
import '../../expenses/models/expense_line_draft.dart';
import '../../expenses/models/expense_voucher_draft.dart';

/// Draft-only local representation. No expense voucher or journal exists until
/// the purchase is confirmed.
String encodePurchaseExpenseDrafts(List<ExpenseVoucherDraft> drafts) {
  for (final draft in drafts) {
    draft.validate();
    if (draft.lines.any((line) => !line.category.isDirectLandedCost)) {
      throw const ValidationFailure(
        message: 'Purchase expenses must use direct landed-cost categories.',
      );
    }
  }
  return jsonEncode([
    for (final draft in drafts)
      {
        'account_id': draft.accountId?.value,
        if (draft.payeeId != null) 'payee_id': draft.payeeId!.value,
        'expense_date': draft.expenseDate.formatIso(),
        'description': draft.description,
        'lines': [
          for (final line in draft.lines)
            {
              'category': line.category.name,
              'amount_paisa': line.amount.paisa,
              'notes': line.notes,
            },
        ],
      },
  ]);
}

List<ExpenseVoucherDraft> decodePurchaseExpenseDrafts(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  final data = jsonDecode(raw) as List<dynamic>;
  final drafts = [
    for (final item in data)
      ExpenseVoucherDraft(
        accountId: (item as Map<String, dynamic>)['account_id'] is String
            ? AccountId(item['account_id'] as String)
            : null,
        payeeId: item['payee_id'] is String
            ? PartyId(item['payee_id'] as String)
            : null,
        expenseDate: BusinessDate.parse(item['expense_date'] as String),
        description: item['description'] as String?,
        lines: [
          for (final line in item['lines'] as List<dynamic>)
            ExpenseLineDraft(
              category: ExpenseCategory.values.byName(
                (line as Map<String, dynamic>)['category'] as String,
              ),
              amount: PkrAmount.fromPaisa(line['amount_paisa'] as int),
              notes: line['notes'] as String?,
            ),
        ],
      ),
  ];
  // Also rejects invalid or tampered persisted draft data.
  encodePurchaseExpenseDrafts(drafts);
  return drafts;
}
