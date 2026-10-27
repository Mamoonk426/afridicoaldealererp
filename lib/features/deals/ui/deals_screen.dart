import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';

class DealsScreen extends StatelessWidget {
  const DealsScreen({super.key});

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
                      'Coal Deals Management',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Track purchases, sales finalization, and immutable deal sequences.',
                      style: TextStyle(color: ErpColors.muted, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(LucideIcons.plus, size: 16),
                label: const Text('New Coal Deal'),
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
                  Row(
                    children: [
                      _FilterTab(label: 'All Deals (0)', isSelected: true),
                      const SizedBox(width: 8),
                      _FilterTab(label: 'Drafts', isSelected: false),
                      const SizedBox(width: 8),
                      _FilterTab(label: 'Pending Sale', isSelected: false),
                      const SizedBox(width: 8),
                      _FilterTab(label: 'Completed', isSelected: false),
                    ],
                  ),
                  const SizedBox(height: 24),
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
                        Icon(LucideIcons.briefcase, size: 40, color: ErpColors.muted),
                        SizedBox(height: 12),
                        Text(
                          'No coal deals registered yet',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Each deal records one purchase with permanent sequence D-<prefix>-<seq>.',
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

class _FilterTab extends StatelessWidget {
  const _FilterTab({required this.label, required this.isSelected});
  final String label;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isSelected ? ErpColors.amberSurface : ErpColors.surfaceLow,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(
          color: isSelected ? ErpColors.amber : ErpColors.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          color: isSelected ? ErpColors.amberDark : ErpColors.slate,
        ),
      ),
    );
  }
}
