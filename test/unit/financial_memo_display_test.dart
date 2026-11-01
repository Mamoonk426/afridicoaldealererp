import 'package:flutter_test/flutter_test.dart';
import 'package:afridicoaldealererp/core/accounting/financial_memo_display.dart';

void main() {
  test('legacy received payment memos display with payment wording', () {
    expect(
      financialMemoDisplay(
        'Receipt received from Ali Traders (Deal: D-DSK-000001)',
      ),
      'Payment received from Ali Traders (Deal: D-DSK-000001)',
    );
    expect(
      financialMemoDisplay('Receipt into Cash in Hand'),
      'Payment received into Cash in Hand',
    );
    expect(
      financialMemoDisplay('Purchase from Ali Traders'),
      'Purchase from Ali Traders',
    );
  });
}
