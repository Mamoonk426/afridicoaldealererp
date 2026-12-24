import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/shell/widgets/desktop_sidebar.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/sync/models/sync_summary_stats.dart';
import 'package:afridicoaldealererp/features/sync/providers/sync_dashboard_providers.dart';

class _AuthenticatedAuthNotifier extends AppAuthNotifier {
  @override
  AppAuthState build() => const AppAuthState(
    status: AuthStatus.authenticated,
    hasEnrolledPin: true,
  );
}

class _IdleManualSyncController extends ManualSyncController {
  @override
  AsyncValue<SyncExecutionResult?> build() => const AsyncData(null);
}

void main() {
  testWidgets('Lock Terminal changes auth state to locked', (tester) async {
    final container = ProviderContainer(
      overrides: [
        appAuthStateProvider.overrideWith(_AuthenticatedAuthNotifier.new),
        syncSummaryStatsProvider.overrideWith(
          (ref) => const SyncSummaryStats.empty(),
        ),
        manualSyncControllerProvider.overrideWith(
          _IdleManualSyncController.new,
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: DesktopSidebar(collapsed: true),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Lock Terminal'));
    await tester.pump();

    expect(
      container.read(appAuthStateProvider).status,
      AuthStatus.locked,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
