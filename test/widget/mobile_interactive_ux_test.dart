import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:afridicoaldealererp/app/shell/erp_workspace_route.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Party, DealerProfile;
import 'package:afridicoaldealererp/core/supabase_client/providers/supabase_providers.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/core/widgets/erp_selectors.dart';
import 'package:afridicoaldealererp/core/widgets/responsive_data_view.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/dashboard/ui/dashboard_screen.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/payments/ui/make_payment_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/receive_payment_screen.dart';
import 'package:afridicoaldealererp/features/payments/ui/transfer_funds_screen.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late ProviderContainer container;
  late Party supplierParty;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    database = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        supabaseClientProvider.overrideWithValue(
          SupabaseClient('http://127.0.0.1:1', 'mobile-interactive-audit'),
        ),
        connectivityServiceProvider.overrideWith((ref) {
          final connectivity = ControllableNetworkConnectivityService(
            initialOnline: false,
          );
          ref.onDispose(connectivity.dispose);
          return connectivity;
        }),
      ],
    );

    final partiesService = container.read(partyServiceProvider);
    supplierParty = await partiesService.createParty(
      name: 'Balochistan Minerals & Mining Co',
      phone: '03001234567',
      address: 'Quetta Road',
      notes: 'Supplier for interactive tests',
    );
    await partiesService.createParty(
      name: 'Sindh Mega Kilns Private Limited',
      phone: '03007654321',
      address: 'Thatta Highway',
      notes: 'Customer for interactive tests',
    );

    final accountsService = container.read(ownedAccountServiceProvider);
    await accountsService.ensureCashInHand();
    await accountsService.createBankAccount(
      label: 'Meezan Bank Operations',
      bankName: 'Meezan Bank',
      accountNumber: '020412345678',
      iban: 'PK81MEZN0000000101010101',
    );

    await container.read(dealerProfileProvider.future);

    final dealsService = container.read(dealServiceProvider);
    final deal = await dealsService.createDraftDeal(
      devicePrefix: 'DSK',
      localSequence: 1,
      dealNumber: 'D-DSK-000001',
    );
    await dealsService.recordPurchase(
      dealId: deal.id,
      supplierPartyId: supplierParty.id,
      purchaseDate: BusinessDate.today(),
      purchasedWeight: WeightMt.fromMt(40.0),
      ratePaisaPerMt: 2500000,
    );
    await dealsService.confirmPurchasePosting(dealId: deal.id);
  });

  tearDown(() async {
    container.dispose();
    await database.close();
  });

  Widget createSubject(
    Widget child, {
    double textScale = 1.0,
    EdgeInsets viewInsets = EdgeInsets.zero,
  }) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(textScale),
            viewInsets: viewInsets,
          ),
          child: Scaffold(body: child),
        ),
      ),
    );
  }

  group('Mobile Interactive UX Verification', () {
    // 1. Mobile Dropdown Bottom Sheet Interaction
    testWidgets(
      'ErpSelectFormField opens bottom sheet on mobile, filters with search, and selects item',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        String? selectedFruit;
        final formKey = GlobalKey<FormState>();

        final testItems = [
          const ErpSelectItem(value: 'apple', label: 'Apple Fruit'),
          const ErpSelectItem(value: 'banana', label: 'Banana Fruit'),
          const ErpSelectItem(value: 'cherry', label: 'Cherry Fruit'),
          const ErpSelectItem(value: 'date', label: 'Date Fruit'),
          const ErpSelectItem(value: 'elderberry', label: 'Elderberry Fruit'),
          const ErpSelectItem(value: 'fig', label: 'Fig Fruit'),
        ];

        final oldOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          FlutterError.dumpErrorToConsole(details);
        };
        addTearDown(() => FlutterError.onError = oldOnError);

        await tester.pumpWidget(
          createSubject(
            Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: formKey,
                child: ErpSelectFormField<String>(
                  label: 'Favorite Fruit',
                  searchable: true,
                  items: testItems,
                  initialValue: selectedFruit,
                  onChanged: (val) => selectedFruit = val,
                  validator: (val) =>
                      val == null ? 'Please select a fruit' : null,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Initially displays hint
        expect(find.text('Select Favorite Fruit'), findsOneWidget);

        // 2. Tap to open bottom sheet
        await tester.tap(find.text('Select Favorite Fruit'));
        await tester.pumpAndSettle();

        // 3. Verify bottom sheet opened with title and search bar
        expect(
          find.text('Select Favorite Fruit'),
          findsWidgets,
        ); // Header & hint
        expect(find.byType(TextField), findsOneWidget); // Search bar

        // 4. Test Search filter
        await tester.enterText(find.byType(TextField), 'cherry');
        await tester.pumpAndSettle();

        expect(find.text('Cherry Fruit'), findsOneWidget);
        expect(find.text('Apple Fruit'), findsNothing);
        expect(find.text('Banana Fruit'), findsNothing);

        // 5. Select filtered item
        await tester.tap(find.text('Cherry Fruit'));
        await tester.pumpAndSettle();

        // 6. Bottom sheet is closed, item is selected in form field
        expect(find.text('Cherry Fruit'), findsOneWidget);
        expect(selectedFruit, 'cherry');
        expect(formKey.currentState!.validate(), isTrue);
      },
    );

    // 2. Viewport Width Matrix Testing (320dp, 360dp, 375dp, 390dp, 412dp, 430dp)
    final targetWidths = [320.0, 360.0, 375.0, 390.0, 412.0, 430.0];

    for (final width in targetWidths) {
      testWidgets(
        'Dashboard renders cleanly with zero overflow at ${width}dp width',
        (tester) async {
          tester.view.physicalSize = Size(width, 700);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(
            createSubject(
              const ErpWorkspaceRoute(surface: true, child: DashboardScreen()),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(DashboardScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'MakePaymentScreen renders and validates cleanly at ${width}dp width',
        (tester) async {
          tester.view.physicalSize = Size(width, 750);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(createSubject(const MakePaymentScreen()));
          await tester.pumpAndSettle();

          expect(find.byType(MakePaymentScreen), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Trigger validation
          await tester.ensureVisible(find.text('Post Make Voucher'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Post Make Voucher'));
          await tester.pumpAndSettle();

          // Verify no overflow during error state
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('TransferFundsScreen renders cleanly at ${width}dp width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 750);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createSubject(const TransferFundsScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(TransferFundsScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    // 3. System Text Scaling Stress Tests (1.0x, 1.3x, 1.5x)
    for (final scale in [1.0, 1.3, 1.5]) {
      testWidgets(
        'Dashboard KPI cards adapt at ${scale}x system text scale without overflow',
        (tester) async {
          tester.view.physicalSize = const Size(360, 700);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(
            createSubject(
              const ErpWorkspaceRoute(surface: true, child: DashboardScreen()),
              textScale: scale,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(DashboardScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'ReceivePaymentScreen adapts at ${scale}x system text scale without overflow',
        (tester) async {
          tester.view.physicalSize = const Size(360, 750);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(
            createSubject(const ReceivePaymentScreen(), textScale: scale),
          );
          await tester.pumpAndSettle();

          expect(find.byType(ReceivePaymentScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    // 4. Keyboard-Open Interaction Test
    testWidgets(
      'MakePaymentScreen scrolls and keeps submit accessible when keyboard opens (300dp insets)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          createSubject(
            const MakePaymentScreen(),
            viewInsets: const EdgeInsets.only(
              bottom: 300,
            ), // Simulating keyboard
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MakePaymentScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Scroll down to post button
        await tester.ensureVisible(find.text('Post Make Voucher'));
        await tester.pumpAndSettle();

        expect(find.text('Post Make Voucher'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    // 5. Expandable Data Card Interaction
    testWidgets(
      'ExpandableDataCard expands and collapses on mobile tap with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          createSubject(
            SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: ExpandableDataCard(
                title: 'D-DSK-000001 (Balochistan Minerals)',
                subtitle: '40.000 MT • Rate: Rs 25,000 / MT',
                statusBadge: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'Committed',
                    style: TextStyle(fontSize: 10),
                  ),
                ),
                primaryAmount: 'Rs 1,000,000',
                detailFields: const [
                  Text('Supplier Party: Balochistan Minerals & Mining Co'),
                  Text('Destination: Quetta Central Coal Terminal'),
                  Text('Truck Plate: TK-9922 (Hino Ranger 10-Wheeler)'),
                  Text('Driver Name: Nawab Khan (CNIC: 54401-1234567-1)'),
                ],
                actions: [
                  OutlinedButton(
                    onPressed: () {},
                    child: const Text('View Deal'),
                  ),
                  ElevatedButton(
                    onPressed: () {},
                    child: const Text('Record Slip'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initially collapsed
        expect(
          find.text('D-DSK-000001 (Balochistan Minerals)'),
          findsOneWidget,
        );
        expect(find.textContaining('TK-9922'), findsNothing);

        // Tap to expand
        await tester.tap(find.text('D-DSK-000001 (Balochistan Minerals)'));
        await tester.pumpAndSettle();

        // Expanded: detail fields visible
        expect(find.textContaining('TK-9922'), findsOneWidget);
        expect(find.textContaining('Nawab Khan'), findsOneWidget);
        expect(find.text('Record Slip'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Tap to collapse
        await tester.tap(find.text('D-DSK-000001 (Balochistan Minerals)'));
        await tester.pumpAndSettle();

        // Collapsed again
        expect(find.textContaining('TK-9922'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
