import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';

void main() {
  group('NavigationProvider', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test('initial destination is dashboard', () {
      final active = container.read(navigationProvider);
      expect(active, equals(AppNavDestination.dashboard));
    });

    test('strictly nine confirmed navigation items in order', () {
      expect(AppNavDestination.values.length, equals(9));
      expect(AppNavDestination.values[0], equals(AppNavDestination.dashboard));
      expect(AppNavDestination.values[1], equals(AppNavDestination.coalDeals));
      expect(
        AppNavDestination.values[2],
        equals(AppNavDestination.pendingSales),
      );
      expect(AppNavDestination.values[3], equals(AppNavDestination.dispatches));
      expect(AppNavDestination.values[4], equals(AppNavDestination.parties));
      expect(
        AppNavDestination.values[5],
        equals(AppNavDestination.bankAndCash),
      );
      expect(AppNavDestination.values[6], equals(AppNavDestination.expenses));
      expect(AppNavDestination.values[7], equals(AppNavDestination.reports));
      expect(AppNavDestination.values[8], equals(AppNavDestination.settings));
    });

    test('select updates active destination', () {
      final notifier = container.read(navigationProvider.notifier);
      notifier.select(AppNavDestination.coalDeals);
      expect(
        container.read(navigationProvider),
        equals(AppNavDestination.coalDeals),
      );

      notifier.select(AppNavDestination.reports);
      expect(
        container.read(navigationProvider),
        equals(AppNavDestination.reports),
      );
    });

    test('selectByIndex updates active destination within bounds', () {
      final notifier = container.read(navigationProvider.notifier);
      notifier.selectByIndex(5);
      expect(
        container.read(navigationProvider),
        equals(AppNavDestination.bankAndCash),
      );

      // Out of bounds index does not change state
      notifier.selectByIndex(99);
      expect(
        container.read(navigationProvider),
        equals(AppNavDestination.bankAndCash),
      );
    });
  });
}
