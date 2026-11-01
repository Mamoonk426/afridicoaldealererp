import '../../../app/shell/erp_workspace_route.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../purchases/ui/purchase_draft_screen.dart';
import '../providers/deal_providers.dart';
import 'deal_detail_screen.dart';

/// Screen listing and filtering Coal Deals (CT-029, CT-034).
///
/// Features (CT-034):
/// - Live stream of deals with unique permanent sequence `D-<prefix>-<seq>`.
/// - Status tabs: All Deals, Drafts, Pending Sale, Completed (and Reversed if present).
/// - Dynamic text search by Deal Reference, Supplier, and Customer.
/// - Date range filter using recorded purchase date.
/// - Displays recorded purchase date, supplier, weight MT, and amount.
/// - Invariant: Filters strictly use recorded transaction data, never assumed
///   paid/delivered statuses.
class DealsScreen extends ConsumerStatefulWidget {
  const DealsScreen({super.key});

  @override
  ConsumerState<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends ConsumerState<DealsScreen> {
  DealStatus? _selectedStatus;
  final _searchController = TextEditingController();
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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

  @override
  Widget build(BuildContext context) {
    final dealsAsync = ref.watch(dealsStreamProvider);
    final isCompact = MediaQuery.sizeOf(context).width < 768;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with "New Coal Deal" action
          if (isCompact) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Coal Deals Management',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Manage coal purchases, sales, and transaction records.',
                  style: TextStyle(color: ErpColors.muted, fontSize: 14),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ErpWorkspaceRoute(child: const PurchaseDraftScreen()),
                    ),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('New Coal Deal'),
                ),
              ],
            ),
          ] else ...[
            ErpResponsiveRow(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Coal Deals Management',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Manage coal purchases, sales, and transaction records.',
                        style: TextStyle(color: ErpColors.muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ErpWorkspaceRoute(child: const PurchaseDraftScreen()),
                    ),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('New Coal Deal'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),

          // Main Deals Card
          ErpMetricGrid(
            metrics: [
              ErpMetric(
                'Total Deals',
                dealsAsync.valueOrNull?.length.toString(),
                LucideIcons.receipt,
              ),
              ErpMetric(
                'Completed Sales',
                dealsAsync.valueOrNull
                    ?.where((d) => d.isCompleted)
                    .length
                    .toString(),
                LucideIcons.circleCheck,
                color: ErpColors.success,
              ),
              ErpMetric(
                'Pending Sales',
                dealsAsync.valueOrNull
                    ?.where((d) => d.isPendingSale)
                    .length
                    .toString(),
                LucideIcons.clock,
                color: ErpColors.amberDark,
              ),
              ErpMetric(
                'Draft Deals',
                dealsAsync.valueOrNull
                    ?.where((d) => d.isDraft)
                    .length
                    .toString(),
                LucideIcons.filePen,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Filter Tabs
                  dealsAsync.when(
                    data: (deals) {
                      final reversedCount = deals
                          .where((d) => d.isReversed)
                          .length;
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ErpResponsiveRow(
                          children: [
                            _FilterTab(
                              label: 'All Deals (${deals.length})',
                              isSelected: _selectedStatus == null,
                              onTap: () =>
                                  setState(() => _selectedStatus = null),
                            ),
                            const SizedBox(width: 8),
                            _FilterTab(
                              label:
                                  'Drafts (${deals.where((d) => d.isDraft).length})',
                              isSelected: _selectedStatus == DealStatus.draft,
                              onTap: () => setState(
                                () => _selectedStatus = DealStatus.draft,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterTab(
                              label:
                                  'Pending Sale (${deals.where((d) => d.isPendingSale).length})',
                              isSelected:
                                  _selectedStatus == DealStatus.pendingSale,
                              onTap: () => setState(
                                () => _selectedStatus = DealStatus.pendingSale,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _FilterTab(
                              label:
                                  'Completed (${deals.where((d) => d.isCompleted).length})',
                              isSelected:
                                  _selectedStatus == DealStatus.completed,
                              onTap: () => setState(
                                () => _selectedStatus = DealStatus.completed,
                              ),
                            ),
                            if (reversedCount > 0) ...[
                              const SizedBox(width: 8),
                              _FilterTab(
                                label: 'Reversed ($reversedCount)',
                                isSelected:
                                    _selectedStatus == DealStatus.reversed,
                                onTap: () => setState(
                                  () => _selectedStatus = DealStatus.reversed,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                    loading: () => const ErpResponsiveRow(
                      children: [
                        _FilterTab(label: 'All Deals', isSelected: true),
                      ],
                    ),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 20),

                  // Search and Date Filter Bar
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 260,
                          maxWidth: 440,
                        ),
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search deal #, supplier, or customer...',
                            prefixIcon: const Icon(
                              LucideIcons.search,
                              size: 18,
                            ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(LucideIcons.x, size: 16),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            isDense: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(LucideIcons.calendar, size: 16),
                        label: Text(
                          _dateRange == null
                              ? 'All Dates'
                              : '${_dateRange!.start.day}/${_dateRange!.start.month} - ${_dateRange!.end.day}/${_dateRange!.end.month}/${_dateRange!.end.year}',
                        ),
                        onPressed: _pickDateRange,
                      ),
                      if (_dateRange != null)
                        TextButton.icon(
                          onPressed: () => setState(() => _dateRange = null),
                          icon: const Icon(LucideIcons.x, size: 14),
                          label: const Text('Reset Date'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Deals List or Empty State
                  dealsAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Error loading deals: $err'),
                    ),
                    data: (deals) {
                      if (deals.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 48),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ErpColors.canvas,
                            borderRadius: BorderRadius.circular(
                              ErpRadii.control,
                            ),
                            border: Border.all(color: ErpColors.border),
                          ),
                          child: const Column(
                            children: [
                              Icon(
                                LucideIcons.briefcase,
                                size: 40,
                                color: ErpColors.muted,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'No coal deals registered yet',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Each deal records one purchase with permanent sequence D-<prefix>-<seq>.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ErpColors.muted,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      // Apply local in-memory filters (CT-034)
                      var filtered = deals;
                      if (_selectedStatus != null) {
                        filtered = filtered
                            .where((d) => d.status == _selectedStatus)
                            .toList();
                      }

                      if (_searchController.text.trim().isNotEmpty) {
                        final q = _searchController.text.trim().toLowerCase();
                        filtered = filtered.where((d) {
                          final matchNum = d.dealNumber.toLowerCase().contains(
                            q,
                          );
                          final matchSup =
                              d.supplierName?.toLowerCase().contains(q) ??
                              false;
                          final matchCust =
                              d.customerName?.toLowerCase().contains(q) ??
                              false;
                          return matchNum || matchSup || matchCust;
                        }).toList();
                      }

                      if (_dateRange != null) {
                        filtered = filtered.where((d) {
                          if (d.purchaseDate == null) return false;
                          final dt = d.purchaseDate!.toDateTime();
                          return !dt.isBefore(_dateRange!.start) &&
                              !dt.isAfter(
                                _dateRange!.end.add(const Duration(days: 1)),
                              );
                        }).toList();
                      }

                      if (filtered.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ErpColors.canvas,
                            borderRadius: BorderRadius.circular(
                              ErpRadii.control,
                            ),
                            border: Border.all(color: ErpColors.border),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                LucideIcons.searchX,
                                size: 36,
                                color: ErpColors.muted,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'No coal deals match your filter',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: ErpColors.charcoal,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Try clearing the search query, date filter, or selecting "All Deals".',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ErpColors.muted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton(
                                onPressed: () {
                                  setState(() {
                                    _selectedStatus = null;
                                    _searchController.clear();
                                    _dateRange = null;
                                  });
                                },
                                child: const Text('Reset Filters'),
                              ),
                            ],
                          ),
                        );
                      }

                      if (MediaQuery.sizeOf(context).width >= 900) {
                        return ErpDataGrid(
                          columns: const [
                            'Deal ID',
                            'Date',
                            'Supplier',
                            'Customer',
                            'Truck',
                            'Quantity (MT)',
                            'Purchase Amount',
                            'Sale Amount',
                            'Status',
                          ],
                          numericColumns: const {5, 6, 7},
                          rows: [
                            for (final deal in filtered)
                              [
                                TextButton(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => deal.isDraft
                                          ? PurchaseDraftScreen(dealId: deal.id)
                                          : DealDetailScreen(dealId: deal.id),
                                    ),
                                  ),
                                  child: Text(deal.dealNumber),
                                ),
                                Text(deal.purchaseDate?.formatIso() ?? '—'),
                                Text(deal.supplierName ?? '—'),
                                Text(deal.customerName ?? 'Not assigned'),
                                Text(deal.truckPlate ?? '—'),
                                Text(deal.purchasedWeight?.format() ?? '—'),
                                Text(deal.purchaseTotal?.formatPkr() ?? '—'),
                                Text(deal.saleTotal?.formatPkr() ?? '—'),
                                Text(
                                  deal.status == DealStatus.pendingSale
                                      ? 'Pending Sale'
                                      : deal.status == DealStatus.completed
                                      ? 'Completed'
                                      : deal.status == DealStatus.draft
                                      ? 'Draft (Unposted)'
                                      : 'Reversed',
                                ),
                              ],
                          ],
                        );
                      }
                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final deal = filtered[index];
                          return _DealRow(deal: deal);
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DealRow extends StatelessWidget {
  const _DealRow({required this.deal});

  final Deal deal;

  @override
  Widget build(BuildContext context) {
    final (badgeLabel, badgeColor, badgeBg) = switch (deal.status) {
      DealStatus.draft => (
        'Draft (Unposted)',
        ErpColors.slate,
        ErpColors.surfaceLow,
      ),
      DealStatus.pendingSale => (
        'Pending Sale',
        ErpColors.amberDark,
        ErpColors.amberSurface,
      ),
      DealStatus.completed => (
        'Completed',
        ErpColors.success,
        ErpColors.success.withValues(alpha: 0.1),
      ),
      DealStatus.reversed => (
        'Reversed',
        ErpColors.error,
        ErpColors.errorSurface,
      ),
    };

    final purchaseDateStr = deal.purchaseDate != null
        ? 'Purchase Date: ${deal.purchaseDate!.toIsoDate()}'
        : (deal.isDraft ? 'Purchase Date: Not set' : 'Purchase Date: —');

    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => deal.isDraft
              ? PurchaseDraftScreen(dealId: deal.id)
              : DealDetailScreen(dealId: deal.id),
        ),
      ),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: ErpResponsiveRow(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: ErpColors.surfaceLow,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                LucideIcons.package,
                size: 20,
                color: ErpColors.slate,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ErpResponsiveRow(
                    children: [
                      Text(
                        deal.dealNumber,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '•  $purchaseDateStr',
                        style: const TextStyle(
                          fontSize: 13,
                          color: ErpColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Seq #${deal.localSequence} • Prefix: ${deal.devicePrefix}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: ErpColors.muted,
                        ),
                      ),
                      if (deal.supplierName != null)
                        Text(
                          'Supplier: ${deal.supplierName}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ErpColors.charcoal,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      if (deal.purchasedWeight != null &&
                          deal.purchaseTotal != null)
                        Text(
                          '${deal.purchasedWeight!.format()} • ${deal.purchaseTotal!.format()}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ErpColors.slate,
                          ),
                        ),
                      if (deal.customerName != null)
                        Text(
                          'Customer: ${deal.customerName}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ErpColors.navy,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
              ),
              child: Text(
                badgeLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: badgeColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({required this.label, required this.isSelected, this.onTap});

  final String label;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ErpRadii.control),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? ErpColors.amberSurface : ErpColors.surfaceLow,
          borderRadius: BorderRadius.circular(ErpRadii.control),
          border: Border.all(
            color: isSelected ? ErpColors.amber : ErpColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? ErpColors.amberDark : ErpColors.slate,
          ),
        ),
      ),
    );
  }
}
