import 'package:afridicoaldealererp/core/theme/theme.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/core/widgets/widget_gallery_screen.dart';
import 'package:afridicoaldealererp/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child, {Size size = const Size(800, 600)}) => MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    ),
  );

  testWidgets('theme preserves colors and exposes named tokens', (
    tester,
  ) async {
    late BuildContext captured;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) {
            captured = context;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(ErpColors.amber, const Color(0xfff59e0b));
    expect(ErpColors.success, const Color(0xff059669));
    expect(captured.erp.spacing.md, ErpSpacing.lg);
    expect(captured.erp.sizes.mobileTapTarget, 48);
  });

  testWidgets('AppCard and SectionHeader render semantics and long text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var tapped = false;
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SectionHeader(
                title: 'A very long section title that remains readable',
                subtitle: 'Supporting copy',
              ),
              AppCard(
                semanticLabel: 'Interactive account card',
                onTap: () => tapped = true,
                child: const Text('Account'),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Supporting copy'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Interactive account card')), findsOneWidget);
    await tester.tap(find.text('Account'));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('KpiCard handles normal, unknown, compact, and narrow states', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const SizedBox(
          width: 160,
          child: KpiCard(
            label: 'A long receivable label',
            value: null,
            icon: Icons.trending_up,
            compact: true,
          ),
        ),
        size: const Size(360, 800),
      ),
    );
    expect(find.text('—'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('unknown')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'MoneyText and WeightText format signs, units, and unknown values',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MoneyText(
                PkrAmount.fromPaisa(124283000),
                tone: MoneyTone.credit,
              ),
              const MoneyText(
                PkrAmount.fromPaisa(-50000),
                tone: MoneyTone.debit,
              ),
              const MoneyText(null),
              WeightText(WeightMt.fromKg(24500)),
              const WeightText(null),
            ],
          ),
        ),
      );
      expect(find.text('+Rs 1,242,830.00'), findsOneWidget);
      expect(find.text('-Rs 500.00'), findsOneWidget);
      expect(find.text('24.500 MT'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(2));
      expect(find.bySemanticsLabel(RegExp('weight: unknown')), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets('status, role, and sync badges expose textual semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        const Wrap(
          children: [
            StatusChip(label: 'Completed', tone: StatusTone.success),
            RoleBadge(role: PartyRoleBadge.supplier),
            SyncBadge(state: SyncBadgeState.pending, pendingCount: 4),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel(RegExp('Status: Completed')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Status: Supplier')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Status: Pending 4')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('buttons cover enabled disabled loading and 48dp targets', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryButton(label: 'Confirm', onPressed: () {}),
            const PrimaryButton(
              label: 'Saving',
              onPressed: null,
              loading: true,
            ),
            const SecondaryButton(label: 'Disabled', onPressed: null),
            DangerButton(label: 'Delete', onPressed: () {}),
          ],
        ),
      ),
    );
    for (final button in [
      find.byType(ElevatedButton),
      find.byType(OutlinedButton),
    ]) {
      for (final element in button.evaluate()) {
        expect(
          tester.getSize(find.byWidget(element.widget)).height,
          greaterThanOrEqualTo(48),
        );
      }
    }
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('AppTextField shows required and error states', (tester) async {
    await tester.pumpWidget(
      host(
        const SizedBox(
          width: 320,
          child: AppTextField(
            label: 'Supplier',
            required: true,
            errorText: 'Supplier is required',
          ),
        ),
      ),
    );
    expect(find.text('Supplier *'), findsOneWidget);
    expect(find.text('Supplier is required'), findsOneWidget);
    expect(find.bySemanticsLabel('Supplier, required'), findsOneWidget);
  });

  testWidgets('AppDropdownField uses mobile bottom sheet without overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      host(
        AppDropdownField<String>(
          label: 'Party',
          showFloatingLabel: true,
          initialValue: 'feroz',
          items: const [
            AppDropdownItem(value: 'feroz', label: 'Feroz Coal Trader'),
            AppDropdownItem(value: 'zangal', label: 'Zangal Lease'),
          ],
        ),
        size: const Size(360, 800),
      ),
    );
    await tester.tap(find.text('Feroz Coal Trader'));
    await tester.pumpAndSettle();
    expect(find.text('Zangal Lease'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SegmentedTabs scrolls at narrow width and reports selection', (
    tester,
  ) async {
    var selected = 'All';
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 260,
            child: SegmentedTabs<String>(
              selected: selected,
              items: const [
                SegmentedTabItem(value: 'All', label: 'All'),
                SegmentedTabItem(value: 'Draft', label: 'Draft'),
                SegmentedTabItem(value: 'Pending', label: 'Pending Sale Long'),
              ],
              onChanged: (value) => setState(() => selected = value),
            ),
          ),
        ),
        size: const Size(360, 800),
      ),
    );
    await tester.tap(find.text('Draft'));
    await tester.pump();
    expect(selected, 'Draft');
    expect(tester.getSize(find.text('Draft')).height, lessThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading empty and error states render actions and semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        ListView(
          children: [
            const AppLoadingState(label: 'Loading deals'),
            const AppEmptyState(
              icon: Icons.inbox_outlined,
              title: 'No deals',
              message: 'Create the first deal.',
            ),
            AppErrorState(message: 'Could not load', onRetry: () {}),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel(RegExp('Loading deals')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('No deals. Create the first deal.')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('Error')), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('AppTable and AppListCard adapt to mobile without overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      host(
        ListView(
          children: [
            const AppListCard(
              title: 'D-DSK-000012',
              detailFields: [Text('Truck LHK-9345')],
            ),
            AppTable(
              columns: const ['Deal', 'Party', 'Amount'],
              rows: const [
                [
                  Text('D-DSK-000012'),
                  Text('Feroz Coal Trader'),
                  Text('Rs 1.00'),
                ],
              ],
            ),
          ],
        ),
        size: const Size(360, 800),
      ),
    );
    expect(find.text('D-DSK-000012'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TransactionActionBar stacks actions with 48dp targets', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        TransactionActionBar(
          onCancel: () {},
          onSaveDraft: () {},
          onConfirm: () {},
        ),
        size: const Size(360, 800),
      ),
    );
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Save Draft'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
    expect(
      tester.getSize(find.byType(ElevatedButton)).height,
      greaterThanOrEqualTo(48),
    );
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(1440, 900), Size(1366, 768), Size(360, 800)]) {
    testWidgets(
      'widget gallery renders without overflow at ${size.width}x${size.height}',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const WidgetGalleryScreen()),
        );
        await tester.pump();
        expect(find.text('Widget Gallery'), findsOneWidget);
        expect(find.text('Shared design system'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
