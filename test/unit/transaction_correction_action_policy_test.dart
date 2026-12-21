import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/features/corrections/ui/transaction_correction_action.dart';

void main() {
  group('shouldUseAtomicTransactionCorrection', () {
    test('routes payment vouchers through correction history', () {
      expect(
        shouldUseAtomicTransactionCorrection(ReversalDomainType.paymentVoucher),
        isTrue,
      );
    });

    test('routes owner drawings through correction history', () {
      expect(
        shouldUseAtomicTransactionCorrection(ReversalDomainType.ownerDrawing),
        isTrue,
      );
    });

    test('routes standalone general expenses through correction history', () {
      expect(
        shouldUseAtomicTransactionCorrection(ReversalDomainType.expenseVoucher),
        isTrue,
      );
    });

    test('routes deal-linked direct and freight expenses through correction history', () {
      expect(
        shouldUseAtomicTransactionCorrection(
          ReversalDomainType.expenseVoucher,
          dealId: 'deal-123',
        ),
        isTrue,
      );
    });

    test('keeps purchases, sales, shortages and journal-only entries on their '
        'domain-specific workflows', () {
      for (final type in [
        ReversalDomainType.purchase,
        ReversalDomainType.sale,
        ReversalDomainType.shortage,
        ReversalDomainType.journalOnly,
      ]) {
        expect(
          shouldUseAtomicTransactionCorrection(type),
          isFalse,
          reason: 'Unexpected standalone correction routing for $type',
        );
      }
    });
  });
}
