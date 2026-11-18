import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../theme/app_theme.dart';

/// A single navigation affordance for compact surfaces or bare detail pages.
/// Page titles live in the content, never in a duplicated workspace bar.
class AppHeader extends StatelessWidget {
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
  Widget build(BuildContext context) {
    if (onBackPressed == null && onMenuPressed == null) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: isCompact ? ErpSpacing.md : ErpSpacing.page,
          top: ErpSpacing.xs,
        ),
        child: onBackPressed != null
            ? BackButton(onPressed: onBackPressed)
            : IconButton(
                onPressed: onMenuPressed,
                icon: const Icon(LucideIcons.menu),
                tooltip: 'Open navigation',
              ),
      ),
    );
  }
}
