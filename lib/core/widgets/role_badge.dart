import 'package:flutter/material.dart';

import 'status_chip.dart';

enum PartyRoleBadge { supplier, customer }

class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.role});

  final PartyRoleBadge role;

  @override
  Widget build(BuildContext context) => StatusChip(
    label: role == PartyRoleBadge.supplier ? 'Supplier' : 'Customer',
    tone: role == PartyRoleBadge.supplier
        ? StatusTone.warning
        : StatusTone.info,
    icon: role == PartyRoleBadge.supplier
        ? Icons.inventory_2_outlined
        : Icons.person_outline,
  );
}
