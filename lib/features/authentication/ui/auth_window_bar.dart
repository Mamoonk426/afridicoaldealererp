import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';

class AuthWindowBar extends StatelessWidget {
  const AuthWindowBar({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 600 ||
          MediaQuery.sizeOf(context).shortestSide < 600) {
        return const SizedBox.shrink();
      }
      return Container(
        height: 32,
        color: ErpColors.navy,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            const Icon(LucideIcons.terminal, color: ErpColors.amber, size: 16),
            const SizedBox(width: 8),
            const Text(
              'COAL TRADING ERP',
              style: TextStyle(
                color: ErpColors.surfaceContainer,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: () {},
              icon: const Icon(LucideIcons.minus, size: 14),
              color: ErpColors.surfaceContainer,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 34, height: 32),
            ),
            IconButton(
              onPressed: () {},
              icon: const Icon(LucideIcons.square, size: 12),
              color: ErpColors.surfaceContainer,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 34, height: 32),
            ),
            IconButton(
              onPressed: () {},
              icon: const Icon(LucideIcons.x, size: 14),
              color: ErpColors.surfaceContainer,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 34, height: 32),
            ),
          ],
        ),
      );
    },
  );
}
