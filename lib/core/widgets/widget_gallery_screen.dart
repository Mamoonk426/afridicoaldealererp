import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/theme.dart';
import '../types/pkr_amount.dart';
import '../types/weight_mt.dart';
import 'widgets.dart';

class WidgetGalleryScreen extends StatefulWidget {
  const WidgetGalleryScreen({super.key})
    : assert(kDebugMode, 'WidgetGalleryScreen is debug-only.');

  static const routeName = '/debug/widget-gallery';

  @override
  State<WidgetGalleryScreen> createState() => _WidgetGalleryScreenState();
}

class _WidgetGalleryScreenState extends State<WidgetGalleryScreen> {
  String _tab = 'All';
  String? _party = 'feroz';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Widget Gallery')),
    body: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: EdgeInsets.all(
          constraints.maxWidth < context.erp.sizes.mobileBreakpoint
              ? context.erp.spacing.sm
              : context.erp.spacing.lg,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: context.erp.sizes.contentMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(
                  title: 'Shared design system',
                  subtitle: 'Normal, long, unknown, disabled, loading, empty, and error states.',
                  trailing: SyncBadge(state: SyncBadgeState.synced),
                ),
                _gap(context),
                Wrap(
                  spacing: context.erp.spacing.sm,
                  runSpacing: context.erp.spacing.sm,
                  children: const [
                    StatusChip(label: 'Completed', tone: StatusTone.success),
                    StatusChip(label: 'Pending', tone: StatusTone.warning),
                    StatusChip(label: 'Draft'),
                    StatusChip(label: 'Failed', tone: StatusTone.error),
                    RoleBadge(role: PartyRoleBadge.supplier),
                    RoleBadge(role: PartyRoleBadge.customer),
                    SyncBadge(state: SyncBadgeState.pending, pendingCount: 3),
                    SyncBadge(state: SyncBadgeState.offline),
                    SyncBadge(state: SyncBadgeState.error),
                  ],
                ),
                _gap(context),
                Wrap(
                  spacing: context.erp.spacing.sm,
                  runSpacing: context.erp.spacing.sm,
                  children: const [
                    SizedBox(
                      width: 260,
                      child: KpiCard(
                        label: 'Receivable',
                        value: 'Rs 1,242,830.00',
                        icon: Icons.trending_up,
                        valueColor: ErpColors.success,
                        subtitle: 'Customer balance (+)',
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: KpiCard(
                        label: 'A deliberately long KPI label that must remain readable',
                        value: null,
                        icon: Icons.help_outline,
                        compact: true,
                      ),
                    ),
                  ],
                ),
                _gap(context),
                AppCard(
                  child: Wrap(
                    spacing: context.erp.spacing.lg,
                    runSpacing: context.erp.spacing.sm,
                    children: [
                      const MoneyText(
                        PkrAmount.fromPaisa(124283000),
                        tone: MoneyTone.credit,
                      ),
                      const MoneyText(
                        PkrAmount.fromPaisa(-4200000),
                        tone: MoneyTone.debit,
                      ),
                      const MoneyText(null),
                      WeightText(WeightMt.fromMt(24.5)),
                      const WeightText(null),
                    ],
                  ),
                ),
                _gap(context),
                AppTextField(
                  label: 'Mine / Source',
                  required: true,
                  hintText: 'Enter source',
                  prefixIcon: Icons.landscape_outlined,
                ),
                SizedBox(height: context.erp.spacing.sm),
                AppDropdownField<String>(
                  label: 'Party',
                  showFloatingLabel: true,
                  initialValue: _party,
                  items: const [
                    AppDropdownItem(value: 'feroz', label: 'Feroz Coal Trader'),
                    AppDropdownItem(value: 'zangal', label: 'Zangal Lease'),
                  ],
                  onChanged: (value) => setState(() => _party = value),
                ),
                _gap(context),
                SegmentedTabs<String>(
                  selected: _tab,
                  items: const [
                    SegmentedTabItem(value: 'All', label: 'All'),
                    SegmentedTabItem(value: 'Drafts', label: 'Drafts'),
                    SegmentedTabItem(
                      value: 'Pending',
                      label: 'Pending Sale With Long Text',
                    ),
                  ],
                  onChanged: (value) => setState(() => _tab = value),
                ),
                _gap(context),
                Wrap(
                  spacing: context.erp.spacing.sm,
                  runSpacing: context.erp.spacing.sm,
                  children: [
                    PrimaryButton(label: 'Primary', onPressed: () {}),
                    const PrimaryButton(
                      label: 'Loading',
                      onPressed: null,
                      loading: true,
                    ),
                    const PrimaryButton(label: 'Disabled', onPressed: null),
                    SecondaryButton(label: 'Secondary', onPressed: () {}),
                    DangerButton(label: 'Delete', onPressed: () {}),
                  ],
                ),
                _gap(context),
                const AppLoadingState(),
                _gap(context),
                AppEmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'No records yet',
                  message:
                      'New records will appear here when they are available.',
                  action: PrimaryButton(label: 'Add record', onPressed: _noop),
                ),
                _gap(context),
                AppErrorState(
                  message: 'The records could not be loaded.',
                  onRetry: _noop,
                ),
                _gap(context),
                AppListCard(
                  title: 'D-DSK-000012',
                  subtitle: 'Feroz Coal Trader',
                  statusBadge: const StatusChip(
                    label: 'Pending',
                    tone: StatusTone.warning,
                  ),
                  detailFields: const [Text('Truck LHK-9345')],
                  actions: [
                    SecondaryButton(label: 'View deal', onPressed: _noop),
                  ],
                ),
                _gap(context),
                AppTable(
                  columns: const ['Deal', 'Party', 'Amount'],
                  numericColumns: const {2},
                  rows: const [
                    [
                      Text('D-DSK-000012'),
                      Text('Feroz Coal Trader'),
                      Text('Rs 42,000.00'),
                    ],
                  ],
                ),
                _gap(context),
                TransactionActionBar(
                  onCancel: _noop,
                  onSaveDraft: _noop,
                  onConfirm: _noop,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  static Widget _gap(BuildContext context) =>
      SizedBox(height: context.erp.spacing.lg);

  static void _noop() {}
}
