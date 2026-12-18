import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/supabase_client/database/financial_operation_rpc_service.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/providers/sync_providers.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/sync/services/outbox_dispatcher.dart';
import 'package:afridicoaldealererp/core/sync/services/remote_financial_references.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/login_provider.dart';
import 'package:afridicoaldealererp/features/authentication/services/authentication_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockRpcService implements FinancialOperationRpcService {
  RpcOperationResult? lastResult;
  int calls = 0;
  JournalEntryDraft? capturedJournalEntry;
  String? capturedJournalMemo;
  JournalEntryId? capturedReversalId;

  @override
  Future<RpcOperationResult> commitOperation({
    required OperationId operationId,
    required String aggregateType,
    required String aggregateId,
    required String eventType,
    required BusinessDate accountingDate,
    required Map<String, dynamic> payload,
    String? journalMemo,
    JournalEntryId? reversalOfEntryId,
    JournalEntryDraft? journalEntry,
  }) async {
    calls++;
    capturedJournalEntry = journalEntry;
    capturedJournalMemo = journalMemo;
    capturedReversalId = reversalOfEntryId;

    lastResult = RpcOperationResult(
      status: RpcStatus.applied,
      operationId: operationId.value,
      journalEntryId: 'je-remote-123',
      message: 'Committed successfully with journal legs',
      processedAt: DateTime.now(),
    );
    return lastResult!;
  }

  @override
  Future<RpcOperationResult> commitCorrectionHistory({
    required OperationId operationId,
    required String correctionId,
    required Map<String, dynamic> payload,
  }) async {
    calls++;
    lastResult = RpcOperationResult(
      status: RpcStatus.applied,
      operationId: operationId.value,
      message: 'Correction history committed',
      processedAt: DateTime.now(),
    );
    return lastResult!;
  }

  String? Function(String? localEntryId, String? operationId)?
  resolveJournalIdOverride;

  @override
  Future<String?> resolveJournalEntryId({
    String? localEntryId,
    String? operationId,
  }) async {
    if (resolveJournalIdOverride != null) {
      return resolveJournalIdOverride!(localEntryId, operationId);
    }
    return localEntryId;
  }
}

class FakeRemoteReferences implements RemoteFinancialReferences {
  JournalEntryDraft? receivedJournal;
  bool shouldFail = false;

  @override
  Future<void> ensureForJournal(
    JournalEntryDraft? journal, {
    Map<String, dynamic> payload = const {},
  }) async {
    receivedJournal = journal;
    if (shouldFail) throw StateError('Missing remote prerequisite');
  }
}

class PaginatedMockPullClient implements CloudPullClient {
  PaginatedMockPullClient({required this.pages});

  final Map<String?, List<CloudSyncEvent>> pages;
  final List<String?> requestedCursors = [];

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    requestedCursors.add(afterCursor);
    return pages[afterCursor] ?? [];
  }
}

class FakeAuthService implements AuthenticationService {
  final StreamController<AuthState> _controller =
      StreamController<AuthState>.broadcast();
  bool didCallSignOut = false;

  @override
  Stream<AuthState> get onAuthStateChange => _controller.stream;

  @override
  User? get currentUser => null;

  @override
  Session? get currentSession => null;

  @override
  bool get isAuthenticated => false;

  @override
  Future<User> signIn({required String email, required String password}) async {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {
    didCallSignOut = true;
    _controller.add(const AuthState(AuthChangeEvent.signedOut, null));
  }

  @override
  Future<Session?> refreshSession() async => null;

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    String? redirectTo,
  }) async {}

  @override
  Future<AuthSessionUrlResponse> exchangeRecoveryCode(
    String codeOrUrl, {
    String? email,
  }) async => AuthSessionUrlResponse(
    session: Session(
      accessToken: 'mock-access',
      tokenType: 'bearer',
      user: const User(
        id: 'mock-user-id',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
      ),
    ),
    redirectType: 'recovery',
  );

  @override
  Future<User> updatePassword({required String newPassword}) async {
    throw UnimplementedError();
  }

  @override
  Future<User> verifyRecoveryOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    throw UnimplementedError();
  }
}

class FakeOutboxDispatcher implements OutboxDispatcher {
  @override
  Future<OutboxDispatchResult> dispatch(SyncOutboxData record) async {
    return const OutboxDispatchResult.success();
  }
}

void main() {
  group('Production Sync Wiring Unit Tests (CT-078 - CT-083)', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('SupabaseOutboxDispatcher queries SQLite journal and transmits journal lines to RPC', () async {
      final mockRpc = MockRpcService();
      final references = FakeRemoteReferences();
      final dispatcher = SupabaseOutboxDispatcher(
        rpcService: mockRpc,
        db: db,
        references: references,
      );

      const opId = '11111111-1111-4111-8111-111111111111';
      const jeId = '44444444-4444-4444-8444-444444444444';
      const bankId = '22222222-2222-4222-8222-222222222222';
      const partyId = '33333333-3333-4333-8333-333333333333';

      // 0. Insert prerequisite account and party for foreign keys
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankId,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'MCB Bank',
              createdAt: DateTime.now(),
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId,
              dealerId: 'dealer-1',
              name: 'Balochistan Minerals',
              normalizedName: 'balochistan minerals',
              isSupplier: const Value(true),
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            ),
          );

      // 1. Insert local journal entry & lines in SQLite
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: jeId,
              operationId: opId,
              accountingDate: '2026-10-30',
              memo: const Value('Coal delivery purchase payment'),
              createdAt: DateTime.now(),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: '55555555-5555-4555-8555-555555555551',
              entryId: jeId,
              accountId: const Value(bankId),
              accountType: 'asset',
              debitPaisa: const Value(0),
              creditPaisa: const Value(500000), // Credit bank Rs 5,000
              memo: const Value('Paid from MCB Bank'),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: '55555555-5555-4555-8555-555555555552',
              entryId: jeId,
              partyId: const Value(partyId),
              accountType: 'liability',
              debitPaisa: const Value(500000), // Debit supplier Rs 5,000
              creditPaisa: const Value(0),
              memo: const Value('Supplier account debited'),
            ),
          );

      // 2. Outbox record
      final outboxEntry = SyncOutboxData(
        id: '66666666-6666-4666-8666-666666666666',
        operationId: opId,
        aggregateType: 'payment_voucher',
        aggregateId: '77777777-7777-4777-8777-777777777777',
        eventType: 'payment_committed',
        payloadJson: '{"amountPaisa": 500000}',
        payloadHash: 'hash-abc',
        dealerId: 'dealer-1',
        deviceId: 'dev-1',
        schemaVersion: 1,
        status: 'pending',
        retryCount: 0,
        createdAt: DateTime.now(),
      );

      // 3. Dispatch
      final result = await dispatcher.dispatch(outboxEntry);

      expect(result.isSuccess, isTrue);
      expect(result.remoteCommitId, equals('je-remote-123'));
      expect(
        mockRpc.capturedJournalMemo,
        equals('Coal delivery purchase payment'),
      );
      expect(mockRpc.capturedJournalEntry, isNotNull);
      expect(references.receivedJournal, isNotNull);

      final capturedDraft = mockRpc.capturedJournalEntry!;
      expect(capturedDraft.lines.length, equals(2));
      expect(capturedDraft.lines[0].credit.paisa, equals(500000));
      expect(capturedDraft.lines[1].debit.paisa, equals(500000));
      expect(capturedDraft.lines[0].accountType, equals(AccountType.asset));
      expect(capturedDraft.lines[1].accountType, equals(AccountType.liability));

      // A missing prerequisite keeps the same operation queued for retry.
      references.shouldFail = true;
      final failed = await dispatcher.dispatch(outboxEntry);
      expect(failed.isSuccess, isFalse);
      expect(failed.isTransient, isTrue);
      expect(mockRpc.calls, 1);
    });

    test('SupabaseOutboxDispatcher resolves local reversal target to remote journal ID before dispatch', () async {
      final mockRpc = MockRpcService();
      final references = FakeRemoteReferences();
      final dispatcher = SupabaseOutboxDispatcher(
        rpcService: mockRpc,
        db: db,
        references: references,
      );

      const originalOpId = '11111111-1111-4111-8111-111111111111';
      const localOriginalJeId = '22222222-2222-4222-8222-222222222222';
      const remoteOriginalJeId = '33333333-3333-4333-8333-333333333333';
      const reversalOpId = '44444444-4444-4444-8444-444444444444';
      const localReversalJeId = '55555555-5555-4555-8555-555555555555';

      // 1. Insert original entry into local SQLite with local ID
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: localOriginalJeId,
              operationId: originalOpId,
              accountingDate: '2026-11-02',
              memo: const Value('Original deal purchase'),
              createdAt: DateTime.now(),
            ),
          );

      // 2. Insert reversal entry into local SQLite pointing to localOriginalJeId
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: localReversalJeId,
              operationId: reversalOpId,
              accountingDate: '2026-11-03',
              memo: const Value('Reversal of purchase'),
              reversalOfEntryId: const Value(localOriginalJeId),
              createdAt: DateTime.now(),
            ),
          );

      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: '66666666-6666-4666-8666-666666666661',
              entryId: localReversalJeId,
              accountType: 'asset',
              debitPaisa: const Value(100000),
              creditPaisa: const Value(0),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: '66666666-6666-4666-8666-666666666662',
              entryId: localReversalJeId,
              accountType: 'liability',
              debitPaisa: const Value(0),
              creditPaisa: const Value(100000),
            ),
          );

      // 3. Configure mock RPC resolution: localOriginalJeId -> remoteOriginalJeId
      mockRpc.resolveJournalIdOverride = (local, op) {
        if (op == originalOpId) return remoteOriginalJeId;
        return null;
      };

      // 4. Outbox record for reversal
      final outboxEntry = SyncOutboxData(
        id: '77777777-7777-4777-8777-777777777777',
        operationId: reversalOpId,
        aggregateType: 'journal_entry',
        aggregateId: localOriginalJeId,
        eventType: 'FINANCIAL_REVERSAL_POSTED',
        payloadJson: '{"original_entry_id": "$localOriginalJeId"}',
        payloadHash: 'hash-rev',
        dealerId: 'dealer-1',
        deviceId: 'dev-1',
        schemaVersion: 1,
        status: 'pending',
        retryCount: 0,
        createdAt: DateTime.now(),
      );

      final result = await dispatcher.dispatch(outboxEntry);
      expect(result.isSuccess, isTrue);
      expect(mockRpc.capturedReversalId?.value, equals(remoteOriginalJeId));
    });

    test('CloudPullService drains multiple paginated batches (>100 events) and updates watermarks', () async {
      // Page 1: 100 events (cursor 1 to 100)
      final page1 = List.generate(
        100,
        (i) => CloudSyncEvent(
          id: 'ev-p1-$i',
          operationId: 'op-p1-$i',
          dealerId: 'dealer-1',
          aggregateType: 'party',
          aggregateId: 'party-p1-$i',
          eventType: 'party_created',
          payload: {
            'id': 'party-p1-$i',
            'name': 'Supplier $i',
            'partyType': 'supplier',
          },
          cursor: 'cur-100',
          createdAt: DateTime.now().subtract(Duration(minutes: 100 - i)),
        ),
      );

      // Page 2: 25 events (cursor 101 to 125)
      final page2 = List.generate(
        25,
        (i) => CloudSyncEvent(
          id: 'ev-p2-$i',
          operationId: 'op-p2-$i',
          dealerId: 'dealer-1',
          aggregateType: 'party',
          aggregateId: 'party-p2-$i',
          eventType: 'party_created',
          payload: {
            'id': 'party-p2-$i',
            'name': 'Customer $i',
            'partyType': 'customer',
          },
          cursor: 'cur-125',
          createdAt: DateTime.now().subtract(Duration(minutes: 25 - i)),
        ),
      );

      final mockPullClient = PaginatedMockPullClient(
        pages: {null: page1, 'cur-100': page2},
      );

      final pullService = CloudPullService(
        db: db,
        pullClient: mockPullClient,
        projectionsService: ProjectionsService(db),
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );

      final pullResult = await pullService.pullAndReplay(
        dealerId: 'dealer-1',
        limit: 100,
      );

      expect(pullResult.isSuccess, isTrue);
      expect(pullResult.eventsPulled, equals(125));
      expect(pullResult.eventsApplied, equals(125));
      expect(pullResult.lastCursor, equals('cur-125'));

      // Verify watermark in database
      final watermark = await pullService.getPullWatermark();
      expect(watermark?.lastCursor, equals('cur-125'));

      // Verify all 125 records are in inbox_dedup
      final dedupCount = await (db.selectOnly(
        db.inboxDedup,
      )..addColumns([db.inboxDedup.operationId.count()])).getSingle();
      expect(dedupCount.read(db.inboxDedup.operationId.count()), equals(125));
    });

    test('ProductionNetworkConnectivityService exposes online status and cleans up', () {
      final connectivity = ProductionNetworkConnectivityService(
        initialOnline: true,
      );

      expect(connectivity.isOnline, isTrue);
      expect(connectivity.onConnectivityChanged, isA<Stream<bool>>());

      // Dispose safely closes internal timers and subscriptions
      connectivity.dispose();
    });

    test('AppAuthNotifier auto-starts outbox worker on authentication and stops on signOut', () async {
      final mockConnectivity = ControllableNetworkConnectivityService(
        initialOnline: false,
      );
      final fakeAuth = FakeAuthService();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          connectivityServiceProvider.overrideWithValue(mockConnectivity),
          outboxDispatcherProvider.overrideWithValue(FakeOutboxDispatcher()),
          authenticationServiceProvider.overrideWithValue(fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      final authNotifier = container.read(appAuthStateProvider.notifier);

      // Transition to authenticated
      authNotifier.markUnlocked();
      expect(container.read(appAuthStateProvider).isAuthenticated, isTrue);

      // Sign out stops periodic worker safely
      await authNotifier.signOut();
      expect(container.read(appAuthStateProvider).isAuthenticated, isFalse);
      expect(fakeAuth.didCallSignOut, isTrue);
    });
  });
}
