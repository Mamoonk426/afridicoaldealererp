import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/accounting/projections_providers.dart';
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

    try {
      await ref.read(partyServiceProvider).deleteParty(party.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Party "${party.name}" deleted successfully.'),
          backgroundColor: ErpColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: ErpColors.error,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final partiesAsync = ref.watch(filteredPartiesProvider);
    final activeRole = ref.watch(partyRoleFilterProvider);
    final isCompact = MediaQuery.sizeOf(context).width < 768;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          if (isCompact) ...[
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
              child: isCompact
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
                        const SizedBox(width: 16),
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
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),

          // Parties Table / List
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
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
                data: (items) {
                  if (items.isEmpty) {
                    return _buildEmptyState();
                  }

                  return Column(
                    children: [
                      _buildTableHeader(),
                      const Divider(),
                      ...items.map(
                        (party) => _PartyRow(
                          key: ValueKey(party.id.value),
                          party: party,
                          onDelete: () => _deleteParty(party),
                        ),
                      ),
                    ],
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
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) =>
          ref.read(partyRoleFilterProvider.notifier).state = role,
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
  const _PartyRow({super.key, required this.party, required this.onDelete});

  final Party party;
  final VoidCallback onDelete;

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
                if (party.isMiner) _buildTag('Miner', ErpColors.slate),
              ],
            ),
          ),

          // Signed Net Balance (FN-01)
          Expanded(
            flex: 2,
            child: InkWell(
              onTap: () => PartyLedgerScreen.open(context, party: party),
              borderRadius: BorderRadius.circular(4),
              child: _buildSignedBalanceDisplay(balance),
            ),
          ),

          // Actions
          SizedBox(
            width: 132,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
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
        borderRadius: BorderRadius.circular(4),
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
