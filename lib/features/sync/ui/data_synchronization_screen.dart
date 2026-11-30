import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/database/app_database.dart';
import '../../../core/sync/models/sync_conflict.dart';
import '../../../core/sync/providers/sync_providers.dart';
import '../models/sync_summary_stats.dart';
import '../providers/sync_dashboard_providers.dart';

/// Data Synchronization Management Screen (CT-082 / Frontend Spec Screen 30).
class DataSynchronizationScreen extends ConsumerStatefulWidget {
  const DataSynchronizationScreen({super.key});

  @override
  ConsumerState<DataSynchronizationScreen> createState() =>
      _DataSynchronizationScreenState();
}

class _DataSynchronizationScreenState
    extends ConsumerState<DataSynchronizationScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(syncSummaryStatsProvider);
    final isOnline = stats.isOnline;
    final syncControllerState = ref.watch(manualSyncControllerProvider);
    final isSyncing = syncControllerState.isLoading;

    final outboxEvents =
        ref.watch(outboxEventsStreamProvider).valueOrNull ?? [];
    final conflicts = ref.watch(syncConflictsStreamProvider).valueOrNull ?? [];
    final watermarks =
        ref.watch(syncWatermarksStreamProvider).valueOrNull ?? [];
    final dependencyQueue =
        ref.watch(syncDependencyQueueStreamProvider).valueOrNull ?? [];

    return ErpContentScaffold(
      backgroundColor: ErpColors.canvas,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(ErpSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Section: Title & Controls
            _buildHeader(context, isOnline, isSyncing),
            const SizedBox(height: 16),

            // Invariant / Offline Guarantee Banner
            _buildOfflineNoticeBanner(isOnline),
            const SizedBox(height: 16),
            _buildRecoveryReadiness(
              stats,
              syncControllerState.valueOrNull,
              ref.watch(outboxEventsStreamProvider).hasValue &&
                  ref.watch(syncConflictsStreamProvider).hasValue &&
                  ref.watch(syncDependencyQueueStreamProvider).hasValue,
            ),
            const SizedBox(height: 16),

            // Feedback Banner from manual sync action
            if (syncControllerState.hasValue &&
                syncControllerState.value != null) ...[
              _buildSyncResultBanner(syncControllerState.value!),
              const SizedBox(height: 16),
            ] else if (syncControllerState.hasError) ...[
              _buildErrorBanner(syncControllerState.error.toString()),
              const SizedBox(height: 16),
            ] else if (stats.syncErrorMessage != null &&
                stats.syncErrorMessage!.isNotEmpty) ...[
              _buildErrorBanner(stats.syncErrorMessage!),
              const SizedBox(height: 16),
            ],

            // KPI Summary Row
            _buildKpiSummaryGrid(stats),
            const SizedBox(height: 24),

            // Tabs for Queue, Conflicts, and Watermarks
            Card(
              child: Column(
                children: [
                  TabBar(
                    controller: _tabController,
                    labelColor: ErpColors.navy,
                    unselectedLabelColor: ErpColors.muted,
                    indicatorColor: ErpColors.navy,
                    tabs: [
                      Tab(
                        icon: const Icon(LucideIcons.arrowUpRight, size: 16),
                        text: 'Activity (${outboxEvents.length})',
                      ),
                      Tab(
                        icon: const Icon(LucideIcons.triangleAlert, size: 16),
                        text: 'Conflicts (${conflicts.length})',
                      ),
                      Tab(
                        icon: const Icon(LucideIcons.database, size: 16),
                        text: 'Waiting (${dependencyQueue.length})',
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 520,
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildOutboxTab(outboxEvents),
                        _buildConflictsTab(conflicts),
                        _buildWatermarksTab(watermarks, dependencyQueue),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isOnline, bool isSyncing) {
    return ErpResponsiveRow(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Data Synchronization',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 4),
              const Text(
                'Review pending changes, synchronization history, and records requiring attention.',
                style: TextStyle(color: ErpColors.muted, fontSize: 14),
              ),
            ],
          ),
        ),
        ErpResponsiveRow(
          children: [
            _buildConnectivityPill(isOnline),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              key: const ValueKey('manual_sync_button'),
              onPressed: isSyncing
                  ? null
                  : () async {
                      await ref
                          .read(manualSyncControllerProvider.notifier)
                          .triggerSync(forceRetry: true);
                    },
              icon: isSyncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(LucideIcons.refreshCw, size: 16),
              label: Text(isSyncing ? 'Syncing...' : 'Sync Now'),
              style: ElevatedButton.styleFrom(
                backgroundColor: ErpColors.navy,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRecoveryReadiness(
    SyncSummaryStats stats,
    SyncExecutionResult? lastSync,
    bool queuesLoaded,
  ) {
    final clearQueue =
        stats.pendingCount == 0 &&
        stats.inFlightCount == 0 &&
        stats.failedCount == 0 &&
        stats.openConflictsCount == 0 &&
        stats.dependencyQueueCount == 0;
    final ready = queuesLoaded && clearQueue && lastSync?.isSuccess == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Before reinstalling another device',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              ready
                  ? 'This device has no queued or failed changes after a successful Sync Now. Sign in on the reinstalled device to download cloud records.'
                  : 'Keep this device installed. Connect to the internet, tap Sync Now, then resolve any queued, failed, or conflicted changes before reinstalling the other device.',
            ),
            const SizedBox(height: 6),
            Text(
              'Pending: ${stats.pendingCount}  •  In flight: ${stats.inFlightCount}  •  Failed: ${stats.failedCount}  •  Conflicts: ${stats.openConflictsCount}',
            ),
            const SizedBox(height: 6),
            const Text(
              'Changes saved only on a removed device cannot be recovered from the cloud.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectivityPill(bool isOnline) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isOnline ? ErpColors.successSurface : ErpColors.surfaceLow,
        borderRadius: BorderRadius.circular(ErpRadii.pill),
        border: Border.all(
          color: isOnline
              ? ErpColors.success.withValues(alpha: 0.3)
              : ErpColors.border,
        ),
      ),
      child: ErpResponsiveRow(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isOnline ? ErpColors.success : ErpColors.slate,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isOnline ? 'Online (Connected)' : 'Offline Mode',
            key: const ValueKey('network_status_text'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isOnline ? ErpColors.success : ErpColors.slate,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineNoticeBanner(bool isOnline) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOnline ? ErpColors.surfaceLow : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(
          color: isOnline ? ErpColors.border : const Color(0xFFFDE68A),
        ),
      ),
      child: ErpResponsiveRow(
        children: [
          Icon(
            isOnline ? LucideIcons.shieldCheck : LucideIcons.cloudOff,
            size: 20,
            color: isOnline ? ErpColors.slate : const Color(0xFFB45309),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isOnline
                  ? 'Your changes are saved on this device and synchronized when a connection is available.'
                  : 'You can continue working offline. Connect to the internet to sync your saved changes.',
              style: TextStyle(
                fontSize: 13,
                color: isOnline ? ErpColors.charcoal : const Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncResultBanner(SyncExecutionResult result) {
    if (!result.isOnline) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(ErpRadii.small),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: ErpResponsiveRow(
          children: [
            const Icon(LucideIcons.info, size: 20, color: Color(0xFFB45309)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                result.errorMessage ??
                    'Device is offline. Changes remain saved locally.',
                style: const TextStyle(fontSize: 13, color: Color(0xFF92400E)),
              ),
            ),
          ],
        ),
      );
    }

    if (!result.isSuccess) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFEE2E2),
          borderRadius: BorderRadius.circular(ErpRadii.small),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: ErpResponsiveRow(
          children: [
            const Icon(
              LucideIcons.circleAlert,
              size: 20,
              color: ErpColors.error,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Sync completed with issues: ${result.errorMessage}',
                style: const TextStyle(fontSize: 13, color: ErpColors.error),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ErpColors.successSurface,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: ErpColors.success.withValues(alpha: 0.3)),
      ),
      child: ErpResponsiveRow(
        children: [
          const Icon(
            LucideIcons.checkCircle2,
            size: 20,
            color: ErpColors.success,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Sync successful: ${result.pushedCount} changes sent, ${result.pulledCount} received.',
              key: const ValueKey('sync_success_banner_text'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ErpColors.success,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String error) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: ErpResponsiveRow(
        children: [
          const Icon(LucideIcons.circleAlert, size: 20, color: ErpColors.error),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Sync error encountered: $error',
              style: const TextStyle(fontSize: 13, color: ErpColors.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiSummaryGrid(SyncSummaryStats stats) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 800;
        final cardWidth = isNarrow
            ? (constraints.maxWidth - 12) / 2
            : (constraints.maxWidth - 50) / 6;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _buildStatCard(
              'Queued',
              stats.pendingCount.toString(),
              LucideIcons.clock,
              const Color(0xFFB45309),
              cardWidth,
            ),
            _buildStatCard(
              'Sending',
              stats.inFlightCount.toString(),
              LucideIcons.refreshCw,
              const Color(0xFF0284C7),
              cardWidth,
            ),
            _buildStatCard(
              'Synced',
              stats.syncedCount.toString(),
              LucideIcons.cloudCheck,
              ErpColors.success,
              cardWidth,
            ),
            _buildStatCard(
              'Errors',
              stats.failedCount.toString(),
              LucideIcons.circleAlert,
              ErpColors.error,
              cardWidth,
            ),
            _buildStatCard(
              'Conflicts',
              stats.openConflictsCount.toString(),
              LucideIcons.triangleAlert,
              const Color(0xFFD97706),
              cardWidth,
            ),
            _buildStatCard(
              'Waiting',
              stats.dependencyQueueCount.toString(),
              LucideIcons.gitFork,
              ErpColors.slate,
              cardWidth,
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
    double width,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ErpColors.surface,
        borderRadius: BorderRadius.circular(ErpRadii.card),
        border: Border.all(
          color: ErpColors.borderStrong.withValues(alpha: 0.65),
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060f172a),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpResponsiveRow(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ErpColors.muted,
                ),
              ),
              Icon(icon, size: 16, color: color),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            key: ValueKey('kpi_stat_$label'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOutboxTab(List<SyncOutboxData> events) {
    final filtered = events.where((e) {
      if (_statusFilter == 'all') return true;
      return e.status == _statusFilter;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                const Text(
                  'Filter Status: ',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                _buildFilterChoice('all', 'All (${events.length})'),
                _buildFilterChoice(
                  'pending',
                  'Pending (${events.where((e) => e.status == 'pending').length})',
                ),
                _buildFilterChoice(
                  'synced',
                  'Synced (${events.where((e) => e.status == 'synced').length})',
                ),
                _buildFilterChoice(
                  'failed',
                  'Failed (${events.where((e) => e.status == 'failed').length})',
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        LucideIcons.inbox,
                        size: 40,
                        color: ErpColors.muted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _statusFilter == 'all'
                            ? 'No changes to display.'
                            : 'No changes match this filter.',
                        style: const TextStyle(color: ErpColors.muted),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return ListTile(
                      leading: _buildOutboxStatusBadge(item.status),
                      title: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            _recordLabel(item.aggregateType),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: ErpColors.surfaceLow,
                              borderRadius: BorderRadius.circular(
                                ErpRadii.small,
                              ),
                              border: Border.all(color: ErpColors.border),
                            ),
                            child: Text(
                              _changeLabel(item.eventType),
                              style: const TextStyle(
                                fontSize: 11,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            'Saved: ${item.createdAt.toLocal()}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: ErpColors.muted,
                              fontFamily: 'Inter',
                            ),
                          ),
                          if (item.lastError != null) ...[
                            const SizedBox(height: 4),
                            const Text(
                              'This change needs attention. Try Sync Now.',
                              style: TextStyle(
                                fontSize: 12,
                                color: ErpColors.error,
                              ),
                            ),
                          ],
                          if (item.syncedAt != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Synced at: ${item.syncedAt!.toLocal()}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: ErpColors.success,
                              ),
                            ),
                          ],
                        ],
                      ),
                      trailing: IconButton(
                        icon: const Icon(
                          LucideIcons.info,
                          size: 18,
                          color: ErpColors.slate,
                        ),
                        tooltip: 'View change details',
                        onPressed: () => _openOperationDetails(context, item),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFilterChoice(String value, String label) {
    final isSelected = _statusFilter == value;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: isSelected ? Colors.white : ErpColors.charcoal,
        ),
      ),
      selected: isSelected,
      selectedColor: ErpColors.navy,
      onSelected: (_) {
        setState(() {
          _statusFilter = value;
        });
      },
    );
  }

  Widget _buildOutboxStatusBadge(String status) {
    Color bg;
    Color fg;
    String label;
    IconData icon;

    switch (status) {
      case 'pending':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        label = 'PENDING';
        icon = LucideIcons.clock;
        break;
      case 'in_flight':
        bg = const Color(0xFFE0F2FE);
        fg = const Color(0xFF0284C7);
        label = 'SENDING';
        icon = LucideIcons.refreshCw;
        break;
      case 'synced':
        bg = ErpColors.successSurface;
        fg = ErpColors.success;
        label = 'SYNCED';
        icon = LucideIcons.check;
        break;
      case 'failed':
      default:
        bg = const Color(0xFFFEE2E2);
        fg = ErpColors.error;
        label = 'FAILED';
        icon = LucideIcons.circleAlert;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(ErpRadii.pill),
      ),
      child: ErpResponsiveRow(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConflictsTab(List<SyncConflictRecord> conflicts) {
    if (conflicts.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.checkCircle2, size: 40, color: ErpColors.success),
            SizedBox(height: 12),
            Text(
              'No synchronization conflicts recorded.',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ErpColors.charcoal,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'No conflicting changes need your attention.',
              style: TextStyle(color: ErpColors.muted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: const Color(0xFFFFFBEB),
          child: const ErpResponsiveRow(
            children: [
              Icon(LucideIcons.shieldAlert, size: 18, color: Color(0xFFD97706)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Review conflicting changes carefully. Marking a conflict as reviewed does not change any posted transactions.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            itemCount: conflicts.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final conflict = conflicts[index];
              final isOpen = conflict.isOpen;

              return ListTile(
                leading: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isOpen
                        ? const Color(0xFFFEF3C7)
                        : ErpColors.surfaceLow,
                    borderRadius: BorderRadius.circular(ErpRadii.small),
                    border: Border.all(
                      color: isOpen
                          ? const Color(0xFFFDE68A)
                          : ErpColors.border,
                    ),
                  ),
                  child: Text(
                    isOpen ? 'OPEN' : 'RESOLVED',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isOpen ? const Color(0xFFB45309) : ErpColors.slate,
                    ),
                  ),
                ),
                title: Text(
                  _conflictLabel(conflict.conflictType),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      _conflictDescription(conflict.conflictType),
                      style: const TextStyle(
                        fontSize: 12,
                        color: ErpColors.muted,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Created: ${conflict.createdAt.toLocal()}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: ErpColors.slate,
                      ),
                    ),
                  ],
                ),
                trailing:
                    isOpen &&
                        conflict.conflictType ==
                            ConflictType.mutableRecordConflict
                    ? const Tooltip(
                        message: 'Competing edits need manual reconciliation.',
                        child: Icon(LucideIcons.triangleAlert),
                      )
                    : isOpen
                    ? OutlinedButton(
                        key: ValueKey('resolve_conflict_${conflict.id}'),
                        onPressed: () =>
                            _confirmResolveConflict(context, conflict),
                        child: const Text('Mark Resolved'),
                      )
                    : const Icon(
                        LucideIcons.checkCheck,
                        size: 20,
                        color: ErpColors.success,
                      ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildWatermarksTab(
    List<SyncWatermark> watermarks,
    List<SyncDependencyQueueData> dependencyQueue,
  ) {
    final history = watermarks
        .where(
          (w) => w.streamName == 'cloud_push' || w.streamName == 'cloud_pull',
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Synchronization Progress',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: ErpColors.charcoal,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'See the most recent synchronization activity.',
          style: TextStyle(fontSize: 13, color: ErpColors.muted),
        ),
        const SizedBox(height: 16),
        if (history.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'No synchronization history yet.',
              style: TextStyle(color: ErpColors.muted),
            ),
          )
        else
          ...history.map(
            (w) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const Icon(
                  LucideIcons.bookmarkCheck,
                  color: ErpColors.navy,
                ),
                title: Text(
                  w.streamName == 'cloud_push'
                      ? 'Changes sent'
                      : 'Changes received',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Last updated: ${w.updatedAt.toLocal()}',
                  style: const TextStyle(fontSize: 12, fontFamily: 'Inter'),
                ),
              ),
            ),
          ),
        const SizedBox(height: 24),
        const Text(
          'Changes Waiting for Related Records',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: ErpColors.charcoal,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'These changes are waiting for related deals, parties or other records to arrive.',
          style: TextStyle(fontSize: 13, color: ErpColors.muted),
        ),
        const SizedBox(height: 12),
        if (dependencyQueue.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'No changes are waiting for related records.',
              style: TextStyle(color: ErpColors.muted),
            ),
          )
        else
          ...dependencyQueue.map(
            (d) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(
                  LucideIcons.gitPullRequestDraft,
                  color: ErpColors.amberDark,
                ),
                title: Text(
                  'Waiting for ${_recordLabel(d.missingAggregateType).toLowerCase()}',
                ),
                subtitle: Text('Waiting since: ${d.createdAt.toLocal()}'),
              ),
            ),
          ),
      ],
    );
  }

  String _recordLabel(String type) => switch (type.toUpperCase()) {
    'PAYMENT_VOUCHER' => 'Payment voucher',
    'DEAL' || 'DRAFT_DEAL' => 'Coal deal',
    'DEAL_SALE' || 'SALE' => 'Sale',
    'PURCHASE' || 'DEAL_PURCHASE' => 'Purchase',
    'PARTY' => 'Trading party',
    'BANK_ACCOUNT' || 'ACCOUNT' => 'Bank or cash account',
    'TRUCK' => 'Truck',
    'DRIVER' => 'Driver',
    'DELIVERY' => 'Delivery',
    'EXPENSE_VOUCHER' => 'Expense',
    'DEALER_PROFILE' => 'Business profile',
    _ => 'Business record',
  };

  String _changeLabel(String type) => switch (type.toUpperCase()) {
    'PURCHASE_CONFIRMED' => 'Purchase confirmed',
    'SALE_FINALIZED' => 'Sale completed',
    'PAYMENT_RECEIVED' => 'Payment received',
    'PAYMENT_MADE' => 'Payment made',
    'PAYMENT_RECORDED' => 'Payment recorded',
    'INTERNAL_TRANSFER_POSTED' => 'Money transferred',
    'OWNER_DRAWING_POSTED' => 'Owner withdrawal',
    'MUTABLE_RECORD_CHANGED' => 'Record updated',
    'FINANCIAL_REVERSAL_POSTED' => 'Transaction reversed',
    'FINANCIAL_REVERSAL_REISSUED' => 'Transaction corrected',
    'DEAL.DELIVERY_CONFIRMED' => 'Delivery confirmed',
    'DEAL.SHORTAGE_APPROVED' => 'Shortage approved',
    _ => 'Record change',
  };

  String _conflictLabel(ConflictType type) => switch (type) {
    ConflictType.postedFinancialDivergence => 'Financial record mismatch',
    ConflictType.missingParentDependency => 'Related record missing',
    ConflictType.concurrentDraftEdit => 'Competing draft changes',
    ConflictType.mutableRecordConflict => 'Concurrent record edit',
  };

  String _conflictDescription(ConflictType type) => switch (type) {
    ConflictType.postedFinancialDivergence =>
      'The devices have different values for a posted transaction.',
    ConflictType.missingParentDependency =>
      'A related record is not yet available on this device.',
    ConflictType.concurrentDraftEdit || ConflictType.mutableRecordConflict =>
      'The same record was edited on more than one device.',
  };

  void _openOperationDetails(BuildContext context, SyncOutboxData item) {
    ErpWorkflowScreen.open(
      context,
      routeName: '/settings/sync/operations/${item.operationId}',
      builder: (ctx) => ErpWorkflowScreen(
        title: _recordLabel(item.aggregateType),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _changeLabel(item.eventType),
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              _buildOutboxStatusBadge(item.status),
              const SizedBox(height: 12),
              Text('Saved: ${item.createdAt.toLocal()}'),
              if (item.syncedAt != null)
                Text('Synced: ${item.syncedAt!.toLocal()}'),
              if (item.nextRetryAt != null)
                Text('Next retry: ${item.nextRetryAt!.toLocal()}'),
              if (item.lastError != null)
                const Text(
                  'This change needs attention. Try Sync Now or contact support.',
                ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmResolveConflict(
    BuildContext context,
    SyncConflictRecord conflict,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Acknowledge & Resolve Conflict'),
        content: const Text(
          'Mark this conflict as reviewed?\n\n'
          'The existing posted transaction records remain unchanged. Review the affected business records before continuing.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref
                  .read(manualSyncControllerProvider.notifier)
                  .resolveConflict(conflict.id);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: ErpColors.navy,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Resolution'),
          ),
        ],
      ),
    );
  }
}
