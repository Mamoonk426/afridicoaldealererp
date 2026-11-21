import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/financial_reversal_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/features/settings/ui/financial_reversal_screen.dart';

class MockFinancialReversalService extends FinancialReversalService {
  MockFinancialReversalService(AppDatabase db) : super(db: db);

  FinancialReversalRequest? lastRequest;
  bool shouldThrowLockedPeriod = false;

  final sampleJournalEntry = JournalEntry(
    id: '11111111-1111-4111-8111-111111111111',
    operationId: '22222222-2222-4222-8222-222222222222',
    accountingDate: '2026-10-15',
    memo: 'Original expense payment',
    createdAt: DateTime(2026, 10, 15),
    isReversed: false,
  );

  final sampleLine = const JournalLine(
    id: '33333333-3333-4333-8333-333333333333',
    entryId: '11111111-1111-4111-8111-111111111111',
    accountType: 'expense',
    debitPaisa: 500000,
    creditPaisa: 0,
    memo: 'Office supplies',
  );

  @override
  Future<List<JournalEntry>> getReversibleJournalEntries() async {
    return [sampleJournalEntry];
  }

  @override
  Stream<List<JournalEntry>> watchReversibleJournalEntries() {
    return Stream.value([sampleJournalEntry]);
  }

  @override
  Stream<List<JournalLine>> watchJournalLines(JournalEntryId entryId) {
    return Stream.value([sampleLine]);
  }

  @override
  Future<bool> isEntryPeriodClosed(JournalEntry entry) async {
    return entry.accountingDate.startsWith('2026-10');
  }

  @override
  Future<FinancialReversalResult> reverseAndReissue(
    FinancialReversalRequest request, {
    OperationId? operationId,
    DealId? completeDealId,
    OperationId? previousReversalOperationId,
  }) async {
    if (shouldThrowLockedPeriod) {
      throw const LockedPeriodFailure(
        periodName: '2026-10',
        message: 'Cannot post reversal in closed period 2026-10.',
      );
    }
    lastRequest = request;
    return FinancialReversalResult(
      originalEntryId: request.originalEntryId,
      reversalEntryId: JournalEntryId('rev-entry-99'),
      operationId:
          operationId ?? OperationId('00000000-0000-4000-8000-000000000099'),
      postingDate: request.postingDate ?? const BusinessDate(2026, 11, 2),
      isClosedPeriodAdjustment: true,
      hasReplacement: request.replacement != null,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Widget createTestWidget(MockFinancialReversalService mockService) {
    return ProviderScope(
      overrides: [
        financialReversalServiceProvider.overrideWithValue(mockService),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: FinancialReversalScreen()),
      ),
    );
  }

  testWidgets('renders financial reversal dialog with elements (CT-056)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());
    final mockService = MockFinancialReversalService(db);

    await tester.pumpWidget(createTestWidget(mockService));
    await tester.pumpAndSettle();

    expect(find.text('Financial Reversal / Reissue'), findsOneWidget);
    expect(find.text('Reversal Workflow Mode'), findsOneWidget);
    expect(find.text('Full Cancellation (Inverse Only)'), findsOneWidget);
    expect(
      find.text('Reissue Correction (Inverse + Replacement)'),
      findsOneWidget,
    );
    expect(find.text('Reversal Reason / Audit Note *'), findsOneWidget);
  });

  testWidgets(
    'selecting entry displays closed-period banner and executes pure reversal',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() => db.close());
      final mockService = MockFinancialReversalService(db);

      await tester.pumpWidget(createTestWidget(mockService));
      await tester.pumpAndSettle();

      // Select the journal entry from dropdown
      await tester.tap(find.byType(DropdownButtonFormField<JournalEntry>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Original expense payment').last);
      await tester.pumpAndSettle();

      // Closed period banner should appear because 2026-10 is closed
      expect(find.textContaining('CLOSED'), findsOneWidget);
      expect(find.textContaining('DR • EXPENSE'), findsOneWidget);

      // Enter reversal reason
      final reasonFinder = find.widgetWithText(
        TextFormField,
        'Reversal Reason / Audit Note *',
      );
      await tester.enterText(
        reasonFinder,
        'Check bounced and canceled payment voucher',
      );
      await tester.pumpAndSettle();

      // Tap submit (Pure Reversal)
      await tester.tap(find.text('Post Reversal Voucher'));
      await tester.pumpAndSettle();

      expect(mockService.lastRequest, isNotNull);
      expect(
        mockService.lastRequest!.originalEntryId.value,
        '11111111-1111-4111-8111-111111111111',
      );
      expect(
        mockService.lastRequest!.reason,
        'Check bounced and canceled payment voucher',
      );
      expect(mockService.lastRequest!.replacement, isNull);
    },
  );

  testWidgets(
    'reissue correction mode allows entering replacement and submits draft',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() => db.close());
      final mockService = MockFinancialReversalService(db);

      await tester.pumpWidget(createTestWidget(mockService));
      await tester.pumpAndSettle();

      // Select entry
      await tester.tap(find.byType(DropdownButtonFormField<JournalEntry>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Original expense payment').last);
      await tester.pumpAndSettle();

      // Switch to Reissue Correction
      await tester.tap(find.text('Reissue Correction (Inverse + Replacement)'));
      await tester.pumpAndSettle();

      expect(find.text('Corrected Replacement Details'), findsOneWidget);

      // Enter corrected amount
      final amountFinder = find.widgetWithText(
        TextFormField,
        'Corrected Amount (PKR) *',
      );
      await tester.enterText(amountFinder, '6000');
      await tester.pumpAndSettle();

      // Enter reason
      final reasonFinder = find.widgetWithText(
        TextFormField,
        'Reversal Reason / Audit Note *',
      );
      await tester.enterText(
        reasonFinder,
        'Reclassified to direct operational expense',
      );
      await tester.pumpAndSettle();

      // Tap submit
      await tester.tap(find.text('Post Reversal & Reissue'));
      await tester.pumpAndSettle();

      expect(mockService.lastRequest, isNotNull);
      expect(mockService.lastRequest!.replacement, isNotNull);
      expect(mockService.lastRequest!.replacement!.lines, hasLength(2));
      expect(
        mockService.lastRequest!.replacement!.lines.first.debit.inRupees,
        6000,
      );
    },
  );

  testWidgets('displays error banner if locked period exception occurs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() => db.close());
    final mockService = MockFinancialReversalService(db);
    mockService.shouldThrowLockedPeriod = true;

    await tester.pumpWidget(createTestWidget(mockService));
    await tester.pumpAndSettle();

    // Select entry
    await tester.tap(find.byType(DropdownButtonFormField<JournalEntry>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Original expense payment').last);
    await tester.pumpAndSettle();

    // Enter reason
    final reasonFinder = find.widgetWithText(
      TextFormField,
      'Reversal Reason / Audit Note *',
    );
    await tester.enterText(reasonFinder, 'Testing locked period error display');
    await tester.pumpAndSettle();

    // Submit
    await tester.tap(find.text('Post Reversal Voucher'));
    await tester.pumpAndSettle();

    // Error banner should display
    expect(
      find.text('Cannot post reversal in closed period 2026-10.'),
      findsOneWidget,
    );
  });
}
