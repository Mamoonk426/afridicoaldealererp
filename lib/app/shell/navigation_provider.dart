import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The nine confirmed navigation destinations for the Coal Trading ERP.
/// Strictly nine items as specified in CT-003 and Frontend spec Section 3.
enum AppNavDestination {
  dashboard(
    label: 'Dashboard',
    route: '/dashboard',
    icon: LucideIcons.layoutDashboard,
  ),
  coalDeals(label: 'Coal Deals', route: '/deals', icon: LucideIcons.handshake),
  pendingSales(
    label: 'Pending Sales',
    route: '/pending-sales',
    icon: LucideIcons.clock,
  ),
  dispatches(
    label: 'Dispatches',
    route: '/dispatches',
    icon: LucideIcons.truck,
  ),
  trucksDrivers(
    label: 'Trucks & Drivers',
    route: '/transport/trucks-drivers',
    icon: LucideIcons.truck,
  ),
  parties(
    label: 'Parties & Ledgers',
    route: '/parties',
    icon: LucideIcons.users,
  ),
  bankAndCash(
    label: 'Bank & Cash',
    route: '/bank-cash',
    icon: LucideIcons.landmark,
  ),
  expenses(label: 'Expenses', route: '/expenses', icon: LucideIcons.receipt),
  reports(label: 'Reports', route: '/reports', icon: LucideIcons.barChart3),
  settings(label: 'Settings', route: '/settings', icon: LucideIcons.settings);

  const AppNavDestination({
    required this.label,
    required this.route,
    required this.icon,
  });

  final String label;
  final String route;
  final IconData icon;
}

class NavigationNotifier extends Notifier<AppNavDestination> {
  @override
  AppNavDestination build() => AppNavDestination.dashboard;

  void select(AppNavDestination destination) {
    state = destination;
  }

  void selectByIndex(int index) {
    if (index >= 0 && index < AppNavDestination.values.length) {
      state = AppNavDestination.values[index];
    }
  }
}

final navigationProvider =
    NotifierProvider<NavigationNotifier, AppNavDestination>(
      NavigationNotifier.new,
    );
