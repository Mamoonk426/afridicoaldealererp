import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/sync/providers/sync_providers.dart';
import '../../core/sync/providers/fresh_install_recovery_provider.dart';
import '../../features/authentication/providers/auth_state_provider.dart';
import '../../features/authentication/providers/session_inactivity_provider.dart';
import '../../features/backup_restore/providers/desktop_folder_backup_providers.dart';
import '../../features/backup_restore/services/desktop_auto_backup_coordinator.dart';
import '../../features/banking/ui/banking_screen.dart';
import '../../features/dashboard/ui/dashboard_screen.dart';
import '../../features/deals/ui/deals_screen.dart';
import '../../features/deals/ui/pending_sales_screen.dart';
import '../../features/dispatches/ui/dispatches_screen.dart';
import '../../features/expenses/ui/expenses_screen.dart';
import '../../features/parties/ui/parties_screen.dart';
import '../../features/reports/ui/reports_screen.dart';
import '../../features/settings/ui/settings_screen.dart';
import '../../features/trucks_drivers/ui/trucks_drivers_screen.dart';
import '../../features/sync/ui/fresh_install_recovery_screen.dart';
import '../theme/app_theme.dart';
import 'models/mobile_tab.dart';
import 'navigation_provider.dart';
import 'widgets/app_header.dart';
import 'widgets/desktop_sidebar.dart';
import 'widgets/mobile_bottom_navigation.dart';
import 'widgets/mobile_more_screen.dart';
import 'widgets/mobile_tab_sub_bar.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _sidebarCollapsed = false;
  bool _isMoreMenuOpen = false;
  DesktopAutoBackupCoordinator? _backupCoordinator;

  @override
  void initState() {
    super.initState();
    // AppShell is only built once auth is ready. Start the desktop auto-backup
    // coordinator now; it waits ~30s before its first run so startup is never
    // blocked, then repeats every 6 hours.
    if (shouldAutoStartDesktopBackup) {
      final coordinator = ref.read(desktopAutoBackupCoordinatorProvider);
      coordinator.start();
      _backupCoordinator = coordinator;
    }
  }

  @override
  void dispose() {
    _backupCoordinator?.stop();
    super.dispose();
  }

  Widget _buildBody(AppNavDestination destination) {
    switch (destination) {
      case AppNavDestination.dashboard:
        return const DashboardScreen();
      case AppNavDestination.coalDeals:
        return const DealsScreen();
      case AppNavDestination.pendingSales:
        return const PendingSalesScreen();
      case AppNavDestination.dispatches:
        return const DispatchesScreen();
      case AppNavDestination.trucksDrivers:
        return const TrucksDriversScreen();
      case AppNavDestination.parties:
        return const PartiesScreen();
      case AppNavDestination.bankAndCash:
        return const BankingScreen();
      case AppNavDestination.expenses:
        return const ExpensesScreen();
      case AppNavDestination.reports:
        return const ReportsScreen();
      case AppNavDestination.settings:
        return const SettingsScreen();
    }
  }

  Widget _buildMobileBody(AppNavDestination active) {
    if (_isMoreMenuOpen) {
      return const MobileMoreScreen();
    }

    if (active == AppNavDestination.coalDeals ||
        active == AppNavDestination.pendingSales) {
      return Column(
        children: [
          MobileTabSubBar(
            items: const [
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
            activeDestination: active,
            onSelected: (dest) =>
                ref.read(navigationProvider.notifier).select(dest),
          ),
          Expanded(child: _buildBody(active)),
        ],
      );
    }

    if (active == AppNavDestination.dispatches ||
        active == AppNavDestination.trucksDrivers) {
      return Column(
        children: [
          MobileTabSubBar(
            items: const [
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
            activeDestination: active,
            onSelected: (dest) =>
                ref.read(navigationProvider.notifier).select(dest),
          ),
          Expanded(child: _buildBody(active)),
        ],
      );
    }

    if (active == AppNavDestination.parties ||
        active == AppNavDestination.bankAndCash ||
        active == AppNavDestination.expenses) {
      return Column(
        children: [
          MobileTabSubBar(
            items: const [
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
            activeDestination: active,
            onSelected: (dest) =>
                ref.read(navigationProvider.notifier).select(dest),
          ),
          Expanded(child: _buildBody(active)),
        ],
      );
    }

    return _buildBody(active);
  }

  void _onMobileTabSelected(MobileTab tab) {
    switch (tab) {
      case MobileTab.home:
        setState(() => _isMoreMenuOpen = false);
        ref
            .read(navigationProvider.notifier)
            .select(AppNavDestination.dashboard);
        break;
      case MobileTab.deals:
        setState(() => _isMoreMenuOpen = false);
        final current = ref.read(navigationProvider);
        if (current != AppNavDestination.coalDeals &&
            current != AppNavDestination.pendingSales) {
          ref
              .read(navigationProvider.notifier)
              .select(AppNavDestination.coalDeals);
        }
        break;
      case MobileTab.dispatch:
        setState(() => _isMoreMenuOpen = false);
        final current = ref.read(navigationProvider);
        if (current != AppNavDestination.dispatches &&
            current != AppNavDestination.trucksDrivers) {
          ref
              .read(navigationProvider.notifier)
              .select(AppNavDestination.dispatches);
        }
        break;
      case MobileTab.finance:
        setState(() => _isMoreMenuOpen = false);
        final current = ref.read(navigationProvider);
        if (current != AppNavDestination.parties &&
            current != AppNavDestination.bankAndCash &&
            current != AppNavDestination.expenses) {
          ref
              .read(navigationProvider.notifier)
              .select(AppNavDestination.parties);
        }
        break;
      case MobileTab.more:
        setState(() => _isMoreMenuOpen = true);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(appAuthStateProvider).isAuthenticated) {
      final recovery = ref.watch(freshInstallRecoveryProvider);
      if (recovery.isLoading) {
        return const FreshInstallRecoveryScreen();
      }
      if (recovery.hasError) {
        return FreshInstallRecoveryScreen(error: recovery.error);
      }
    }
    ref.watch(syncAutoStartProvider);
    final active = ref.watch(navigationProvider);
    final inactivityService = ref.watch(sessionInactivityServiceProvider);

    if (!inactivityService.isStarted) {
      inactivityService.start();
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => inactivityService.recordActivity(),
      onPointerMove: (_) => inactivityService.recordActivity(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 980;
          final isMobile =
              constraints.maxWidth < 600 ||
              MediaQuery.sizeOf(context).shortestSide < 600;

          if (isCompact || isMobile) {
            return PopScope(
              canPop:
                  !isMobile ||
                  (!_isMoreMenuOpen && active == AppNavDestination.dashboard),
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                if (_isMoreMenuOpen) {
                  setState(() => _isMoreMenuOpen = false);
                } else if (active != AppNavDestination.dashboard) {
                  ref
                      .read(navigationProvider.notifier)
                      .select(AppNavDestination.dashboard);
                }
              },
              child: Scaffold(
                key: _scaffoldKey,
                backgroundColor: ErpColors.canvas,
                drawer: isMobile
                    ? null
                    : Drawer(
                        backgroundColor: ErpColors.charcoal,
                        child: SafeArea(
                          child: DesktopSidebar(
                            onDestinationSelected: (_) {
                              setState(() => _isMoreMenuOpen = false);
                              Navigator.of(context).pop();
                            },
                          ),
                        ),
                      ),
                body: SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      const _SyncSignInBanner(),
                      Expanded(
                        child: isMobile
                            ? _buildMobileBody(active)
                            : Column(
                                children: [
                                  AppHeader(
                                    isCompact: true,
                                    onMenuPressed: () => _scaffoldKey
                                        .currentState
                                        ?.openDrawer(),
                                  ),
                                  Expanded(child: _buildBody(active)),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
                bottomNavigationBar: isMobile
                    ? MobileBottomNavigation(
                        currentDestination: active,
                        onTabSelected: _onMobileTabSelected,
                        isMoreMenuOpen: _isMoreMenuOpen,
                      )
                    : null,
              ),
            );
          }

          // Desktop workspace fills the viewport vertically, even on short pages.
          return Scaffold(
            backgroundColor: ErpColors.canvas,
            body: SafeArea(
              child: Column(
                children: [
                  const _SyncSignInBanner(),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DesktopSidebar(
                          collapsed: _sidebarCollapsed,
                          onToggleCollapsed: () => setState(
                            () => _sidebarCollapsed = !_sidebarCollapsed,
                          ),
                        ),
                        Expanded(child: _buildBody(active)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Non-blocking banner shown when the terminal is unlocked locally but there
/// is no valid Supabase session, so sync cannot run until the user signs in.
class _SyncSignInBanner extends ConsumerWidget {
  const _SyncSignInBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(appAuthStateProvider);
    final session = authState.session;
    final needsSignIn =
        authState.isAuthenticated && (session == null || session.isExpired);
    if (!needsSignIn) return const SizedBox.shrink();

    return Container(
      key: const ValueKey('sync_sign_in_banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: ErpColors.warningSurface,
      child: Row(
        children: [
          const Icon(
            LucideIcons.cloudOff,
            size: 16,
            color: ErpColors.warning,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Sign in again to sync',
              style: TextStyle(
                color: ErpColors.warning,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
