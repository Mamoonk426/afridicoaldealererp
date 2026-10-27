import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';

class PartiesScreen extends StatelessWidget {
  const PartiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(ErpSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Parties & Unified Ledgers',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Unified signed balance: sale (+), purchase (-), receipt (-), payment (+).',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(LucideIcons.userPlus, size: 16),
                label: const Text('Add Party'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ErpColors.canvas,
                      borderRadius: BorderRadius.circular(ErpRadii.control),
                      border: Border.all(color: ErpColors.border),
                    ),
                    child: const Column(
                      children: [
                        Icon(LucideIcons.users, size: 40, color: ErpColors.muted),
                        SizedBox(height: 12),
                        Text(
                          'No trading parties registered yet',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Parties can act as both buyer and seller under one unified signed ledger.',
                          style: TextStyle(fontSize: 13, color: ErpColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
