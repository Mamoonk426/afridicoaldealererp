import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/payments/ui/payment_impact_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final partyId = PartyId('22222222-2222-4222-8222-222222222222');
  final accountId = AccountId('11111111-1111-4111-8111-111111111111');
  for (final receiving in [true, false]) {
    testWidgets(
      '${receiving ? 'receipt' : 'payment'} preview preserves the signed party balance and owned funds',
      (tester) async {
        final amount = TextEditingController(text: '100');
        addTearDown(amount.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              partyBalanceProvider(partyId).overrideWith(
                (ref) => Stream.value(
                  PartyBalanceProjection(
                    partyId: partyId,
                    signedNetBalance: PkrAmount.fromRupees(-500),
                  ),
                ),
              ),
              accountBalanceProvider(accountId).overrideWith(
                (ref) => Stream.value(
                  AccountBalanceProjection(
                    accountId: accountId,
                    currentBalance: PkrAmount.fromRupees(1000),
                  ),
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: PaymentImpactPreview(
                  receiving: receiving,
                  amountController: amount,
                  partyId: partyId,
                  accountId: accountId,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(receiving ? '-Rs 600.00' : '-Rs 400.00'),
          findsOneWidget,
        );
        expect(
          find.text(receiving ? 'Rs 1,100.00' : 'Rs 900.00'),
          findsOneWidget,
        );
        amount.text = '250';
        await tester.pump();
        expect(
          find.text(receiving ? '-Rs 750.00' : '-Rs 250.00'),
          findsOneWidget,
        );
        expect(
          find.text(receiving ? 'Rs 1,250.00' : 'Rs 750.00'),
          findsOneWidget,
        );
        amount.text = 'invalid';
        await tester.pump();
        // Unknown input must not display a fabricated post-payment balance.
        expect(find.text('—'), findsNWidgets(4));
        expect(find.text('-Rs 500.00'), findsOneWidget);
        expect(find.text('Rs 1,000.00'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
