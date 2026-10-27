import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../features/authentication/ui/pin_unlock_screen.dart';
import '../../theme/app_theme.dart';
import '../navigation_provider.dart';

class AppHeader extends ConsumerWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    required this.isCompact,
    this.onMenuPressed,
  });

  final bool isCompact;
  final VoidCallback? onMenuPressed;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(navigationProvider);

    return Container(
      height: preferredSize.height,
      decoration: const BoxDecoration(
        color: ErpColors.surface,
        border: Border(
          bottom: BorderSide(color: ErpColors.border, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          if (isCompact) ...[
            IconButton(
              onPressed: onMenuPressed,
              icon: const Icon(LucideIcons.menu, color: ErpColors.charcoal),
              tooltip: 'Open navigation',
            ),
            const SizedBox(width: 8),
          ],
          Text(
            active.label,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: ErpColors.charcoal,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: ErpColors.surfaceLow,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: ErpColors.border),
            ),
            child: Text(
              active.route,
              style: const TextStyle(
                fontSize: 11,
                color: ErpColors.muted,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const Spacer(),
          // Sync & Network status
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: ErpColors.successSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: ErpColors.success.withValues(alpha: 0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: ErpColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Offline-First Local DB',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ErpColors.success,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Quick Lock Terminal Action
          IconButton(
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const PinUnlockScreen()),
              );
            },
            icon: const Icon(LucideIcons.lock, size: 18, color: ErpColors.slate),
            tooltip: 'Lock terminal (Switch to PIN)',
          ),
        ],
      ),
    );
  }
}
