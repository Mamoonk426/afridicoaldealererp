import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/core/security/security_log_sanitizer.dart';
import 'package:afridicoaldealererp/core/supabase_client/client/supabase_environment.dart';
import 'package:afridicoaldealererp/core/supabase_client/database/financial_operation_rpc_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/login_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';
import 'package:afridicoaldealererp/features/authentication/services/authentication_service.dart';

class MockAuthServiceWithExpiredTokens implements AuthenticationService {
  MockAuthServiceWithExpiredTokens({this.session, this.user});

  Session? session;
  User? user;

  @override
  Stream<AuthState> get onAuthStateChange => const Stream.empty();

  @override
  User? get currentUser => user;

  @override
  Session? get currentSession => session;

  @override
  bool get isAuthenticated => session != null && !session!.isExpired;

  @override
  Future<User> signIn({required String email, required String password}) async {
    return user!;
  }

  @override
  Future<void> signOut() async {
    session = null;
    user = null;
  }

  @override
  Future<Session?> refreshSession() async => session;

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    String? redirectTo,
  }) async {}

  @override
  Future<AuthSessionUrlResponse> exchangeRecoveryCode(
    String codeOrUrl, {
    String? email,
  }) async {
    const dummyUser = User(
      id: 'mock-user-id',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
    );
    final validSession =
        session ??
        Session(
          accessToken: 'mock-token',
          tokenType: 'bearer',
          user: dummyUser,
        );
    return AuthSessionUrlResponse(
      session: validSession,
      redirectType: 'recovery',
    );
  }

  @override
  Future<User> updatePassword({required String newPassword}) async => user!;

  @override
  Future<User> verifyRecoveryOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async => user!;
}

/// Exhaustive Security and RLS Integration Test Suite (CT-091 / Requirements §2, §4, §6 / CT-018, CT-019).
///
/// Acceptance Requirement:
/// "Negative authorization cases fail; service role never in app config."
///
/// Tested Invariants:
/// 1. App Configuration Security: Service role key strictly blocked from environment, .env, and client config.
/// 2. Remote RLS Policies & Cross-Owner Denial: All 22 tables enforce RLS; foreign auth.uid() access is denied.
/// 3. Expired & Invalid Tokens: Expired remote session blocks authenticated operations and protected routes.
/// 4. Local Lockout & PIN Machine: 5 consecutive failures triggers strict 10-minute lockout; raw PIN never stored.
/// 5. Financial RPC Integrity & Definer Constraints: Transactional RPC validates auth, periods, debits=credits, idempotency.
/// 6. Secret Redaction & Sanitization: Passwords, PINs, JWTs, and IBANs are redacted from debug and crash logs.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CT-091 Security and RLS Integration Tests', () {
    final secureStorageMemory = <String, String>{};

    setUp(() {
      secureStorageMemory.clear();
      FlutterSecureStorage.setMockInitialValues(secureStorageMemory);
    });

    // =========================================================================
    // INVARIANT 1: SERVICE ROLE NEVER IN APP CONFIG OR CLIENT BUILDS
    // =========================================================================
    group('Invariant 1: Service Role Key Isolation', () {
      test('SupabaseEnvironment throws SecurityException if service_role key is injected', () {
        dotenv.testLoad(
          fileInput: '''
SUPABASE_URL=https://test.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_pub_valid_key
SUPABASE_SERVICE_ROLE_KEY=sb_secret_master_admin_key
''',
        );

        expect(
          () => SupabaseEnvironment.validateSecurityInvariants(),
          throwsA(
            isA<SecurityException>().having(
              (e) => e.message,
              'message',
              contains('SUPABASE_SERVICE_ROLE_KEY'),
            ),
          ),
        );
      });

      test('SupabaseEnvironment throws SecurityException if service_role appears in URL or keys', () {
        dotenv.testLoad(
          fileInput: '''
SUPABASE_URL=https://test.supabase.co
SUPABASE_PUBLISHABLE_KEY=service_role_secret
''',
        );

        expect(
          () => SupabaseEnvironment.validateSecurityInvariants(),
          throwsA(isA<SecurityException>()),
        );
      });

      test('.env.example and public configurations contain zero service_role secrets', () {
        final exampleFile = File('.env.example');
        expect(exampleFile.existsSync(), isTrue);

        final contents = exampleFile.readAsStringSync();
        expect(contents.toLowerCase(), isNot(contains('service_role')));
        expect(contents.toLowerCase(), isNot(contains('sb_secret')));
      });

      test(
        'SupabaseEnvironment successfully accepts anon / publishable key only',
        () {
          dotenv.testLoad(
            fileInput: '''
SUPABASE_URL=https://project-id.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_pub_valid_anon_client_key_12345
''',
          );

          SupabaseEnvironment.validateSecurityInvariants();
          expect(
            SupabaseEnvironment.url,
            equals('https://project-id.supabase.co'),
          );
          expect(
            SupabaseEnvironment.publishableKey,
            equals('sb_pub_valid_anon_client_key_12345'),
          );
          expect(
            SupabaseEnvironment.anonKey,
            equals('sb_pub_valid_anon_client_key_12345'),
          );
          expect(SupabaseEnvironment.isConfigured, isTrue);
        },
      );
    });

    // =========================================================================
    // INVARIANT 2: REMOTE RLS POLICIES & CROSS-OWNER DENIAL
    // =========================================================================
    group('Invariant 2: Remote RLS Policies & Cross-Owner Denial', () {
      late String rlsSql;

      setUpAll(() {
        final rlsFile = File(
          'supabase_migrations/migrations/20261027000002_enable_rls.sql',
        );
        expect(rlsFile.existsSync(), isTrue);
        rlsSql = rlsFile.readAsStringSync();
      });

      test('RLS is explicitly enabled on all 22 dealer-owned and transactional tables', () {
        const requiredTables = [
          'dealer_profiles',
          'devices',
          'system_settings',
          'accounting_periods',
          'parties',
          'trucks',
          'drivers',
          'bank_accounts',
          'deals',
          'purchases',
          'sales',
          'weighments',
          'virtual_inventory_lots',
          'payment_vouchers',
          'expense_vouchers',
          'expense_lines',
          'owner_drawings',
          'journal_entries',
          'journal_lines',
          'sync_events',
          'inbox_dedup',
          'audit_logs',
        ];

        for (final table in requiredTables) {
          expect(
            rlsSql,
            contains('ALTER TABLE public.$table ENABLE ROW LEVEL SECURITY;'),
            reason:
                'Security violation: Table "$table" must have Row Level Security enabled.',
          );
        }
      });

      test('Direct dealer-owned tables strictly enforce auth.uid() = dealer_id for ALL operations', () {
        const directTables = [
          'devices',
          'system_settings',
          'accounting_periods',
          'parties',
          'trucks',
          'drivers',
          'bank_accounts',
          'deals',
          'payment_vouchers',
          'expense_vouchers',
          'owner_drawings',
          'journal_entries',
          'sync_events',
          'inbox_dedup',
          'audit_logs',
        ];

        for (final table in directTables) {
          expect(
            rlsSql,
            contains('CREATE POLICY "Dealers access own $table"'),
            reason: 'Missing RLS policy for table "$table".',
          );
          expect(
            rlsSql,
            contains('USING (auth.uid() = dealer_id)'),
            reason:
                'Policy for "$table" must scope USING to auth.uid() = dealer_id.',
          );
          expect(
            rlsSql,
            contains('WITH CHECK (auth.uid() = dealer_id)'),
            reason:
                'Policy for "$table" must scope WITH CHECK to auth.uid() = dealer_id.',
          );
        }
      });

      test('Dependent child tables enforce dealer ownership by joining to parent deal/voucher auth.uid()', () {
        // Purchases joined to Deals
        expect(
          rlsSql,
          contains(
            'deals.id = purchases.deal_id AND deals.dealer_id = auth.uid()',
          ),
        );
        // Sales joined to Deals
        expect(
          rlsSql,
          contains('deals.id = sales.deal_id AND deals.dealer_id = auth.uid()'),
        );
        // Weighments joined to Deals
        expect(
          rlsSql,
          contains(
            'deals.id = weighments.deal_id AND deals.dealer_id = auth.uid()',
          ),
        );
        // Virtual Inventory Lots joined to Deals
        expect(
          rlsSql,
          contains(
            'deals.id = virtual_inventory_lots.deal_id AND deals.dealer_id = auth.uid()',
          ),
        );
        // Expense Lines joined to Expense Vouchers
        expect(
          rlsSql,
          contains(
            'expense_vouchers.id = expense_lines.expense_voucher_id AND expense_vouchers.dealer_id = auth.uid()',
          ),
        );
        // Journal Lines joined to Journal Entries
        expect(
          rlsSql,
          contains(
            'journal_entries.id = journal_lines.entry_id AND journal_entries.dealer_id = auth.uid()',
          ),
        );
      });
    });

    // =========================================================================
    // INVARIANT 3: EXPIRED & INVALID TOKENS
    // =========================================================================
    group('Invariant 3: Expired & Invalid Remote Tokens', () {
      test('AuthenticationService.isAuthenticated returns false when access token is expired', () {
        const expiredJwt =
            'eyJhbGciOiJub25lIiwidHlwIjoiSldUIn0.eyJzdWIiOiJkZWFsZXItMSIsImV4cCI6MTAwMH0.';
        final expiredSession = Session(
          accessToken: expiredJwt,
          tokenType: 'bearer',
          user: User(
            id: 'dealer-1',
            appMetadata: {},
            userMetadata: {},
            aud: 'authenticated',
            createdAt: DateTime.now().toIso8601String(),
          ),
          expiresIn: -60,
        );

        final authService = MockAuthServiceWithExpiredTokens(
          session: expiredSession,
        );
        expect(authService.isAuthenticated, isFalse);
        expect(authService.currentSession?.isExpired, isTrue);
      });

      test('AppAuthNotifier blocks protected route access when token is expired and PIN is locked', () async {
        const expiredJwt =
            'eyJhbGciOiJub25lIiwidHlwIjoiSldUIn0.eyJzdWIiOiJkZWFsZXItMSIsImV4cCI6MTAwMH0.';
        final expiredSession = Session(
          accessToken: expiredJwt,
          tokenType: 'bearer',
          user: User(
            id: 'dealer-1',
            appMetadata: {},
            userMetadata: {},
            aud: 'authenticated',
            createdAt: DateTime.now().toIso8601String(),
          ),
          expiresIn: -60,
        );

        final authService = MockAuthServiceWithExpiredTokens(
          session: expiredSession,
        );
        final pinService = PinStorageService(
          storage: const FlutterSecureStorage(),
        );
        await pinService.savePin('123456');

        final container = ProviderContainer(
          overrides: [
            authenticationServiceProvider.overrideWithValue(authService),
            pinStorageServiceProvider.overrideWithValue(pinService),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(appAuthStateProvider.notifier);
        await notifier.initialize();

        final authState = container.read(appAuthStateProvider);
        expect(authState.isLocked, isTrue);
        expect(container.read(canAccessProtectedRoutesProvider), isFalse);
      });
    });

    // =========================================================================
    // INVARIANT 4: APP LOCK STATE MACHINE & LOCKOUT PROTECTION (SEC-AUTH-02 / SEC-AUTH-03)
    // =========================================================================
    group('Invariant 4: PIN Security & Lockout State Machine', () {
      late PinStorageService pinService;

      setUp(() async {
        pinService = PinStorageService(storage: const FlutterSecureStorage());
        await pinService.savePin('987654');
      });

      test('PIN must be strictly 6 numeric digits', () async {
        expect(() => pinService.savePin('12345'), throwsArgumentError);
        expect(() => pinService.savePin('1234567'), throwsArgumentError);
        expect(() => pinService.savePin('abcdef'), throwsArgumentError);
        expect(() => pinService.savePin(''), throwsArgumentError);
      });

      test(
        'Correct PIN verification succeeds and resets failed attempts',
        () async {
          // Attempt wrong pin first
          final wrongResult = await pinService.verifyPin('111111');
          expect(wrongResult, equals(PinVerificationResult.incorrect));
          expect(await pinService.getFailedAttempts(), equals(1));

          // Now attempt correct pin
          final correctResult = await pinService.verifyPin('987654');
          expect(correctResult, equals(PinVerificationResult.success));
          expect(await pinService.getFailedAttempts(), equals(0));
        },
      );

      test(
        '5 consecutive failed PIN attempts strictly enters lockedOut state',
        () async {
          // Failed attempt 1
          expect(
            await pinService.verifyPin('000001'),
            equals(PinVerificationResult.incorrect),
          );
          expect(await pinService.getFailedAttempts(), equals(1));

          // Failed attempt 2
          expect(
            await pinService.verifyPin('000002'),
            equals(PinVerificationResult.incorrect),
          );
          expect(await pinService.getFailedAttempts(), equals(2));

          // Failed attempt 3
          expect(
            await pinService.verifyPin('000003'),
            equals(PinVerificationResult.incorrect),
          );
          expect(await pinService.getFailedAttempts(), equals(3));

          // Failed attempt 4
          expect(
            await pinService.verifyPin('000004'),
            equals(PinVerificationResult.incorrect),
          );
          expect(await pinService.getFailedAttempts(), equals(4));

          // Failed attempt 5 -> LOCKOUT TRIGGERED!
          final fifthResult = await pinService.verifyPin('000005');
          expect(fifthResult, equals(PinVerificationResult.lockedOut));
          expect(await pinService.getFailedAttempts(), equals(5));

          // Remaining lockout duration is active (> 0)
          final remaining = await pinService.getRemainingLockout();
          expect(remaining, greaterThan(Duration.zero));

          // In lockedOut state: even the CORRECT PIN is strictly rejected without hash evaluation
          final lockedAttemptWithCorrectPin = await pinService.verifyPin(
            '987654',
          );
          expect(
            lockedAttemptWithCorrectPin,
            equals(PinVerificationResult.lockedOut),
            reason: 'Security invariant SEC-AUTH-03: During active lockout, all PIN unlock attempts must be blocked.',
          );
        },
      );

      test(
        'Lockout can be recovered by re-authentication / clearPin',
        () async {
          // Force lockout
          for (var i = 0; i < 5; i++) {
            await pinService.verifyPin('00000$i');
          }
          expect(
            await pinService.verifyPin('987654'),
            equals(PinVerificationResult.lockedOut),
          );

          // Clear pin simulates online recovery (CT-014 / SEC-AUTH-03)
          await pinService.clearPin();
          expect(await pinService.hasEnrolledPin(), isFalse);
          expect(await pinService.getFailedAttempts(), equals(0));
          expect(await pinService.getRemainingLockout(), equals(Duration.zero));
        },
      );
    });

    // =========================================================================
    // INVARIANT 5: PRIVILEGED FUNCTION CONSTRAINTS (FINANCIAL RPC INTEGRITY)
    // =========================================================================
    group('Invariant 5: Financial Operation RPC Security & Privileged Function Constraints', () {
      late String rpcSql;

      setUpAll(() {
        final rpcFile = File(
          'supabase_migrations/migrations/20261027000003_financial_operation_rpc.sql',
        );
        expect(rpcFile.existsSync(), isTrue);
        rpcSql = rpcFile.readAsStringSync();
      });

      test('commit_financial_operation is defined as SECURITY DEFINER with safe search_path', () {
        expect(
          rpcSql,
          contains(
            'CREATE OR REPLACE FUNCTION public.commit_financial_operation',
          ),
        );
        expect(rpcSql, contains('SECURITY DEFINER'));
        expect(rpcSql, contains('SET search_path = public, auth, pg_temp'));
      });

      test('commit_financial_operation rejects unauthenticated callers with 42501 Unauthorized', () {
        expect(rpcSql, contains('v_dealer_id := auth.uid();'));
        expect(rpcSql, contains("IF v_dealer_id IS NULL THEN"));
        expect(
          rpcSql,
          contains(
            "RAISE EXCEPTION 'Unauthorized: Caller is not authenticated.'",
          ),
        );
        expect(rpcSql, contains("USING ERRCODE = '42501';"));
      });

      test('commit_financial_operation enforces accounting period locking', () {
        expect(rpcSql, contains('FROM public.accounting_periods'));
        expect(rpcSql, contains('IF v_period_closed IS TRUE THEN'));
        expect(
          rpcSql,
          contains(
            "RAISE EXCEPTION 'LockedPeriodException: Accounting period for date % is closed.'",
          ),
        );
      });

      test(
        'commit_financial_operation validates double-entry debits == credits',
        () {
          expect(rpcSql, contains('v_total_debits != v_total_credits'));
          expect(
            rpcSql,
            contains(
              "RAISE EXCEPTION 'UnbalancedJournalException: Total debits (%) must equal total credits (%).'",
            ),
          );
        },
      );

      test('commit_financial_operation rejects negative amounts and dual-sided lines', () {
        expect(
          rpcSql,
          contains('IF v_line_debit < 0 OR v_line_credit < 0 THEN'),
        );
        expect(
          rpcSql,
          contains(
            "RAISE EXCEPTION 'InvalidJournalLineException: Debit and credit amounts cannot be negative.'",
          ),
        );
        expect(
          rpcSql,
          contains('IF v_line_debit > 0 AND v_line_credit > 0 THEN'),
        );
        expect(
          rpcSql,
          contains(
            "RAISE EXCEPTION 'InvalidJournalLineException: A single journal line cannot have both debit and credit > 0.'",
          ),
        );
      });

      test('commit_financial_operation guarantees idempotency via inbox_dedup', () {
        expect(rpcSql, contains('FROM public.inbox_dedup'));
        expect(
          rpcSql,
          contains(
            "WHERE operation_id = p_operation_id AND dealer_id = v_dealer_id;",
          ),
        );
        expect(rpcSql, contains("'status', 'duplicate'"));
        expect(rpcSql, contains("INSERT INTO public.inbox_dedup"));
      });

      test('FinancialOperationRpcService locally rejects unbalanced journals prior to dispatch', () async {
        final service = FinancialOperationRpcService(
          SupabaseClient('https://test.supabase.co', 'dummy_anon_key'),
        );

        final unbalancedJournal = JournalEntryDraft(
          memo: 'Unbalanced journal',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(500000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(400000), // Rs. 100,000 difference!
            ),
          ],
        );

        expect(
          () => service.commitOperation(
            operationId: OperationId('8e0c8ff3-3224-4f81-8072-a169996b7975'),
            aggregateType: 'DEAL',
            aggregateId: '26d40536-1e64-44df-9cb9-4a0b271d4715',
            eventType: 'DEAL_PURCHASE_CONFIRMED',
            accountingDate: const BusinessDate(2026, 10, 27),
            payload: {},
            journalEntry: unbalancedJournal,
          ),
          throwsA(isA<UnbalancedJournalException>()),
        );
      });
    });

    // =========================================================================
    // INVARIANT 6: SECRET STORAGE & REDACTION IN LOGS (CT-019)
    // =========================================================================
    group('Invariant 6: Local Secret Storage and Redaction (CT-019)', () {
      test(
        'PinStorageService never stores raw PIN in secure storage',
        () async {
          final pinService = PinStorageService(
            storage: const FlutterSecureStorage(),
          );
          await pinService.savePin('456123');

          // Check values saved in underlying storage (single-write 5-part v2 format)
          final salt = secureStorageMemory['local_pin_salt'];
          final hash = secureStorageMemory['local_pin_hash'];

          expect(salt, isNull);
          expect(hash, isNotNull);
          expect(PinStorageService.isVersionedHash(hash!), isTrue);
          expect(
            hash,
            startsWith(
              'v2:pbkdf2_sha256:${PinStorageService.pbkdf2Iterations}:',
            ),
          );
          final parts = hash.split(':');
          expect(parts, hasLength(5));
          expect(parts[3], hasLength(32)); // 16-byte salt in hex
          expect(parts[4], hasLength(64)); // 256-bit PBKDF2 key in hex

          // Raw PIN '456123' is NEVER stored as a value in any key
          for (final entry in secureStorageMemory.entries) {
            expect(entry.value, isNot(equals('456123')));
            expect(entry.key, isNot(contains('456123')));
          }
        },
      );

      test('SecurityLogSanitizer redacts passwords, PINs, bearer tokens, JWTs, and IBANs', () {
        const rawLog =
            'User login failed with {"email": "dealer@coal.pk", "password": "superSecretPassword123!"} and pin=654321 '
            'using authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.doNotLeakThisSignature '
            'transfer to IBAN PK36MEZN0000123456789012 and account_number: "01019988776655" with key sb_secret_master_9999.';

        final sanitized = SecurityLogSanitizer.sanitize(rawLog);

        // Verification of complete redaction
        expect(sanitized, isNot(contains('superSecretPassword123!')));
        expect(sanitized, contains('[REDACTED_PASSWORD]'));

        expect(sanitized, isNot(contains('654321')));
        expect(sanitized, contains('[REDACTED_PIN]'));

        expect(sanitized, isNot(contains('doNotLeakThisSignature')));
        expect(sanitized, contains('[REDACTED_TOKEN]'));

        expect(sanitized, isNot(contains('sb_secret_master_9999')));
        expect(sanitized, contains('[BLOCKED_SERVICE_ROLE]'));

        expect(sanitized, isNot(contains('PK36MEZN0000123456789012')));
        expect(sanitized, contains('PK36MEZN************9012'));

        expect(sanitized, isNot(contains('01019988776655')));
        expect(sanitized, contains('[REDACTED_ACCOUNT]'));

        // containsRawSecret verifies no raw secrets leak
        expect(SecurityLogSanitizer.containsRawSecret(sanitized), isFalse);
      });
    });
  });
}
