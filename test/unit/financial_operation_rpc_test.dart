import 'dart:io';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/supabase_client/database/financial_operation_rpc_service.dart';
import 'package:afridicoaldealererp/core/types/types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('CT-009 Financial Operation RPC Tests', () {
    test('RpcOperationResult parses applied and duplicate responses', () {
      final appliedJson = {
        'status': 'applied',
        'operation_id': '8e0c8ff3-3224-4f81-8072-a169996b7975',
        'journal_entry_id': '26d40536-1e64-44df-9cb9-4a0b271d4715',
        'committed_at': '2026-10-27T08:00:00Z',
      };

      final appliedResult = RpcOperationResult.fromJson(appliedJson);
      expect(appliedResult.isApplied, isTrue);
      expect(appliedResult.isDuplicate, isFalse);
      expect(appliedResult.status, RpcStatus.applied);
      expect(appliedResult.operationId, '8e0c8ff3-3224-4f81-8072-a169996b7975');
      expect(
        appliedResult.journalEntryId,
        '26d40536-1e64-44df-9cb9-4a0b271d4715',
      );

      final duplicateJson = {
        'status': 'duplicate',
        'operation_id': '8e0c8ff3-3224-4f81-8072-a169996b7975',
        'message': 'Operation has already been committed.',
        'processed_at': '2026-10-27T08:00:00Z',
      };

      final dupResult = RpcOperationResult.fromJson(duplicateJson);
      expect(dupResult.isDuplicate, isTrue);
      expect(dupResult.isApplied, isFalse);
      expect(dupResult.status, RpcStatus.duplicate);
      expect(dupResult.message, contains('already been committed'));
    });

    test('FinancialOperationRpcService rejects unbalanced journal before network call', () async {
      final service = FinancialOperationRpcService(
        SupabaseClient('https://test.supabase.co', 'dummy_anon_key'),
      );

      final unbalancedJournal = JournalEntryDraft(
        memo: 'Unbalanced journal',
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(100000),
          ),
          JournalLineDraft.credit(
            accountType: AccountType.liability,
            amount: PkrAmount.fromRupees(90000), // Rs. 10,000 difference!
          ),
        ],
      );

      expect(() async {
        await service.commitOperation(
          operationId: OperationId('8e0c8ff3-3224-4f81-8072-a169996b7975'),
          aggregateType: 'DEAL',
          aggregateId: '26d40536-1e64-44df-9cb9-4a0b271d4715',
          eventType: 'DEAL_PURCHASE_CONFIRMED',
          accountingDate: const BusinessDate(2026, 10, 27),
          payload: {},
          journalEntry: unbalancedJournal,
        );
      }, throwsA(isA<UnbalancedJournalException>()));
    });

    test(
      'PostgreSQL RPC migration file exists and enforces all server invariants',
      () {
        final rpcFile = File(
          'supabase_migrations/migrations/20261027000003_financial_operation_rpc.sql',
        );
        expect(rpcFile.existsSync(), isTrue);

        final sql = rpcFile.readAsStringSync();

        // Invariants check
        expect(
          sql,
          contains(
            'CREATE OR REPLACE FUNCTION public.commit_financial_operation',
          ),
        );
        expect(sql, contains('SECURITY DEFINER'));
        expect(sql, contains('auth.uid()'));
        expect(sql, contains('inbox_dedup'));
        expect(sql, contains("'status', 'duplicate'"));
        expect(sql, contains('accounting_periods'));
        expect(sql, contains('v_total_debits != v_total_credits'));
        expect(sql, contains('INSERT INTO public.journal_entries'));
        expect(sql, contains('INSERT INTO public.journal_lines'));
        expect(sql, contains('INSERT INTO public.sync_events'));
        expect(sql, contains("'status', 'applied'"));

        // CT-009 server validation invariants (funds and ownership)
        expect(sql, contains('ReferenceOwnershipException: Bank account'));
        expect(sql, contains('ReferenceOwnershipException: Party'));
        expect(sql, contains('InsufficientFundsException: Bank account'));
        expect(sql, contains('v_current_balance < v_line_credit'));

        // CT-020 / CT-030 atomic prefix provisioning RPC
        expect(
          sql,
          contains('CREATE OR REPLACE FUNCTION public.provision_device_prefix'),
        );
        expect(sql, contains('pg_advisory_xact_lock'));
        expect(sql, contains("'device_prefix', v_allocated_prefix"));
      },
    );

    test(
      'Reversal migration 20261103000008 resolves reversal targets across distributed UUID domains',
      () {
        final migrationFile = File(
          'supabase_migrations/migrations/20261103000008_resolve_reversal_journal_fkey.sql',
        );
        expect(migrationFile.existsSync(), isTrue);

        final sql = migrationFile.readAsStringSync();
        expect(sql, contains('v_resolved_reversal_id'));
        expect(sql, contains('WHERE id = p_reversal_of_entry_id'));
        expect(sql, contains('WHERE operation_id = p_reversal_of_entry_id::TEXT'));
        expect(
          sql,
          contains(
            "WHERE operation_id = (p_payload->>'original_operation_id')::TEXT",
          ),
        );
        expect(sql, contains('reversal_of_entry_id,\n            is_reversed,'));
      },
    );
  });
}
