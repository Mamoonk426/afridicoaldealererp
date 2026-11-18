import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../features/authentication/ui/pin_unlock_screen.dart';
import '../../../features/sync/ui/widgets/sync_indicator.dart';
import '../../theme/app_theme.dart';
import '../../../core/widgets/erp_motion.dart';
import '../navigation_provider.dart';

class DesktopSidebar extends ConsumerWidget {
  const DesktopSidebar({
    super.key,
    this.onDestinationSelected,
    this.onTruckDriverDirectorySelected,
    this.collapsed = false,
    this.onToggleCollapsed,
  });

  static const expandedWidth = ErpDimensions.sidebarExpanded;
  static const collapsedWidth = ErpDimensions.sidebarCollapsed;

  final ValueChanged<AppNavDestination>? onDestinationSelected;
  final VoidCallback? onTruckDriverDirectorySelected;
  final bool collapsed;
  final VoidCallback? onToggleCollapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(navigationProvider);
    if (collapsed) return _buildCollapsed(context, ref, active);

    return Container(
      width: expandedWidth,
      color: ErpColors.charcoal, // Confirmed dark #111827
      child: Column(
        children: [
          // Brand Header
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
            child: Column(
              children: [
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(ErpRadii.card),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(ErpRadii.card),
                    child: Image.asset(
                      ErpAssets.companyLogo,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Afridi Coal Trader',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 7),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: ErpColors.amber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(ErpRadii.pill),
                      ),
                      child: const Text(
                        'Dealer',
                        style: TextStyle(
                          color: ErpColors.amber,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    const Text(
                      'ERP v1.0',
                      style: TextStyle(
                        color: ErpColors.navigationMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onToggleCollapsed != null)
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Collapse navigation',
                onPressed: onToggleCollapsed,
                icon: const Icon(
                  LucideIcons.chevronsLeft,
                  color: ErpColors.navigationMuted,
                  size: 20,
                ),
              ),
            ),
          const Divider(color: ErpColors.navigationDivider, height: 1),
          const SizedBox(height: 12),
          // Main destinations
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                children: AppNavDestination.values.map((destination) {
                  final isSelected = destination == active;

                  return Padding(
                    key: destination == AppNavDestination.trucksDrivers
                        ? const ValueKey('sidebar_trucks_drivers')
                        : ValueKey('sidebar_${destination.name}'),
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: InkWell(
                      onTap: () {
                        ref
                            .read(navigationProvider.notifier)
                            .select(destination);
                        onDestinationSelected?.call(destination);
                      },
                      borderRadius: BorderRadius.circular(ErpRadii.control),
                      child: AnimatedContainer(
                        duration: ErpMotion.duration(
                          context,
                          ErpMotion.sidebar,
                        ),
                        curve: Curves.easeInOut,
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? ErpColors.navigationSurface
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(ErpRadii.control),
                          border: isSelected
                              ? Border.all(
                                  color: ErpColors.amber.withValues(
                                    alpha: 0.28,
                                  ),
                                  width: 1,
                                )
                              : null,
                        ),
                        child: Row(
                          children: [
                            TweenAnimationBuilder<Color?>(
                              tween: ColorTween(
                                end: isSelected
                                    ? ErpColors.amber
                                    : ErpColors.navigationMuted,
                              ),
                              duration: ErpMotion.duration(
                                context,
                                ErpMotion.sidebar,
                              ),
                              builder: (context, color, child) => Icon(
                                destination.icon,
                                size: 19,
                                color: color,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                destination.label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: isSelected
                                      ? Colors.white
                                      : ErpColors.navigationMuted,
                                ),
                              ),
                            ),
                            AnimatedContainer(
                              duration: ErpMotion.duration(
                                context,
                                ErpMotion.sidebar,
                              ),
                              curve: Curves.easeInOut,
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? ErpColors.amber
                                    : Colors.transparent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          // Status and lock live in the sidebar instead of a global top bar.
          const Divider(color: ErpColors.navigationDivider, height: 1),
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: SyncIndicator(),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: InkWell(
              onTap: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const PinUnlockScreen()),
                );
              },
              borderRadius: BorderRadius.circular(ErpRadii.control),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: ErpColors.navigationSurface,
                  borderRadius: BorderRadius.circular(ErpRadii.control),
                  border: Border.all(color: ErpColors.slate),
                ),
                child: const Row(
                  children: [
                    Icon(
                      LucideIcons.lock,
                      size: 16,
                      color: ErpColors.destructiveSoft,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Lock Terminal',
                        style: TextStyle(
                          color: ErpColors.navigationText,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(LucideIcons.logOut, size: 14, color: ErpColors.muted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCollapsed(
    BuildContext context,
    WidgetRef ref,
    AppNavDestination active,
  ) => Container(
    width: collapsedWidth,
    color: ErpColors.charcoal,
    child: Column(
      children: [
        SizedBox(
          height: 84,
          child: Center(
            child: IconButton(
              tooltip: 'Expand navigation',
              onPressed: onToggleCollapsed,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints.tightFor(width: 64, height: 64),
              icon: Image.asset(
                ErpAssets.companyLogo,
                width: 56,
                height: 56,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        const Divider(color: ErpColors.navigationDivider, height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            children: [
              for (final destination in AppNavDestination.values)
                Padding(
                  key: destination == AppNavDestination.trucksDrivers
                      ? const ValueKey('sidebar_trucks_drivers')
                      : ValueKey('sidebar_${destination.name}'),
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Semantics(
                    label: destination.label,
                    button: true,
                    selected: destination == active,
                    child: Tooltip(
                      message: destination.label,
                      excludeFromSemantics: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(ErpRadii.control),
                        onTap: () {
                          ref
                              .read(navigationProvider.notifier)
                              .select(destination);
                          onDestinationSelected?.call(destination);
                        },
                        child: AnimatedContainer(
                          duration: ErpMotion.duration(
                            context,
                            ErpMotion.sidebar,
                          ),
                          curve: Curves.easeInOut,
                          height: 44,
                          decoration: BoxDecoration(
                            color: destination == active
                                ? ErpColors.amber.withValues(alpha: .15)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(
                              ErpRadii.control,
                            ),
                            border: destination == active
                                ? Border.all(
                                    color: ErpColors.amber.withValues(
                                      alpha: .3,
                                    ),
                                  )
                                : null,
                          ),
                          child: TweenAnimationBuilder<Color?>(
                            tween: ColorTween(
                              end: destination == active
                                  ? ErpColors.amber
                                  : ErpColors.navigationMuted,
                            ),
                            duration: ErpMotion.duration(
                              context,
                              ErpMotion.sidebar,
                            ),
                            builder: (context, color, child) =>
                                Icon(destination.icon, size: 20, color: color),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(color: ErpColors.navigationDivider, height: 1),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: SyncIndicator(compact: true),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: IconButton(
            tooltip: 'Lock Terminal',
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const PinUnlockScreen()),
            ),
            icon: const Icon(
              LucideIcons.lock,
              size: 18,
              color: ErpColors.destructiveSoft,
            ),
          ),
        ),
      ],
    ),
  );
}
