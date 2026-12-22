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

    test('routes purchases through the editable purchase correction form', () {
      expect(
        shouldUseAtomicTransactionCorrection(ReversalDomainType.purchase),
        isTrue,
      );
    });

    test('routes sales through the editable sale correction form', () {
      expect(
        shouldUseAtomicTransactionCorrection(ReversalDomainType.sale),
        isTrue,
      );
    });

    test(
      'keeps shortages and journal-only entries on restricted workflows',
      () {
        for (final type in [
          ReversalDomainType.shortage,
          ReversalDomainType.journalOnly,
        ]) {
          expect(
            shouldUseAtomicTransactionCorrection(type),
            isFalse,
            reason: 'Unexpected transaction correction routing for $type',
          );
        }
      },
    );
  });
}
