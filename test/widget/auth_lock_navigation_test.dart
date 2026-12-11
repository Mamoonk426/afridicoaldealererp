import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/core/sync/providers/fresh_install_recovery_provider.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/fresh_install_recovery_service.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/session_inactivity_provider.dart';
import 'package:afridicoaldealererp/features/authentication/services/session_inactivity_service.dart';
import 'package:afridicoaldealererp/features/authentication/ui/auth_gate.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_unlock_screen.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/bank_cash_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/dispatch_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/purchase_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/sales_report_providers.dart';
import 'package:afridicoaldealererp/features/trucks_drivers/providers/truck_driver_providers.dart';

class _ControllableAuthNotifier extends AppAuthNotifier {
  @override
  AppAuthState build() => const AppAuthState(
    status: AuthStatus.authenticated,
    hasEnrolledPin: true,
  );

  void lock() => state = state.copyWith(status: AuthStatus.locked);

  void unlock() => state = state.copyWith(status: AuthStatus.authenticated);
}

class _NoopInactivityService extends SessionInactivityService {
  @override
  void start() {}

  @override
  void recordActivity() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'locking after PIN unlock closes an open dialog and shows PinUnlockScreen',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      final pinService = PinStorageService(storage: const FlutterSecureStorage());

      final container = ProviderContainer(
        overrides: [
          appAuthStateProvider.overrideWith(_ControllableAuthNotifier.new),
          pinStorageServiceProvider.overrideWithValue(pinService),
          sessionInactivityServiceProvider.overrideWithValue(
            _NoopInactivityService(),
          ),
          syncAutoStartProvider.overrideWith((ref) {}),
          freshInstallRecoveryProvider.overrideWith(
            (ref) async => const FreshInstallRecoveryResult(
              RecoveryDisposition.existingLocalData,
              0,
            ),
          ),
          purchaseReportStreamProvider.overrideWith(
            (ref, filter) => const Stream.empty(),
          ),
          salesReportStreamProvider.overrideWith(
            (ref, filter) => const Stream.empty(),
          ),
          allPartiesSummaryStreamProvider.overrideWith(
            (ref, filter) => const Stream.empty(),
          ),
          dealershipLiquidFundsStreamProvider.overrideWith(
            (ref, filter) => const Stream.empty(),
          ),
          businessProfitAndLossStreamProvider.overrideWith(
            (ref, filter) => const Stream.empty(),
          ),
          dispatchReportStreamProvider.overrideWith(
            (ref, filter) => const Stream.empty(),
          ),
          virtualInventoryProvider.overrideWith((ref) => const Stream.empty()),
          dealsStreamProvider.overrideWith((ref) => Stream.value([])),
          trucksStreamProvider.overrideWith((ref) => Stream.value(const [])),
          driversStreamProvider.overrideWith((ref) => Stream.value(const [])),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const AuthGate(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Simulate an unlocked terminal with a dialog open above the gate.
      expect(find.byType(AppShell), findsOneWidget);
      expect(find.byType(PinUnlockScreen), findsNothing);
      // Unlocked locally without a remote session: sync banner is visible but
      // the local workspace stays usable.
      expect(find.text('Sign in again to sync'), findsOneWidget);

      showDialog<void>(
        context: tester.element(find.byType(AppShell)),
        builder: (_) => const AlertDialog(title: Text('Open dialog')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      (container.read(appAuthStateProvider.notifier) as _ControllableAuthNotifier)
          .lock();
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(AppShell), findsNothing);
      expect(find.byType(PinUnlockScreen), findsOneWidget);
      expect(find.text('Sign In with Password'), findsOneWidget);
    },
  );
}
