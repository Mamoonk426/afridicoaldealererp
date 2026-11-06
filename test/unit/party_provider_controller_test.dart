import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late PartyService service;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = PartyService(
      database: db,
      uuidService: const UuidService(),
      dealerId: 'dealer-provider-test',
    );
    container = ProviderContainer(
      overrides: [partyServiceProvider.overrideWithValue(service)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('party form controller owns submit loading and success state', () async {
    final subscription = container.listen(
      partyFormControllerProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    final controller = container.read(partyFormControllerProvider.notifier);

    final future = controller.submit(
      name: 'Provider Managed Party',
      phone: '+92 300 1234567',
      email: '',
      address: 'Quetta Yard',
      notes: 'Created through notifier',
    );

    expect(container.read(partyFormControllerProvider).isSubmitting, isTrue);
    expect(
      await controller.submit(
        name: 'Duplicate Click',
        phone: '+92 300 0000000',
        email: '',
        address: 'Other Yard',
        notes: 'Must be blocked',
      ),
      isFalse,
    );
    expect(await future, isTrue);
    expect(container.read(partyFormControllerProvider).isSubmitting, isFalse);
    expect(container.read(partyFormControllerProvider).errorMessage, isNull);
    expect(await service.getParties(), hasLength(1));
  });

  test('party form controller exposes service validation failures', () async {
    final subscription = container.listen(
      partyFormControllerProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    final result = await container
        .read(partyFormControllerProvider.notifier)
        .submit(
          name: '   ',
          phone: '+92 300 1234567',
          email: '',
          address: 'Quetta Yard',
          notes: 'Invalid name',
        );

    expect(result, isFalse);
    final state = container.read(partyFormControllerProvider);
    expect(state.isSubmitting, isFalse);
    expect(state.errorMessage, contains('Party name is mandatory'));
  });

  test('party delete controller owns command state and persistence', () async {
    final party = await service.createParty(name: 'Temporary Party');
    final subscription = container.listen(
      partyDeleteControllerProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    final controller = container.read(partyDeleteControllerProvider.notifier);

    final future = controller.delete(party);
    expect(container.read(partyDeleteControllerProvider).isLoading, isTrue);
    expect(await future, isTrue);
    expect(container.read(partyDeleteControllerProvider).hasValue, isTrue);
    expect(await service.getPartyById(party.id), isNull);
  });
}
