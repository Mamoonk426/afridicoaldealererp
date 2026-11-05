import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../navigation_provider.dart';

/// The 5 primary mobile bottom-navigation destinations for the Afridi Coal ERP.
enum MobileTab {
  home(
    label: 'Home',
    icon: LucideIcons.layoutDashboard,
    destinations: [AppNavDestination.dashboard],
  ),
  deals(
    label: 'Deals',
    icon: LucideIcons.handshake,
    destinations: [
      AppNavDestination.coalDeals,
      AppNavDestination.pendingSales,
    ],
  ),
  dispatch(
    label: 'Dispatch',
    icon: LucideIcons.truck,
    destinations: [
      AppNavDestination.dispatches,
      AppNavDestination.trucksDrivers,
    ],
  ),
  finance(
    label: 'Finance',
    icon: LucideIcons.wallet,
    destinations: [
      AppNavDestination.parties,
      AppNavDestination.bankAndCash,
      AppNavDestination.expenses,
    ],
  ),
  more(
    label: 'More',
    icon: LucideIcons.layoutGrid,
    destinations: [
      AppNavDestination.reports,
      AppNavDestination.settings,
    ],
  );

  const MobileTab({
    required this.label,
    required this.icon,
    required this.destinations,
  });

  final String label;
  final IconData icon;
  final List<AppNavDestination> destinations;

  /// Resolves the corresponding primary mobile tab for any given [AppNavDestination].
  static MobileTab fromDestination(AppNavDestination destination) {
    for (final tab in values) {
      if (tab.destinations.contains(destination)) {
        return tab;
      }
    }
    return home;
  }
}
