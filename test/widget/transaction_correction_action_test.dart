import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/features/corrections/ui/transaction_correction_action.dart';

void main() {
  group('TransactionCorrectionAction', () {
    testWidgets('renders a compact action with an accessible tooltip', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: TransactionCorrectionAction(
                operationId: 'operation-123',
                compact: true,
              ),
            ),
          ),
        ),
      );

      expect(find.byTooltip('Correct transaction'), findsOneWidget);
    });

    testWidgets('renders the full correction action label', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: TransactionCorrectionAction(
                operationId: 'operation-123',
              ),
            ),
          ),
        ),
      );

      expect(find.text('Correct transaction'), findsOneWidget);
    });
  });
}
