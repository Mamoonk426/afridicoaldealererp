import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'navigation_provider.dart';
import 'widgets/mobile_tab_sub_bar.dart';

class MobileNavigationGroup {
  const MobileNavigationGroup({
    required this.destinations,
    required this.items,
  });

  final Set<AppNavDestination> destinations;
  final List<MobileSubTabItem> items;

  bool contains(AppNavDestination destination) =>
      destinations.contains(destination);
}

const mobileNavigationGroups = <MobileNavigationGroup>[
  MobileNavigationGroup(
    destinations: {AppNavDestination.coalDeals, AppNavDestination.pendingSales},
    items: [
      MobileSubTabItem(
        destination: AppNavDestination.coalDeals,
        label: 'Coal Deals',
        icon: LucideIcons.handshake,
      ),
      MobileSubTabItem(
        destination: AppNavDestination.pendingSales,
        label: 'Pending Sales',
        icon: LucideIcons.clock,
      ),
    ],
  ),
  MobileNavigationGroup(
    destinations: {
      AppNavDestination.dispatches,
      AppNavDestination.trucksDrivers,
    },
    items: [
      MobileSubTabItem(
        destination: AppNavDestination.dispatches,
        label: 'Dispatches',
        icon: LucideIcons.truck,
      ),
      MobileSubTabItem(
        destination: AppNavDestination.trucksDrivers,
        label: 'Trucks & Drivers',
        icon: LucideIcons.users,
      ),
    ],
  ),
  MobileNavigationGroup(
    destinations: {
      AppNavDestination.parties,
      AppNavDestination.bankAndCash,
      AppNavDestination.expenses,
    },
    items: [
      MobileSubTabItem(
        destination: AppNavDestination.parties,
        label: 'Parties & Ledgers',
        shortLabel: 'Parties',
        icon: LucideIcons.users,
      ),
      MobileSubTabItem(
        destination: AppNavDestination.bankAndCash,
        label: 'Bank & Cash',
        shortLabel: 'Accounts',
        icon: LucideIcons.landmark,
      ),
      MobileSubTabItem(
        destination: AppNavDestination.expenses,
        label: 'Expenses',
        shortLabel: 'Expenses',
        icon: LucideIcons.receipt,
      ),
    ],
  ),
];

MobileNavigationGroup? mobileNavigationGroupFor(AppNavDestination destination) {
  for (final group in mobileNavigationGroups) {
    if (group.contains(destination)) return group;
  }
  return null;
}
