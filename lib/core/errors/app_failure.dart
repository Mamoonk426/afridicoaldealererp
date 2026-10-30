import 'package:flutter/foundation.dart';

import '../types/pkr_amount.dart';
import 'failure_code.dart';

/// Sealed domain failure hierarchy representing all recoverable and fatal domain errors.
@immutable
sealed class AppFailure implements Exception {
  const AppFailure({
    required this.message,
    required this.code,
    this.userMessage,
    this.cause,
    this.stackTrace,
  });

  final String message;
  final FailureCode code;
  final String? userMessage;
  final Object? cause;
  final StackTrace? stackTrace;

  /// User-friendly explanation suitable for presentation in dialogs, toasts, or error cards.
  String get displayMessage => userMessage ?? message;

  @override
  String toString() => '$runtimeType(${code.wireCode}): $message';
}

/// Validation failure for malformed user inputs, illegal values, or broken form invariants.
final class ValidationFailure extends AppFailure {
  const ValidationFailure({
    required super.message,
    this.fieldName,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.invalidInput);

  final String? fieldName;
}

/// Payout failure when an owned account has fewer available funds than the requested voucher amount.
final class InsufficientFundsFailure extends AppFailure {
  const InsufficientFundsFailure({
    required super.message,
    required this.availableFunds,
    required this.requestedAmount,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.insufficientFunds);

  final PkrAmount availableFunds;
  final PkrAmount requestedAmount;

  @override
  String get displayMessage =>
      userMessage ??
      'Insufficient funds: Available ${availableFunds.formatPkr()}, but requested ${requestedAmount.formatPkr()}.';
}

/// Duplicate operation failure when an operation UUID has already been processed (idempotency guard).
final class DuplicateOperationFailure extends AppFailure {
  const DuplicateOperationFailure({
    required super.message,
    required this.operationId,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.duplicateOperation);

  final String operationId;

  @override
  String get displayMessage =>
      userMessage ?? 'This operation has already been executed ($operationId).';
}

/// Sync conflict failure when remote state conflicts with unposted local edits.
final class SyncConflictFailure extends AppFailure {
  const SyncConflictFailure({
    required super.message,
    this.aggregateId,
    this.expectedRevision,
    this.actualRevision,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.syncConflict);

  final String? aggregateId;
  final int? expectedRevision;
  final int? actualRevision;

  @override
  String get displayMessage =>
      userMessage ??
      'Sync conflict detected. Please review and reconcile changes.';
}

/// Accounting period failure when attempting to post into a closed or locked period.
final class LockedPeriodFailure extends AppFailure {
  const LockedPeriodFailure({
    required super.message,
    required this.periodName,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.lockedPeriod);

  final String periodName;

  @override
  String get displayMessage =>
      userMessage ??
      'The accounting period "$periodName" is closed. Postings are prohibited.';
}

/// Authentication session expiry failure requiring online re-authentication or local PIN unlock.
final class AuthExpiredFailure extends AppFailure {
  const AuthExpiredFailure({
    required super.message,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.authExpired);

  @override
  String get displayMessage =>
      userMessage ??
      'Your session has expired. Please sign in or enter your PIN to continue.';
}

/// Authorization failure when caller lacks sufficient permissions or violates dealer scoping.
final class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure({
    required super.message,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.unauthorized);

  @override
  String get displayMessage =>
      userMessage ?? 'You do not have permission to perform this action.';
}

/// Reference failure when a referenced party, deal, truck, driver, or account does not exist.
final class InvalidReferenceFailure extends AppFailure {
  const InvalidReferenceFailure({
    required super.message,
    this.referenceType,
    this.referenceId,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.invalidReference);

  final String? referenceType;
  final String? referenceId;

  @override
  String get displayMessage =>
      userMessage ??
      'The referenced record $referenceType ($referenceId) was not found.';
}

/// Ledger failure when debit legs do not equal credit legs.
final class UnbalancedJournalFailure extends AppFailure {
  const UnbalancedJournalFailure({
    required super.message,
    required this.totalDebits,
    required this.totalCredits,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.unbalancedJournal);

  final PkrAmount totalDebits;
  final PkrAmount totalCredits;

  @override
  String get displayMessage =>
      userMessage ??
      'Journal entries must balance. Debits (${totalDebits.formatPkr()}) != Credits (${totalCredits.formatPkr()}).';
}

/// Temporary network or remote service unavailability failure.
final class NetworkFailure extends AppFailure {
  const NetworkFailure({
    required super.message,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.temporarilyUnavailable);

  @override
  String get displayMessage =>
      userMessage ??
      'Network connection unavailable. Changes will sync when online.';
}

/// Unexpected or fatal runtime exception.
final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure({
    required super.message,
    super.userMessage,
    super.cause,
    super.stackTrace,
  }) : super(code: FailureCode.unexpectedError);

  @override
  String get displayMessage =>
      userMessage ??
      'An unexpected error occurred. Please try again or contact support.';
}
