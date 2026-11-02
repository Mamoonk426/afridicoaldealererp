import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../features/authentication/ui/pin_unlock_screen.dart';
import '../../../features/trucks_drivers/ui/trucks_drivers_screen.dart';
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

  static const expandedWidth = 240.0;
  static const collapsedWidth = 72.0;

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
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      'assets/icons/Sunset Coal Loading Site.png',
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
                        borderRadius: BorderRadius.circular(4),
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
                      style: TextStyle(color: Color(0xff94a3b8), fontSize: 11),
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
                  color: Color(0xff94a3b8),
                  size: 20,
                ),
              ),
            ),
          const Divider(color: Color(0xff1f2937), height: 1),
          const SizedBox(height: 12),
          // Nine main destinations plus a direct transport directory shortcut.
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                children: List.generate(AppNavDestination.values.length + 1, (
                  index,
                ) {
                  if (index == 4) {
                    return _buildExpandedTransportShortcut(context);
                  }
                  final destination =
                      AppNavDestination.values[index > 4 ? index - 1 : index];
                  final isSelected = destination == active;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: InkWell(
                      onTap: () {
                        ref
                            .read(navigationProvider.notifier)
                            .select(destination);
                        onDestinationSelected?.call(destination);
                      },
                      borderRadius: BorderRadius.circular(8),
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
                              ? ErpColors.amber.withValues(alpha: 0.15)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: isSelected
                              ? Border.all(
                                  color: ErpColors.amber.withValues(alpha: 0.3),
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
                                    : const Color(0xff94a3b8),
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
                                      : const Color(0xff94a3b8),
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
                }),
              ),
            ),
          ),
          // Footer with Quick Lock
          const Divider(color: Color(0xff1f2937), height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: InkWell(
              onTap: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const PinUnlockScreen()),
                );
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xff1e293b),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xff334155)),
                ),
                child: const Row(
                  children: [
                    Icon(LucideIcons.lock, size: 16, color: Color(0xfff87171)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Lock Terminal',
                        style: TextStyle(
                          color: Color(0xffe2e8f0),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(
                      LucideIcons.logOut,
                      size: 14,
                      color: Color(0xff64748b),
                    ),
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
                'assets/icons/Sunset Coal Loading Site.png',
                width: 56,
                height: 56,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        const Divider(color: Color(0xff1f2937), height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            children: [
              for (final destination in AppNavDestination.values) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Semantics(
                    label: destination.label,
                    button: true,
                    selected: destination == active,
                    child: Tooltip(
                      message: destination.label,
                      excludeFromSemantics: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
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
                            borderRadius: BorderRadius.circular(8),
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
                                  : const Color(0xff94a3b8),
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
                if (destination == AppNavDestination.dispatches)
                  _buildCollapsedTransportShortcut(context),
              ],
            ],
          ),
        ),
        const Divider(color: Color(0xff1f2937), height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: IconButton(
            tooltip: 'Lock Terminal',
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const PinUnlockScreen()),
            ),
            icon: const Icon(
              LucideIcons.lock,
              size: 18,
              color: Color(0xfff87171),
            ),
          ),
        ),
      ],
    ),
  );

  void _openTransportDirectory(BuildContext context) {
    final callback = onTruckDriverDirectorySelected;
    if (callback != null) {
      callback();
    } else {
      TrucksDriversScreen.open(context);
    }
  }

  Widget _buildExpandedTransportShortcut(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: InkWell(
      key: const ValueKey('sidebar_trucks_drivers'),
      onTap: () => _openTransportDirectory(context),
      borderRadius: BorderRadius.circular(8),
      child: const SizedBox(
        height: 44,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(LucideIcons.truck, size: 19, color: Color(0xff94a3b8)),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Trucks & Drivers',
                  style: TextStyle(fontSize: 13, color: Color(0xff94a3b8)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _buildCollapsedTransportShortcut(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Semantics(
      label: 'Trucks & Drivers',
      button: true,
      child: Tooltip(
        message: 'Trucks & Drivers',
        excludeFromSemantics: true,
        child: InkWell(
          key: const ValueKey('sidebar_trucks_drivers'),
          onTap: () => _openTransportDirectory(context),
          borderRadius: BorderRadius.circular(8),
          child: const SizedBox(
            height: 44,
            child: Icon(LucideIcons.truck, size: 20, color: Color(0xff94a3b8)),
          ),
        ),
      ),
    ),
  );
}
