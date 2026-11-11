import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/widgets/status_chip.dart';
import '../../../features/sync/ui/widgets/sync_indicator.dart';
import '../../theme/app_theme.dart';
import '../lock_terminal.dart';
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
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(navigationProvider);
    final tokens = context.erp;
    final leadingAction = onBackPressed ?? onMenuPressed;
    final leadingIcon = onBackPressed != null
        ? LucideIcons.arrowLeft
        : LucideIcons.menu;
    final leadingTooltip = onBackPressed != null ? 'Back' : 'Open navigation';

    return Material(
      color: tokens.semantic.surface,
      child: Container(
        height: tokens.sizes.shellHeader,
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? tokens.spacing.sm : tokens.spacing.lg,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tokens.semantic.border)),
        ),
        child: Row(
          children: [
            if (leadingAction != null) ...[
              SizedBox.square(
                dimension: tokens.sizes.mobileTapTarget,
                child: IconButton(
                  onPressed: leadingAction,
                  icon: Icon(leadingIcon),
                  tooltip: leadingTooltip,
                ),
              ),
              SizedBox(width: tokens.spacing.xs),
            ],
            if (isCompact) ...[
              Container(
                width: tokens.sizes.compactIconChip,
                height: tokens.sizes.compactIconChip,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(tokens.radii.control),
                  border: Border.all(color: tokens.semantic.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(ErpAssets.companyLogo, fit: BoxFit.cover),
              ),
              SizedBox(width: tokens.spacing.xs),
            ],
            Expanded(
              child: Text(
                active.label,
                style: isCompact
                    ? Theme.of(context).textTheme.titleMedium
                    : Theme.of(context).textTheme.headlineMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!isCompact) ...[
              SizedBox(width: tokens.spacing.sm),
              const StatusChip(label: 'Dealer Workspace'),
              const Spacer(),
            ] else
              SizedBox(width: tokens.spacing.xs),
            SyncIndicator(compact: isCompact, concise: true),
            SizedBox(width: tokens.spacing.xs),
            SizedBox.square(
              dimension: tokens.sizes.mobileTapTarget,
              child: IconButton(
                onPressed: () => lockTerminal(context),
                icon: const Icon(LucideIcons.lock),
                tooltip: 'Lock terminal (Switch to PIN)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
