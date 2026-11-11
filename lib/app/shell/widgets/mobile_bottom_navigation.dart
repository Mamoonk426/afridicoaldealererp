import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../models/mobile_tab.dart';
import '../navigation_provider.dart';

class MobileBottomNavigation extends StatelessWidget {
  const MobileBottomNavigation({
    super.key,
    required this.currentDestination,
    required this.onTabSelected,
    this.isMoreMenuOpen = false,
  });

  final AppNavDestination currentDestination;
  final ValueChanged<MobileTab> onTabSelected;
  final bool isMoreMenuOpen;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    final activeTab = isMoreMenuOpen
        ? MobileTab.more
        : MobileTab.fromDestination(currentDestination);
    return SafeArea(
      top: false,
      minimum: EdgeInsets.only(
        left: tokens.spacing.sm,
        right: tokens.spacing.sm,
        bottom: tokens.spacing.xs,
      ),
      child: Material(
        key: const ValueKey('mobile-bottom-navigation'),
        color: tokens.semantic.surface,
        borderRadius: BorderRadius.circular(tokens.radii.card),
        clipBehavior: Clip.antiAlias,
        child: Container(
          height: tokens.sizes.bottomNavigationHeight,
          decoration: BoxDecoration(
            border: Border.all(color: tokens.semantic.border),
            borderRadius: BorderRadius.circular(tokens.radii.card),
          ),
          padding: EdgeInsets.all(tokens.spacing.xxs),
          child: Row(
            children: [
              for (final tab in MobileTab.values)
                Expanded(
                  child: _TabItem(
                    tab: tab,
                    selected: activeTab == tab,
                    onTap: () => onTabSelected(tab),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final MobileTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    return Semantics(
      label: '${tab.label} tab',
      selected: selected,
      button: true,
      child: Material(
        key: ValueKey('mobile-nav-${tab.name}'),
        color: selected
            ? tokens.semantic.primarySurface
            : tokens.semantic.surface,
        borderRadius: BorderRadius.circular(tokens.radii.control),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(tokens.radii.control),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: tokens.sizes.mobileTapTarget,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: tokens.spacing.xxs),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    key: ValueKey('mobile-nav-indicator-${tab.name}'),
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      tab.icon,
                      color: selected
                          ? tokens.semantic.primary
                          : tokens.semantic.textMuted,
                    ),
                  ),
                  SizedBox(height: tokens.spacing.xxs),
                  Text(
                    tab.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: selected
                          ? ErpColors.amberDark
                          : tokens.semantic.textMuted,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
