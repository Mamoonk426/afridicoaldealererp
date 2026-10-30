import 'dart:io';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/errors/errors.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('CT-011 Error and Result Taxonomy Tests', () {
    test('UI clearly distinguishes all required failure categories', () {
      const validation = ValidationFailure(
        message: 'Invalid truck number',
        fieldName: 'plateNumber',
      );
      expect(validation.code, FailureCode.invalidInput);
      expect(validation.displayMessage, 'Invalid truck number');

      final funds = InsufficientFundsFailure(
        message: 'Overdraft not allowed',
        availableFunds: PkrAmount.fromRupees(15000),
        requestedAmount: PkrAmount.fromRupees(50000),
      );
      expect(funds.code, FailureCode.insufficientFunds);
      expect(funds.displayMessage, contains('Available Rs 15,000.00'));
      expect(funds.displayMessage, contains('requested Rs 50,000.00'));

      const duplicate = DuplicateOperationFailure(
        message: 'Replay detected',
        operationId: 'op-1234',
      );
      expect(duplicate.code, FailureCode.duplicateOperation);
      expect(duplicate.displayMessage, contains('op-1234'));

      const conflict = SyncConflictFailure(
        message: 'Clock mismatch',
        aggregateId: 'deal-5',
        expectedRevision: 2,
        actualRevision: 3,
      );
      expect(conflict.code, FailureCode.syncConflict);
      expect(conflict.displayMessage, contains('Sync conflict detected'));

      const lockedPeriod = LockedPeriodFailure(
        message: 'Month is closed',
        periodName: '2026-09',
      );
      expect(lockedPeriod.code, FailureCode.lockedPeriod);
      expect(lockedPeriod.displayMessage, contains('2026-09'));

      const authExpired = AuthExpiredFailure(message: 'JWT expired');
      expect(authExpired.code, FailureCode.authExpired);
      expect(authExpired.displayMessage, contains('session has expired'));
    });

    test('FailureCode matches wire codes reliably', () {
      expect(
        FailureCode.fromWireCode('INVALID_INPUT'),
        FailureCode.invalidInput,
      );
      expect(
        FailureCode.fromWireCode('INSUFFICIENT_FUNDS'),
        FailureCode.insufficientFunds,
      );
      expect(
        FailureCode.fromWireCode('DUPLICATE_OPERATION'),
        FailureCode.duplicateOperation,
      );
      expect(
        FailureCode.fromWireCode('SYNC_CONFLICT'),
        FailureCode.syncConflict,
      );
      expect(
        FailureCode.fromWireCode('LOCKED_PERIOD'),
        FailureCode.lockedPeriod,
      );
      expect(FailureCode.fromWireCode('AUTH_EXPIRED'), FailureCode.authExpired);
      expect(
        FailureCode.fromWireCode('unknown_xyz'),
        FailureCode.unexpectedError,
      );
    });

    test('AppResult models success and failure with pattern matching and transformations', () {
      const successResult = AppResult<int>.success(42);
      expect(successResult.isSuccess, isTrue);
      expect(successResult.isFailure, isFalse);
      expect(successResult.dataOrNull, 42);
      expect(successResult.getOrElse(0), 42);

      final mapped = successResult.map((val) => 'Value: $val');
      expect(mapped.dataOrNull, 'Value: 42');

      const failureResult = AppResult<int>.failure(
        ValidationFailure(message: 'Invalid number'),
      );
      expect(failureResult.isSuccess, isFalse);
      expect(failureResult.isFailure, isTrue);
      expect(failureResult.failureOrNull, isA<ValidationFailure>());
      expect(failureResult.getOrElse(0), 0);

      // Fold test
      final foldedSuccess = successResult.fold(
        (data) => 'OK $data',
        (failure) => 'ERR ${failure.displayMessage}',
      );
      expect(foldedSuccess, 'OK 42');

      final foldedFailure = failureResult.fold(
        (data) => 'OK $data',
        (failure) => 'ERR ${failure.displayMessage}',
      );
      expect(foldedFailure, 'ERR Invalid number');
    });

    test('FailureMapper converts domain and network exceptions into typed failures', () {
      // 1. DuplicateOperationException
      final dupEx = DuplicateOperationException(
        OperationId('8e0c8ff3-3224-4f81-8072-a169996b7975'),
      );
      final dupFailure = FailureMapper.fromException(dupEx);
      expect(dupFailure, isA<DuplicateOperationFailure>());
      expect(
        (dupFailure as DuplicateOperationFailure).operationId,
        '8e0c8ff3-3224-4f81-8072-a169996b7975',
      );

      // 2. UnbalancedJournalException
      const unbalEx = UnbalancedJournalException('Debits do not equal credits');
      final unbalFailure = FailureMapper.fromException(unbalEx);
      expect(unbalFailure, isA<UnbalancedJournalFailure>());

      // 3. AuthException with expired token
      const authEx = AuthException('JWT expired or invalid token');
      final authFailure = FailureMapper.fromException(authEx);
      expect(authFailure, isA<AuthExpiredFailure>());

      // 4. PostgrestException with closed period
      const pgEx = PostgrestException(
        message: 'LockedPeriodException: Accounting period is closed',
      );
      final pgFailure = FailureMapper.fromException(pgEx);
      expect(pgFailure, isA<LockedPeriodFailure>());

      // 5. Network / Socket exception
      const sockEx = SocketException('Failed host lookup');
      final sockFailure = FailureMapper.fromException(sockEx);
      expect(sockFailure, isA<NetworkFailure>());
    });
  });
}
