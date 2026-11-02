import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/widgets/erp_review_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  testWidgets('deal review stays usable on a compact screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var confirmed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (dialogContext) => ErpReviewDialog(
                  title: 'Confirm Purchase & Finalize Sale?',
                  subtitle: 'Review all values before posting.',
                  confirmLabel: 'Confirm & Finalize',
                  onCancel: () => Navigator.pop(dialogContext),
                  onConfirm: () {
                    confirmed = true;
                    Navigator.pop(dialogContext);
                  },
                  sections: [
                    for (var i = 0; i < 5; i++)
                      ErpReviewSection(
                        title: 'Review section $i',
                        icon: LucideIcons.receipt,
                        color: ErpColors.amberDark,
                        children: const [
                          ErpReviewRow(
                            label: 'Amount',
                            value: 'Rs 1,200,000.00',
                          ),
                          ErpReviewBullet('Posting detail'),
                        ],
                      ),
                  ],
                  footer: const ErpReviewNotice(
                    'Posted financial records are permanent.',
                  ),
                ),
              ),
              child: const Text('Open review'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open review'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Review section 0'), findsOneWidget);
    expect(find.text('Confirm & Finalize'), findsOneWidget);
    await tester.tap(find.text('Confirm & Finalize'));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
  });
}
