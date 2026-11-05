import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../models/mobile_tab.dart';
import '../navigation_provider.dart';

/// Modern, persistent 5-tab bottom navigation bar for mobile screens.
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

    return Container(
      decoration: BoxDecoration(
        color: ErpColors.surface,
        border: const Border(
          top: BorderSide(color: ErpColors.border, width: 1.0),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0a0f172a),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              for (final tab in MobileTab.values)
                Expanded(
                  child: _TabItem(
                    tab: tab,
                    isSelected: activeTab == tab,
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
    required this.isSelected,
    required this.onTap,
  });

  final MobileTab tab;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = ErpColors.amberDark;
    final inactiveColor = ErpColors.muted;

    return Semantics(
      label: '${tab.label} tab',
      selected: isSelected,
      button: true,
      child: InkWell(
        onTap: onTap,
        splashColor: ErpColors.amber.withValues(alpha: 0.12),
        highlightColor: Colors.transparent,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: isSelected
                  ? ErpColors.amber.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  tab.icon,
                  size: 20,
                  color: isSelected ? activeColor : inactiveColor,
                ),
                const SizedBox(height: 2),
                Text(
                  tab.label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? activeColor : inactiveColor,
                    letterSpacing: 0.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
