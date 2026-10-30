import 'package:flutter/foundation.dart';

import '../identity/identifiers.dart';
import '../types/pkr_amount.dart';

/// Account classification in standard double-entry bookkeeping.
enum AccountType {
  asset,
  liability,
  equity,
  revenue,
  expense;

  static AccountType parse(String value) {
    return AccountType.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => throw ArgumentError.value(
        value,
        'AccountType',
        'Unknown account type',
      ),
    );
  }
}

/// A single debit or credit line in a balanced double-entry journal draft.
@immutable
class JournalLineDraft {
  const JournalLineDraft({
    this.accountId,
    this.partyId,
    required this.accountType,
    this.debit = const PkrAmount.zero(),
    this.credit = const PkrAmount.zero(),
    this.memo,
  });

  final AccountId? accountId;
  final PartyId? partyId;
  final AccountType accountType;
  final PkrAmount debit;
  final PkrAmount credit;
  final String? memo;

  /// Convenience constructor for a debit line.
  factory JournalLineDraft.debit({
    AccountId? accountId,
    PartyId? partyId,
    required AccountType accountType,
    required PkrAmount amount,
    String? memo,
  }) {
    return JournalLineDraft(
      accountId: accountId,
      partyId: partyId,
      accountType: accountType,
      debit: amount,
      credit: const PkrAmount.zero(),
      memo: memo,
    );
  }

  /// Convenience constructor for a credit line.
  factory JournalLineDraft.credit({
    AccountId? accountId,
    PartyId? partyId,
    required AccountType accountType,
    required PkrAmount amount,
    String? memo,
  }) {
    return JournalLineDraft(
      accountId: accountId,
      partyId: partyId,
      accountType: accountType,
      debit: const PkrAmount.zero(),
      credit: amount,
      memo: memo,
    );
  }

  void validate() {
    if (debit.isNegative || credit.isNegative) {
      throw const InvalidJournalLineException(
        'Journal line amounts cannot be negative.',
      );
    }
    if (debit.isZero && credit.isZero) {
      throw const InvalidJournalLineException(
        'Journal line must have either debit or credit > 0.',
      );
    }
    if (!debit.isZero && !credit.isZero) {
      throw const InvalidJournalLineException(
        'A single journal line cannot have both debit and credit > 0.',
      );
    }
  }
}

/// A balanced double-entry journal draft.
@immutable
class JournalEntryDraft {
  const JournalEntryDraft({
    this.memo,
    this.reversalOfEntryId,
    required this.lines,
  });

  final String? memo;
  final JournalEntryId? reversalOfEntryId;
  final List<JournalLineDraft> lines;

  /// Validates that lines are balanced (total debits == total credits > 0)
  /// and each line adheres to double-entry invariants.
  void validateBalanced() {
    if (lines.length < 2) {
      throw const UnbalancedJournalException(
        'A double-entry journal must have at least 2 lines (debit and credit legs).',
      );
    }

    var totalDebitPaisa = 0;
    var totalCreditPaisa = 0;

    for (final line in lines) {
      line.validate();
      totalDebitPaisa += line.debit.paisa;
      totalCreditPaisa += line.credit.paisa;
    }

    if (totalDebitPaisa == 0) {
      throw const UnbalancedJournalException(
        'Journal total debit amount must be greater than zero.',
      );
    }

    if (totalDebitPaisa != totalCreditPaisa) {
      throw UnbalancedJournalException(
        'Unbalanced journal entry: Total debits (Rs. ${(totalDebitPaisa / 100).toStringAsFixed(2)}) '
        'does not equal total credits (Rs. ${(totalCreditPaisa / 100).toStringAsFixed(2)}). '
        'Difference: Rs. ${((totalDebitPaisa - totalCreditPaisa).abs() / 100).toStringAsFixed(2)}.',
      );
    }
  }

  PkrAmount get totalAmount {
    var sum = 0;
    for (final line in lines) {
      sum += line.debit.paisa;
    }
    return PkrAmount.fromPaisa(sum);
  }
}

/// Exception thrown when debits and credits do not balance.
class UnbalancedJournalException implements Exception {
  final String message;
  const UnbalancedJournalException(this.message);

  @override
  String toString() => 'UnbalancedJournalException: $message';
}

/// Exception thrown when a journal line has invalid debit/credit configurations.
class InvalidJournalLineException implements Exception {
  final String message;
  const InvalidJournalLineException(this.message);

  @override
  String toString() => 'InvalidJournalLineException: $message';
}
