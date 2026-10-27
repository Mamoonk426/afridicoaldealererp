import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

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
                      'Expenses & Drawings',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Operating overhead and Owner Drawings (equity reduction, not expense).',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('Record Expense'),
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
                        Icon(LucideIcons.receipt, size: 40, color: ErpColors.muted),
                        SizedBox(height: 12),
                        Text(
                          'No expense vouchers recorded',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Record general office expenses or owner capital withdrawals.',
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
