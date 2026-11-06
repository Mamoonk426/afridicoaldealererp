import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../models/mobile_tab.dart';
import '../navigation_provider.dart';

/// Floating, animated 5-tab bottom navigation bar for mobile screens.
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
        height: 78,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              top: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ErpColors.surface,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: ErpColors.border.withValues(alpha: 0.9),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1f0f172a),
                      blurRadius: 24,
                      offset: Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Color(0x0fffffff),
                      blurRadius: 1,
                      offset: Offset(0, -1),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(28),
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
            ),
          ],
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
    const animationDuration = Duration(milliseconds: 320);

    return Semantics(
      label: '${tab.label} tab',
      selected: isSelected,
      button: true,
      child: InkResponse(
        onTap: onTap,
        radius: 34,
        containedInkWell: true,
        borderRadius: BorderRadius.circular(24),
        splashColor: ErpColors.amber.withValues(alpha: 0.14),
        highlightColor: Colors.transparent,
        child: Center(
          child: AnimatedContainer(
            key: ValueKey('mobile-nav-${tab.name}'),
            duration: animationDuration,
            curve: Curves.easeOutBack,
            transform: Matrix4.translationValues(0, isSelected ? -9 : 0, 0),
            transformAlignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  key: ValueKey('mobile-nav-indicator-${tab.name}'),
                  duration: animationDuration,
                  curve: Curves.easeOutCubic,
                  width: isSelected ? 48 : 38,
                  height: isSelected ? 48 : 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: isSelected
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xffffc247), ErpColors.amber],
                          )
                        : null,
                    color: isSelected ? null : Colors.transparent,
                    border: isSelected
                        ? Border.all(color: const Color(0xffffd980), width: 1.2)
                        : null,
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: ErpColors.amber.withValues(alpha: 0.34),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : const [],
                  ),
                  child: AnimatedScale(
                    duration: animationDuration,
                    curve: Curves.easeOutBack,
                    scale: isSelected ? 1 : 0.9,
                    child: Icon(
                      tab.icon,
                      size: isSelected ? 23 : 21,
                      color: isSelected ? ErpColors.charcoal : ErpColors.muted,
                    ),
                  ),
                ),
                AnimatedContainer(
                  duration: animationDuration,
                  curve: Curves.easeOutCubic,
                  height: isSelected ? 4 : 1,
                ),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: isSelected ? 10.5 : 10,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected ? ErpColors.amberDark : ErpColors.muted,
                    letterSpacing: isSelected ? 0.1 : 0,
                  ),
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
