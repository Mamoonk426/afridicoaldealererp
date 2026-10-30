import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../accounting/journal_draft.dart';
import '../identity/operation_dedup_service.dart';
import '../types/pkr_amount.dart';
import 'app_failure.dart';

/// Utility mapping arbitrary system exceptions and server errors into typed [AppFailure] models.
class FailureMapper {
  const FailureMapper._();

  /// Converts any thrown error or exception into a strongly-typed [AppFailure].
  static AppFailure fromException(Object error, [StackTrace? stackTrace]) {
    if (error is AppFailure) {
      return error;
    }

    if (error is DuplicateOperationException) {
      return DuplicateOperationFailure(
        message: error.toString(),
        operationId: error.operationId.value,
        cause: error,
        stackTrace: stackTrace,
      );
    }

    if (error is UnbalancedJournalException) {
      return UnbalancedJournalFailure(
        message: error.message,
        totalDebits: const PkrAmount.zero(),
        totalCredits: const PkrAmount.zero(),
        cause: error,
        stackTrace: stackTrace,
      );
    }

    if (error is InvalidJournalLineException) {
      return ValidationFailure(
        message: error.message,
        cause: error,
        stackTrace: stackTrace,
      );
    }

    if (error is FormatException) {
      return ValidationFailure(
        message: error.message,
        cause: error,
        stackTrace: stackTrace,
      );
    }

    if (error is ArgumentError) {
      return ValidationFailure(
        message: error.message?.toString() ?? 'Invalid argument supplied.',
        fieldName: error.name,
        cause: error,
        stackTrace: stackTrace,
      );
    }

    if (error is SocketException || error is HttpException) {
      return NetworkFailure(
        message: error.toString(),
        cause: error,
        stackTrace: stackTrace,
      );
    }

    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('expired') ||
          msg.contains('jwt') ||
          msg.contains('token')) {
        return AuthExpiredFailure(
          message: error.message,
          cause: error,
          stackTrace: stackTrace,
        );
      }
      return UnauthorizedFailure(
        message: error.message,
        cause: error,
        stackTrace: stackTrace,
      );
    }

    if (error is PostgrestException) {
      final msg = error.message;
      if (msg.contains('LockedPeriodException') ||
          msg.contains('period is closed')) {
        return LockedPeriodFailure(
          message: msg,
          periodName: 'Closed Period',
          cause: error,
          stackTrace: stackTrace,
        );
      }
      if (msg.contains('UnbalancedJournalException')) {
        return UnbalancedJournalFailure(
          message: msg,
          totalDebits: const PkrAmount.zero(),
          totalCredits: const PkrAmount.zero(),
          cause: error,
          stackTrace: stackTrace,
        );
      }
      if (msg.contains('duplicate') || error.code == '23505') {
        return DuplicateOperationFailure(
          message: msg,
          operationId: 'unknown',
          cause: error,
          stackTrace: stackTrace,
        );
      }
      if (error.code == '42501' || msg.contains('Unauthorized')) {
        return UnauthorizedFailure(
          message: msg,
          cause: error,
          stackTrace: stackTrace,
        );
      }
    }

    return UnexpectedFailure(
      message: error.toString(),
      cause: error,
      stackTrace: stackTrace,
    );
  }
}
