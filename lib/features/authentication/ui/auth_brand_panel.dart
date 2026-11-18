import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';

class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final isNarrow = constraints.maxWidth < 420;
      final isVeryNarrow = constraints.maxWidth < 340;
      final horizPadding = isVeryNarrow ? 16.0 : (isNarrow ? 24.0 : 44.0);
      final vertPadding = isNarrow ? 28.0 : 40.0;

      return Container(
        color: ErpColors.navy,
        padding: EdgeInsets.fromLTRB(
          horizPadding,
          vertPadding,
          horizPadding,
          isNarrow ? 24.0 : 34.0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: isNarrow ? 44 : 52,
                  height: isNarrow ? 44 : 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    border: Border.all(
                      color: ErpColors.amber.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    child: Image.asset(
                      ErpAssets.companyLogo,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: const Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Coal Trading ',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              TextSpan(
                                text: 'ERP',
                                style: TextStyle(
                                  color: ErpColors.amber,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: const Text(
                          'BUSINESS MANAGEMENT SYSTEM',
                          style: TextStyle(
                            color: ErpColors.muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Every Trade. Every Transaction.\n',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isNarrow ? 26 : 31,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text: 'Under ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isNarrow ? 26 : 31,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text: 'Control.',
                    style: TextStyle(
                      color: ErpColors.amber,
                      fontSize: isNarrow ? 26 : 31,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'One powerful workspace for coal purchases, sales, dispatches, and financial management.',
              style: TextStyle(
                color: ErpColors.muted,
                fontSize: isNarrow ? 13 : 14,
                height: 1.5,
              ),
            ),
            SizedBox(height: isNarrow ? 24 : 34),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: isNarrow ? 12 : 20,
                vertical: isNarrow ? 14 : 20,
              ),
              decoration: BoxDecoration(
                color: ErpColors.navySoft,
                borderRadius: BorderRadius.circular(ErpRadii.control),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _BrandFlowStep(icon: LucideIcons.mountain, label: 'MINE'),
                  _BrandFlowConnector(),
                  _BrandFlowStep(icon: LucideIcons.truck, label: 'LOGISTICS'),
                  _BrandFlowConnector(),
                  _BrandFlowStep(icon: LucideIcons.landmark, label: 'TERMINAL'),
                ],
              ),
            ),
            const Spacer(),
            const Text(
              'v1.0.0  •  SECURE DESKTOP EDITION',
              style: TextStyle(
                color: ErpColors.muted,
                fontSize: 10,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _BrandFlowStep extends StatelessWidget {
  const _BrandFlowStep({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, color: ErpColors.amber, size: 25),
      const SizedBox(height: 8),
      Text(
        label,
        style: const TextStyle(
          color: ErpColors.surfaceContainer,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    ],
  );
}

class _BrandFlowConnector extends StatelessWidget {
  const _BrandFlowConnector();

  @override
  Widget build(BuildContext context) => const Expanded(
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Divider(color: ErpColors.slate, thickness: 1),
    ),
  );
}
