import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../../core/widgets/erp_motion.dart';
import '../models/mobile_tab.dart';
import '../navigation_provider.dart';

/// Floating capsule navigation. The selected destination expands to show
/// its label when space allows; all five destinations remain accessible.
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
    final activeTab = isMoreMenuOpen
        ? MobileTab.more
        : MobileTab.fromDestination(currentDestination);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: SizedBox(
        key: const ValueKey('mobile-bottom-navigation'),
        height: ErpDimensions.mobileNavigationHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ErpColors.surface,
            borderRadius: BorderRadius.circular(ErpRadii.floatingNavigation),
            border: Border.all(color: ErpColors.border),
            boxShadow: ErpShadows.floatingNavigation,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(ErpRadii.floatingNavigation),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final showLabel =
                      constraints.maxWidth >= 320 &&
                      MediaQuery.textScalerOf(context).scale(12) <= 15;
                  return Row(
                    children: [
                      for (final tab in MobileTab.values)
                        Expanded(
                          flex: activeTab == tab && showLabel ? 2 : 1,
                          child: _TabItem(
                            tab: tab,
                            isSelected: activeTab == tab,
                            showLabel: showLabel && activeTab == tab,
                            onTap: () => onTabSelected(tab),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.isSelected,
    required this.showLabel,
    required this.onTap,
  });

  final MobileTab tab;
  final bool isSelected;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration = ErpMotion.duration(context, ErpMotion.navigation);
    return Semantics(
      label: '${tab.label} tab',
      selected: isSelected,
      button: true,
      child: Tooltip(
        message: tab.label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ErpRadii.pill),
          child: AnimatedContainer(
            key: ValueKey('mobile-nav-${tab.name}'),
            duration: duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AnimatedContainer(
              key: ValueKey('mobile-nav-indicator-${tab.name}'),
              duration: duration,
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 48),
              decoration: BoxDecoration(
                color: isSelected ? ErpColors.charcoal : Colors.transparent,
                borderRadius: BorderRadius.circular(ErpRadii.pill),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    tab.icon,
                    size: 22,
                    color: isSelected ? ErpColors.amberBright : ErpColors.muted,
                  ),
                  if (showLabel) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
