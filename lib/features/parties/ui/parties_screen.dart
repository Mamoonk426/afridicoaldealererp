import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../payments/ui/make_payment_screen.dart';
import '../../reports/export/report_export_dialog.dart';
import '../../reports/export/report_export_models.dart';
import '../providers/party_providers.dart';
import 'party_form_screen.dart';
import 'party_ledger_screen.dart';

/// Parties & Unified Signed Ledgers Screen (CT-022 / FN-01).
class PartiesScreen extends ConsumerStatefulWidget {
  const PartiesScreen({super.key});

  @override
  ConsumerState<PartiesScreen> createState() => _PartiesScreenState();
}

class _PartiesScreenState extends ConsumerState<PartiesScreen> {
  final _searchController = TextEditingController();
  DateTimeRange? _dateRange;

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: _dateRange,
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
    }
  }

  List<Party> _filterByDate(List<Party> items) {
    if (_dateRange == null) return items;
    return items.where((p) {
      final dt = p.createdAt;
      return !dt.isBefore(_dateRange!.start) &&
          !dt.isAfter(_dateRange!.end.add(const Duration(days: 1)));
    }).toList();
  }

  Future<void> _exportParties(List<Party> items) {
    final scope = formatDateRangeLabel(_dateRange);
    return showReportExportDialog(
      context: context,
      ref: ref,
      title: 'Parties & Ledgers Directory',
      dateScopeLabel: scope,
      recordCount: items.length,
      suggestedFileName:
          'Parties_Directory_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      buildDocument: (profile) {
        final balances = <String, int>{};
        var totalNetPaisa = 0;
        for (final p in items) {
          final bal =
              ref
                  .read(partyBalanceProvider(p.id))
                  .valueOrNull
                  ?.signedNetBalance
                  .paisa ??
              0;
          balances[p.id.value] = bal;
          totalNetPaisa += bal;
        }
        return ReportExportDocument(
          metadata: ReportExportMetadata(
            title: 'Parties & Ledgers Directory',
            subtitle: 'Unified party balances and roles',
            ticketCode: 'CT-022',
            profile: profile,
            dateScopeLabel: scope,
          ),
          columns: const [
            ReportTableColumn(header: 'Party Name'),
            ReportTableColumn(header: 'Roles'),
            ReportTableColumn(header: 'Phone'),
            ReportTableColumn(header: 'Address'),
            ReportTableColumn(
              header: 'Signed Balance (PKR)',
              alignment: ReportColumnAlignment.right,
              isNumeric: true,
            ),
          ],
          rows: [
            for (final p in items)
              ReportTableRow(
                cells: [
                  ReportCell.text(p.name),
                  ReportCell.text(
                    [
                      if (p.isSupplier) 'Supplier',
                      if (p.isCustomer) 'Customer',
                      if (p.isTransporter) 'Transporter',
                      if (p.isServiceProvider) 'Service provider',
                      if (p.isMiner) 'Miner',
                    ].join(', '),
                  ),
                  ReportCell.text(p.phone ?? '—'),
                  ReportCell.text(p.address ?? '—'),
                  ReportCell.numeric(
                    (balances[p.id.value] ?? 0) / 100.0,
                    formatted:
                        ref
                            .read(partyBalanceProvider(p.id))
                            .valueOrNull
                            ?.signedNetBalance
                            .formatPkr() ??
                        'Rs 0.00',
                  ),
                ],
              ),
          ],
          totalsRow: ReportTableRow(
            isTotal: true,
            cells: [
              ReportCell.text('NET (${items.length})', isBold: true),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.text(''),
              ReportCell.numeric(
                totalNetPaisa / 100.0,
                formatted: totalNetPaisa.toString(),
                isBold: true,
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _deleteParty(Party party) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Party?'),
        content: Text(
          'Are you sure you want to permanently delete "${party.name}"?\n\n'
          'Note: Parties with historical purchase, sale, or voucher records cannot be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ErpColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final deleted = await ref
        .read(partyDeleteControllerProvider.notifier)
        .delete(party);
    if (!mounted) return;
    if (deleted) {
      ErpToast.success(
        context,
        title: 'Party Deleted',
        message: 'Party "${party.name}" deleted successfully.',
      );
    } else {
      final error = ref.read(partyDeleteControllerProvider).error;
      if (error != null) {
        ErpToast.error(
          context,
          title: 'Delete Failed',
          message: error.toString(),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final partiesAsync = ref.watch(filteredPartiesProvider);
    ref.watch(partyDeleteControllerProvider);
    final activeRole = ref.watch(partyRoleFilterProvider);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 768;
    final isMobile = screenWidth < 600;
    final pagePad = isMobile ? 12.0 : ErpSpacing.page;
    final cardPad = isMobile ? 12.0 : 24.0;

    return SingleChildScrollView(
      padding: EdgeInsets.all(pagePad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          if (isMobile) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Trading Parties',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: ErpColors.charcoal,
                                ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Unified balances & ledgers',
                            style: TextStyle(
                              color: ErpColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => PartyFormScreen.open(context),
                      icon: const Icon(LucideIcons.userPlus, size: 16),
                      label: const Text('Add Party'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ErpColors.amber,
                        foregroundColor: ErpColors.charcoal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ] else if (isCompact) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Parties & Unified Ledgers',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Manage business parties and their unified account balances.',
                  style: TextStyle(color: ErpColors.muted, fontSize: 14),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => PartyFormScreen.open(context),
                  icon: const Icon(LucideIcons.userPlus, size: 16),
                  label: const Text('Add Party'),
                ),
              ],
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Parties & Unified Ledgers',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Manage business parties and their unified account balances.',
                        style: TextStyle(color: ErpColors.muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: () => PartyFormScreen.open(context),
                  icon: const Icon(LucideIcons.userPlus, size: 16),
                  label: const Text('Add Party'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),

          ErpMetricGrid(
            metrics: [
              ErpMetric(
                'Total Parties',
                ref.watch(partiesStreamProvider).valueOrNull?.length.toString(),
                LucideIcons.users,
              ),
              ErpMetric(
                'Purchase Parties',
                ref
                    .watch(partiesStreamProvider)
                    .valueOrNull
                    ?.where((p) => p.isSupplier)
                    .length
                    .toString(),
                LucideIcons.shoppingCart,
              ),
              ErpMetric(
                'Sale Parties',
                ref
                    .watch(partiesStreamProvider)
                    .valueOrNull
                    ?.where((p) => p.isCustomer)
                    .length
                    .toString(),
                LucideIcons.arrowUpRight,
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Search & Filter controls
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: screenWidth < 1120
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _searchController,
                          onChanged: (val) =>
                              ref
                                      .read(partySearchQueryProvider.notifier)
                                      .state =
                                  val,
                          decoration: InputDecoration(
                            hintText:
                                'Search by party name, phone, or address...',
                            prefixIcon: const Icon(
                              LucideIcons.search,
                              size: 18,
                            ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(LucideIcons.x, size: 16),
                                    onPressed: () {
                                      _searchController.clear();
                                      ref
                                              .read(
                                                partySearchQueryProvider
                                                    .notifier,
                                              )
                                              .state =
                                          '';
                                    },
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildRoleFilterChip(
                                ref,
                                null,
                                'All Roles',
                                activeRole == null,
                              ),
                              const SizedBox(width: 8),
                              _buildRoleFilterChip(
                                ref,
                                'supplier',
                                'Suppliers',
                                activeRole == 'supplier',
                              ),
                              const SizedBox(width: 8),
                              _buildRoleFilterChip(
                                ref,
                                'customer',
                                'Customers',
                                activeRole == 'customer',
                              ),
                              const SizedBox(width: 8),
                              _buildRoleFilterChip(
                                ref,
                                'payables',
                                'Payables',
                                activeRole == 'payables',
                              ),
                              const SizedBox(width: 8),
                              _buildRoleFilterChip(
                                ref,
                                'service_provider',
                                'Service providers',
                                activeRole == 'service_provider',
                              ),
                              const SizedBox(width: 8),
                              ReportDateRangeControl(
                                dateRange: _dateRange,
                                onPick: _pickDateRange,
                                onReset: () =>
                                    setState(() => _dateRange = null),
                              ),
                              const SizedBox(width: 8),
                              ReportExportButton(
                                onPressed: partiesAsync.valueOrNull == null
                                    ? null
                                    : () => _exportParties(
                                        _filterByDate(
                                          partiesAsync.valueOrNull!,
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) =>
                                ref
                                        .read(partySearchQueryProvider.notifier)
                                        .state =
                                    val,
                            decoration: InputDecoration(
                              hintText:
                                  'Search by party name, phone, or address...',
                              prefixIcon: const Icon(
                                LucideIcons.search,
                                size: 18,
                              ),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(LucideIcons.x, size: 16),
                                      onPressed: () {
                                        _searchController.clear();
                                        ref
                                                .read(
                                                  partySearchQueryProvider
                                                      .notifier,
                                                )
                                                .state =
                                            '';
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          flex: 2,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            alignment: WrapAlignment.end,
                            children: [
                              _buildRoleFilterChip(
                                ref,
                                null,
                                'All Roles',
                                activeRole == null,
                              ),
                              _buildRoleFilterChip(
                                ref,
                                'supplier',
                                'Suppliers',
                                activeRole == 'supplier',
                              ),
                              _buildRoleFilterChip(
                                ref,
                                'customer',
                                'Customers',
                                activeRole == 'customer',
                              ),
                              _buildRoleFilterChip(
                                ref,
                                'payables',
                                'Payables',
                                activeRole == 'payables',
                              ),
                              _buildRoleFilterChip(
                                ref,
                                'service_provider',
                                'Service providers',
                                activeRole == 'service_provider',
                              ),
                              ReportDateRangeControl(
                                dateRange: _dateRange,
                                onPick: _pickDateRange,
                                onReset: () =>
                                    setState(() => _dateRange = null),
                              ),
                              ReportExportButton(
                                onPressed: partiesAsync.valueOrNull == null
                                    ? null
                                    : () => _exportParties(
                                        _filterByDate(
                                          partiesAsync.valueOrNull!,
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          if (activeRole == 'payables') ...[
            const SizedBox(height: 16),
            Consumer(
              builder: (context, ref, _) {
                final payables = ref
                    .watch(partyPayablesSummaryProvider)
                    .valueOrNull;
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: ErpColors.error.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(ErpRadii.card),
                    border: Border.all(
                      color: ErpColors.error.withValues(alpha: 0.25),
                    ),
                  ),
                  child: isMobile
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  LucideIcons.clock,
                                  color: ErpColors.error,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Total Outstanding Payables',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                          color: ErpColors.charcoal,
                                        ),
                                      ),
                                      Text(
                                        '${payables?.parties.length ?? 0} payees with negative balance (We owe)',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: ErpColors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              payables?.totalOutstanding.formatPkr() ??
                                  'Rs 0.00',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: ErpColors.error,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Icon(
                                    LucideIcons.clock,
                                    color: ErpColors.error,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Total Outstanding Payables',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                            color: ErpColors.charcoal,
                                          ),
                                        ),
                                        Text(
                                          '${payables?.parties.length ?? 0} payees with negative balance (We owe)',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: ErpColors.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              payables?.totalOutstanding.formatPkr() ??
                                  'Rs 0.00',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: ErpColors.error,
                              ),
                            ),
                          ],
                        ),
                );
              },
            ),
          ],
          const SizedBox(height: 16),

          // Parties Table / List
          Card(
            child: Padding(
              padding: EdgeInsets.all(cardPad),
              child: partiesAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Error loading parties: $err',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
                data: (rawItems) {
                  final items = _filterByDate(rawItems);
                  if (items.isEmpty) {
                    return _buildEmptyState();
                  }

                  return LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth >= 900) {
                        return Column(
                          children: [
                            _buildTableHeader(),
                            const Divider(),
                            ...items.map(
                              (party) => _PartyRow(
                                key: ValueKey(party.id.value),
                                party: party,
                                onDelete: () => _deleteParty(party),
                                showPayButton: activeRole == 'payables',
                              ),
                            ),
                          ],
                        );
                      }

                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final party = items[index];
                          return _PartyCard(
                            key: ValueKey(party.id.value),
                            party: party,
                            onDelete: () => _deleteParty(party),
                            showPayButton: activeRole == 'payables',
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleFilterChip(
    WidgetRef ref,
    String? role,
    String label,
    bool isSelected,
  ) {
    return InkWell(
      onTap: () => ref.read(partyRoleFilterProvider.notifier).state = role,
      borderRadius: BorderRadius.circular(ErpRadii.pill),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? ErpColors.navy : ErpColors.surface,
          borderRadius: BorderRadius.circular(ErpRadii.pill),
          border: Border.all(
            color: isSelected ? ErpColors.navy : ErpColors.border,
            width: 1,
          ),
          boxShadow: isSelected
              ? const [
                  BoxShadow(
                    color: Color(0x180f172a),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : ErpColors.slate,
          ),
        ),
      ),
    );
  }

  Widget _buildTableHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              'PARTY & CONTACT',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: ErpColors.muted,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              'ADDRESS & NOTES',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: ErpColors.muted,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'ROLES',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: ErpColors.muted,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'SIGNED NET BALANCE',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: ErpColors.muted,
              ),
            ),
          ),
          SizedBox(
            width: 96,
            child: Text(
              'ACTIONS',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: ErpColors.muted,
              ),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ErpColors.canvas,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(color: ErpColors.border),
      ),
      child: const Column(
        children: [
          Icon(LucideIcons.users, size: 40, color: ErpColors.muted),
          SizedBox(height: 12),
          Text(
            'No matching trading parties found',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: ErpColors.charcoal,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Parties can act as both buyer and seller under one unified signed ledger.',
            style: TextStyle(fontSize: 13, color: ErpColors.muted),
          ),
        ],
      ),
    );
  }
}

class _PartyRow extends ConsumerWidget {
  const _PartyRow({
    super.key,
    required this.party,
    required this.onDelete,
    this.showPayButton = false,
  });

  final Party party;
  final VoidCallback onDelete;
  final bool showPayButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(partyBalanceProvider(party.id));
    final balance = balanceAsync.asData?.value;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Name & Phone
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  party.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  party.phone ?? 'No phone',
                  style: const TextStyle(fontSize: 12, color: ErpColors.muted),
                ),
              ],
            ),
          ),

          // Address & Notes
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  party.address ?? 'No address',
                  style: const TextStyle(fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (party.notes != null && party.notes!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    party.notes!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ErpColors.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),

          // Roles
          Expanded(
            flex: 2,
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                if (party.isSupplier) _buildTag('Supplier', ErpColors.info),
                if (party.isCustomer) _buildTag('Customer', ErpColors.success),
                if (party.isTransporter)
                  _buildTag('Transporter', ErpColors.amber),
                if (party.isServiceProvider)
                  _buildTag('Service provider', ErpColors.navy),
                if (party.isMiner) _buildTag('Miner', ErpColors.slate),
              ],
            ),
          ),

          // Signed Net Balance (FN-01)
          Expanded(
            flex: 2,
            child: InkWell(
              onTap: () => PartyLedgerScreen.open(context, party: party),
              borderRadius: BorderRadius.circular(ErpRadii.small),
              child: _buildSignedBalanceDisplay(balance),
            ),
          ),

          // Actions
          SizedBox(
            width: showPayButton ? 168 : 132,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (showPayButton)
                  IconButton(
                    icon: const Icon(
                      LucideIcons.arrowUpRight,
                      size: 16,
                      color: ErpColors.error,
                    ),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Pay',
                    onPressed: () => MakePaymentScreen.open(
                      context,
                      preselectedPartyId: party.id,
                      preselectedDealId: null,
                    ),
                  ),
                IconButton(
                  icon: const Icon(
                    LucideIcons.bookOpen,
                    size: 16,
                    color: ErpColors.navy,
                  ),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'View Ledger Statement',
                  onPressed: () =>
                      PartyLedgerScreen.open(context, party: party),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.pencil, size: 16),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Edit Party',
                  onPressed: () => PartyFormScreen.open(context, party: party),
                ),
                IconButton(
                  icon: const Icon(
                    LucideIcons.trash2,
                    size: 16,
                    color: ErpColors.error,
                  ),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Delete Party',
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(ErpRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildSignedBalanceDisplay(PartyBalanceProjection? balance) {
    if (balance == null) {
      return const Text(
        'PKR 0.00',
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      );
    }

    final pkr = balance.signedNetBalance;
    final isPositive = balance.isReceivable;
    final isNegative = balance.isPayable;

    final color = isPositive
        ? ErpColors.success
        : isNegative
        ? ErpColors.error
        : ErpColors.charcoal;

    final label = isPositive ? '+${pkr.formatPkr()}' : pkr.formatPkr();

    final subtext = isPositive
        ? 'Receivable (Owed to us)'
        : isNegative
        ? 'Payable (We owe)'
        : 'Settled';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: color,
          ),
        ),
        Text(
          subtext,
          style: TextStyle(
            fontSize: 11,
            color: isPositive || isNegative ? color : ErpColors.muted,
          ),
        ),
      ],
    );
  }
}

class _PartyCard extends ConsumerWidget {
  const _PartyCard({
    super.key,
    required this.party,
    required this.onDelete,
    this.showPayButton = false,
  });

  final Party party;
  final VoidCallback onDelete;
  final bool showPayButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(partyBalanceProvider(party.id));
    final balance = balanceAsync.asData?.value;

    final pkr = balance?.signedNetBalance;
    final isPositive = balance?.isReceivable ?? false;
    final isNegative = balance?.isPayable ?? false;

    final balanceLabel = pkr != null
        ? (party.isPayeeRole
              ? formatPartyBalanceDisplay(pkr, isPayeeStyle: true)
              : (isPositive
                    ? '+${pkr.formatPkr()} (Receivable (Owed to us))'
                    : isNegative
                    ? '${pkr.formatPkr()} (Payable (We owe))'
                    : 'PKR 0.00 (Settled)'))
        : 'Loading balance...';

    final shortBalanceStr = pkr != null
        ? (party.isPayeeRole
              ? formatPartyBalanceDisplay(pkr, isPayeeStyle: true)
              : (isPositive ? '+${pkr.formatPkr()}' : pkr.formatPkr()))
        : '...';

    final balanceColor = isPositive
        ? ErpColors.success
        : isNegative
        ? ErpColors.error
        : ErpColors.slate;

    return ExpandableDataCard(
      title: party.name,
      subtitle: party.phone ?? 'No phone',
      leadingIcon: LucideIcons.users,
      primaryAmount: shortBalanceStr,
      primaryAmountColor: balanceColor,
      statusBadge: Wrap(
        spacing: 4,
        children: [
          if (party.isSupplier)
            const CardStatusBadge(
              label: 'Supplier',
              color: ErpColors.amberDark,
              backgroundColor: ErpColors.amberSurface,
            ),
          if (party.isCustomer)
            const CardStatusBadge(
              label: 'Customer',
              color: ErpColors.navy,
              backgroundColor: ErpColors.surfaceLow,
            ),
          if (party.isTransporter)
            const CardStatusBadge(
              label: 'Transporter',
              color: ErpColors.success,
              backgroundColor: ErpColors.successSurface,
            ),
          if (party.isServiceProvider)
            const CardStatusBadge(
              label: 'Service provider',
              color: ErpColors.navy,
              backgroundColor: ErpColors.surfaceLow,
            ),
        ],
      ),
      summaryItems: [
        if (party.address != null && party.address!.isNotEmpty)
          CardSummaryItem(label: 'Address', value: party.address!),
      ],
      detailFields: [
        CardDetailField(
          label: 'Contact Phone',
          value: party.phone ?? 'No phone',
        ),
        CardDetailField(
          label: 'Yard / Address',
          value: party.address ?? 'No address',
        ),
        CardDetailField(
          label: 'Internal Notes',
          value: party.notes ?? 'No notes',
        ),
        CardDetailField(
          label: 'Unified Roles',
          value: [
            if (party.isSupplier) 'Supplier',
            if (party.isCustomer) 'Customer',
            if (party.isTransporter) 'Transporter',
            if (party.isServiceProvider) 'Service provider',
          ].join(' • '),
        ),
        CardDetailField(
          label: 'Signed Balance',
          value: balanceLabel,
          valueColor: balanceColor,
          isEmphasized: true,
        ),
      ],
      actions: [
        if (showPayButton)
          OutlinedButton.icon(
            onPressed: () => MakePaymentScreen.open(
              context,
              preselectedPartyId: party.id,
              preselectedDealId: null,
            ),
            icon: const Icon(LucideIcons.arrowUpRight, size: 14),
            label: const Text('Pay'),
          ),
        Tooltip(
          message: 'View Ledger Statement',
          child: OutlinedButton.icon(
            onPressed: () => PartyLedgerScreen.open(context, party: party),
            icon: const Icon(LucideIcons.bookOpen, size: 14),
            label: const Text('View Ledger Statement'),
          ),
        ),
        IconButton(
          tooltip: 'Edit Party',
          icon: const Icon(LucideIcons.pencil, size: 16),
          onPressed: () => PartyFormScreen.open(context, party: party),
        ),
        IconButton(
          tooltip: 'Delete Party',
          icon: const Icon(
            LucideIcons.trash2,
            size: 16,
            color: ErpColors.error,
          ),
          onPressed: onDelete,
        ),
      ],
    );
  }
}
