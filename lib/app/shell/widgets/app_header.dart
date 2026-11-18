import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../features/authentication/ui/pin_unlock_screen.dart';
import '../../../features/sync/ui/widgets/sync_indicator.dart';
import '../../theme/app_theme.dart';
import '../navigation_provider.dart';

class AppHeader extends ConsumerWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    required this.isCompact,
    this.onMenuPressed,
    this.onBackPressed,
  });

  final bool isCompact;
  final VoidCallback? onMenuPressed;
  final VoidCallback? onBackPressed;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(navigationProvider);

    return Container(
      height: preferredSize.height,
      decoration: const BoxDecoration(
        color: ErpColors.surface,
        border: Border(bottom: BorderSide(color: ErpColors.border, width: 1)),
      ),
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 12 : 20),
      child: Row(
        children: [
          if (onBackPressed != null) ...[
            IconButton(
              onPressed: onBackPressed,
              icon: const Icon(
                LucideIcons.arrowLeft,
                color: ErpColors.charcoal,
              ),
              tooltip: 'Back',
            ),
            const SizedBox(width: 4),
          ] else if (onMenuPressed != null) ...[
            IconButton(
              onPressed: onMenuPressed,
              icon: const Icon(LucideIcons.menu, color: ErpColors.charcoal),
              tooltip: 'Open navigation',
            ),
            const SizedBox(width: 4),
          ],
          if (isCompact) ...[
            Container(
              width: 30,
              height: 30,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(ErpRadii.small),
                border: Border.all(color: ErpColors.border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(ErpRadii.small),
                child: Image.asset(ErpAssets.companyLogo, fit: BoxFit.cover),
              ),
            ),
          ],
          Flexible(
            fit: isCompact ? FlexFit.tight : FlexFit.loose,
            child: Text(
              active.label,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: ErpColors.charcoal,
                letterSpacing: -0.2,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (!isCompact) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: ErpColors.surfaceLow,
                borderRadius: BorderRadius.circular(ErpRadii.pill),
                border: Border.all(color: ErpColors.border),
              ),
              child: const Text(
                'Dealer Workspace',
                style: TextStyle(fontSize: 11, color: ErpColors.muted),
              ),
            ),
          ],
          if (!isCompact) const Spacer(),
          // Sync & Network status (CT-082)
          SyncIndicator(compact: isCompact),
          const SizedBox(width: 8),
          // Quick Lock Terminal Action
          IconButton(
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const PinUnlockScreen()),
              );
            },
            icon: const Icon(
              LucideIcons.lock,
              size: 18,
              color: ErpColors.slate,
            ),
            tooltip: 'Lock terminal (Switch to PIN)',
          ),
        ],
      ),
    );
  }
}
