import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../features/authentication/ui/pin_unlock_screen.dart';
import '../../theme/app_theme.dart';
import '../navigation_provider.dart';

class DesktopSidebar extends ConsumerWidget {
  const DesktopSidebar({super.key, this.onDestinationSelected});

  final ValueChanged<AppNavDestination>? onDestinationSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(navigationProvider);

    return Container(
      width: 260,
      color: ErpColors.charcoal, // Confirmed dark #111827
      child: Column(
        children: [
          // Brand Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: ErpColors.amber,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: ErpColors.amber.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.flame,
                      color: ErpColors.charcoal,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Afridi Coal Traders',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Wrap(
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
                            style: TextStyle(
                              color: Color(0xff94a3b8),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Color(0xff1f2937), height: 1),
          const SizedBox(height: 12),
          // Exactly Nine Navigation Items
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: AppNavDestination.values.length,
              itemBuilder: (context, index) {
                final destination = AppNavDestination.values[index];
                final isSelected = destination == active;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: InkWell(
                    onTap: () {
                      ref.read(navigationProvider.notifier).select(destination);
                      onDestinationSelected?.call(destination);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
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
                          Icon(
                            destination.icon,
                            size: 19,
                            color: isSelected
                                ? ErpColors.amber
                                : const Color(0xff94a3b8),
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
                          if (isSelected)
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: ErpColors.amber,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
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
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xff1e293b),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xff334155)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      LucideIcons.lock,
                      size: 16,
                      color: Color(0xfff87171),
                    ),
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
}
