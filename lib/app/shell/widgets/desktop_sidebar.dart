import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/widgets/status_chip.dart';
import '../../theme/app_theme.dart';
import '../lock_terminal.dart';
import '../navigation_provider.dart';

class DesktopSidebar extends ConsumerWidget {
  const DesktopSidebar({
    super.key,
    this.onDestinationSelected,
    this.onTruckDriverDirectorySelected,
    this.collapsed = false,
    this.onToggleCollapsed,
  });

  static const expandedWidth = 240.0;
  static const collapsedWidth = 72.0;

  final ValueChanged<AppNavDestination>? onDestinationSelected;
  final VoidCallback? onTruckDriverDirectorySelected;
  final bool collapsed;
  final VoidCallback? onToggleCollapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(navigationProvider);
    final tokens = context.erp;
    return Container(
      color: ErpColors.charcoal,
      child: SizedBox(
        width: collapsed
            ? tokens.sizes.sidebarCollapsed
            : tokens.sizes.sidebarExpanded,
        child: SafeArea(
          right: false,
          child: Column(
            children: [
              _BrandHeader(
                collapsed: collapsed,
                onToggleCollapsed: onToggleCollapsed,
              ),
              Divider(color: ErpColors.slate.withValues(alpha: .55), height: 1),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: collapsed
                        ? tokens.spacing.xs
                        : tokens.spacing.sm,
                    vertical: tokens.spacing.sm,
                  ),
                  children: [
                    for (final destination in AppNavDestination.values)
                      Padding(
                        key: destination == AppNavDestination.trucksDrivers
                            ? const ValueKey('sidebar_trucks_drivers')
                            : ValueKey('sidebar_${destination.name}'),
                        padding: EdgeInsets.only(bottom: tokens.spacing.xxs),
                        child: _NavigationItem(
                          destination: destination,
                          selected: destination == active,
                          collapsed: collapsed,
                          onTap: () {
                            ref
                                .read(navigationProvider.notifier)
                                .select(destination);
                            onDestinationSelected?.call(destination);
                          },
                        ),
                      ),
                  ],
                ),
              ),
              Divider(color: ErpColors.slate.withValues(alpha: .55), height: 1),
              _LockAction(
                collapsed: collapsed,
                onTap: () => lockTerminal(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({
    required this.collapsed,
    required this.onToggleCollapsed,
  });

  final bool collapsed;
  final VoidCallback? onToggleCollapsed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    if (collapsed) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: tokens.spacing.sm),
        child: SizedBox.square(
          dimension: tokens.sizes.mobileTapTarget,
          child: IconButton(
            tooltip: 'Expand navigation',
            onPressed: onToggleCollapsed,
            padding: EdgeInsets.all(tokens.spacing.xxs),
            icon: ClipRRect(
              borderRadius: BorderRadius.circular(tokens.radii.control),
              child: Image.asset(ErpAssets.companyLogo, fit: BoxFit.cover),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.all(tokens.spacing.md),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(tokens.radii.control),
            child: Image.asset(
              ErpAssets.companyLogo,
              width: tokens.sizes.shellBrandLogo,
              height: tokens.sizes.shellBrandLogo,
              fit: BoxFit.cover,
            ),
          ),
          SizedBox(width: tokens.spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Afridi Coal Trader',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: ErpColors.surface),
                ),
                SizedBox(height: tokens.spacing.xxs),
                Wrap(
                  spacing: tokens.spacing.xs,
                  runSpacing: tokens.spacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const StatusChip.custom(
                      label: 'Dealer',
                      color: ErpColors.amber,
                    ),
                    Text(
                      'ERP v1.0',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: ErpColors.borderStrong),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onToggleCollapsed != null)
            IconButton(
              tooltip: 'Collapse navigation',
              onPressed: onToggleCollapsed,
              icon: const Icon(LucideIcons.panelLeftClose),
              color: ErpColors.borderStrong,
            ),
        ],
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.destination,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final AppNavDestination destination;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    final foreground = selected ? ErpColors.amber : ErpColors.borderStrong;
    final item = Semantics(
      label: destination.label,
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? ErpColors.amber.withValues(alpha: .14)
            : ErpColors.charcoal,
        borderRadius: BorderRadius.circular(tokens.radii.control),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(tokens.radii.control),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: tokens.sizes.mobileTapTarget,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: tokens.spacing.sm),
              child: Row(
                mainAxisAlignment: collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  Icon(destination.icon, color: foreground, size: 20),
                  if (!collapsed) ...[
                    SizedBox(width: tokens.spacing.sm),
                    Expanded(
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: selected
                              ? ErpColors.surface
                              : ErpColors.borderStrong,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(
                        LucideIcons.chevronRight,
                        color: foreground,
                        size: 16,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return collapsed
        ? Tooltip(
            message: destination.label,
            excludeFromSemantics: true,
            child: item,
          )
        : item;
  }
}

class _LockAction extends StatelessWidget {
  const _LockAction({required this.collapsed, required this.onTap});

  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    return Padding(
      padding: EdgeInsets.all(tokens.spacing.sm),
      child: Tooltip(
        message: 'Lock Terminal',
        excludeFromSemantics: !collapsed,
        child: Material(
          color: ErpColors.navySoft,
          borderRadius: BorderRadius.circular(tokens.radii.control),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(tokens.radii.control),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: tokens.sizes.mobileTapTarget,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: tokens.spacing.sm),
                child: Row(
                  mainAxisAlignment: collapsed
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  children: [
                    const Icon(LucideIcons.lock, color: ErpColors.error),
                    if (!collapsed) ...[
                      SizedBox(width: tokens.spacing.sm),
                      Expanded(
                        child: Text(
                          'Lock Terminal',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: ErpColors.surface,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      const Icon(
                        LucideIcons.logOut,
                        color: ErpColors.borderStrong,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
