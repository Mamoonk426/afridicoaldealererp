import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/database/app_database.dart' as db;
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/sync/services/mutable_record_sync.dart';
import '../models/owned_account.dart';

class OwnedAccountService {
  OwnedAccountService({
    required db.AppDatabase database,
    required this.uuidService,
    String? dealerId,
    SupabaseClient? supabaseClient,
  }) : _db = database,
       _mutable = MutableRecordSync(database),
       _dealerId = dealerId ?? '00000000-0000-0000-0000-000000000001',
       _supabase = supabaseClient;

  final db.AppDatabase _db;
  final MutableRecordSync _mutable;
  final UuidService uuidService;
  final String _dealerId;
  final SupabaseClient? _supabase;

  String get dealerId => _supabase?.auth.currentUser?.id ?? _dealerId;

  Stream<List<OwnedAccount>> watchAccounts({bool includeArchived = false}) {
    final query = _db.select(_db.bankAccounts)
      ..where((a) => a.dealerId.equals(dealerId))
      ..orderBy([(a) => OrderingTerm.asc(a.accountLabel)]);
    if (!includeArchived) query.where((a) => a.archivedAt.isNull());
    return query.watch().map((rows) => rows.map(_map).toList());
  }

  Future<OwnedAccount?> getCashInHand() async {
    final rows =
        await (_db.select(_db.bankAccounts)..where(
              (a) => a.dealerId.equals(dealerId) & a.isSystemCash.equals(true),
            ))
            .get();
    return rows.isEmpty ? null : _map(rows.first);
  }

  Future<OwnedAccount> ensureCashInHand() async {
    final existing = await getCashInHand();
    if (existing != null) {
      if (existing.isArchived) {
        await _db.transaction(() async {
          await (_db.update(_db.bankAccounts)
                ..where((a) => a.id.equals(existing.id.value)))
              .write(const db.BankAccountsCompanion(archivedAt: Value(null)));
          await _queueAccount(existing.id);
        });
        return existing.copyWithArchived(null);
      }
      return existing;
    }
    final now = DateTime.now();
    final account = OwnedAccount(
      id: uuidService.generateAccountId(),
      dealerId: dealerId,
      type: OwnedAccountType.cash,
      label: 'Cash in Hand',
      isSystemCash: true,
      createdAt: now,
    );
    await _db.transaction(() async {
      await _db
          .into(_db.bankAccounts)
          .insert(
            db.BankAccountsCompanion.insert(
              id: account.id.value,
              dealerId: dealerId,
              accountType: 'CASH',
              accountLabel: account.label,
              isSystemCash: const Value(true),
              createdAt: now,
            ),
          );
      await _queueAccount(account.id);
    });
    return account;
  }

  Future<OwnedAccount> createBankAccount({
    required String label,
    required String bankName,
    required String accountNumber,
    required String iban,
    String? branchName,
  }) async {
    final cleanLabel = label.trim();
    final cleanBank = bankName.trim();
    final cleanNumber = accountNumber.trim();
    final cleanIban = iban.replaceAll(' ', '').toUpperCase();
    if (cleanLabel.isEmpty ||
        cleanBank.isEmpty ||
        cleanNumber.isEmpty ||
        cleanIban.isEmpty) {
      throw const ValidationFailure(
        message:
            'Bank name, account label, account number, and IBAN are required.',
      );
    }
    if (!_isValidIban(cleanIban)) {
      throw const ValidationFailure(
        message: 'Enter a valid IBAN with country code, check digits, and account details.',
      );
    }
    final now = DateTime.now();
    final account = OwnedAccount(
      id: uuidService.generateAccountId(),
      dealerId: dealerId,
      type: OwnedAccountType.bank,
      label: cleanLabel,
      bankName: cleanBank,
      accountNumber: cleanNumber,
      iban: cleanIban,
      branchName: _optional(branchName),
      isSystemCash: false,
      createdAt: now,
    );
    await _db.transaction(() async {
      await _db
          .into(_db.bankAccounts)
          .insert(
            db.BankAccountsCompanion.insert(
              id: account.id.value,
              dealerId: dealerId,
              accountType: 'BANK',
              accountLabel: account.label,
              bankName: Value(account.bankName),
              accountNumber: Value(account.accountNumber),
              iban: Value(account.iban),
              branchName: Value(account.branchName),
              createdAt: now,
            ),
          );
      await _queueAccount(account.id);
    });
    return account;
  }

  Future<void> archiveAccount(AccountId id) async {
    final rows = await (_db.select(
      _db.bankAccounts,
    )..where((a) => a.id.equals(id.value) & a.dealerId.equals(dealerId))).get();
    if (rows.isEmpty) {
      throw const InvalidReferenceFailure(
        message: 'Owned account was not found.',
      );
    }
    if (rows.first.isSystemCash) {
      throw const ValidationFailure(
        message:
            'Cash in Hand is a required system account and cannot be archived.',
      );
    }
    await _db.transaction(() async {
      await (_db.update(_db.bankAccounts)..where((a) => a.id.equals(id.value)))
          .write(db.BankAccountsCompanion(archivedAt: Value(DateTime.now())));
      await _queueAccount(id);
    });
  }

  /// Checks if an owned bank account is referenced in payment vouchers or journal entries (CT-028).
  Future<bool> isAccountInUse(AccountId id) async {
    final vouchers = await (_db.select(
      _db.paymentVouchers,
    )..where((v) => v.accountId.equals(id.value))).get();
    if (vouchers.isNotEmpty) return true;

    final journalLines = await (_db.select(
      _db.journalLines,
    )..where((l) => l.accountId.equals(id.value))).get();
    return journalLines.isNotEmpty;
  }

  /// Deletes an unused bank account. Strictly blocks deletion if linked to posted vouchers or journals (CT-028).
  Future<void> deleteAccount(AccountId id) async {
    final rows = await (_db.select(
      _db.bankAccounts,
    )..where((a) => a.id.equals(id.value) & a.dealerId.equals(dealerId))).get();
    if (rows.isEmpty) {
      throw const InvalidReferenceFailure(
        message: 'Owned account was not found.',
      );
    }
    if (rows.first.isSystemCash) {
      throw const ValidationFailure(
        message: 'Cash in Hand is a system account and cannot be deleted.',
      );
    }
    if (await isAccountInUse(id)) {
      throw ValidationFailure(
        message:
            'Cannot delete account "${rows.first.accountLabel}" because it is linked to transactions. Archive it instead.',
      );
    }
    await _db.transaction(() async {
      await (_db.delete(
        _db.bankAccounts,
      )..where((a) => a.id.equals(id.value))).go();
      await _mutable.queue(
        dealerId: dealerId,
        type: 'BANK_ACCOUNT',
        id: id.value,
        record: const {},
        deleted: true,
      );
    });
  }

  bool _isValidIban(String value) {
    if (!RegExp(r'^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$').hasMatch(value)) {
      return false;
    }
    final rearranged = '${value.substring(4)}${value.substring(0, 4)}';
    var remainder = 0;
    for (final char in rearranged.split('')) {
      final digits = RegExp(r'[A-Z]').hasMatch(char)
          ? (char.codeUnitAt(0) - 55).toString()
          : char;
      for (final digit in digits.split('')) {
        remainder = (remainder * 10 + int.parse(digit)) % 97;
      }
    }
    return remainder == 1;
  }

  Future<void> _queueAccount(AccountId id) async {
    final row = await (_db.select(
      _db.bankAccounts,
    )..where((a) => a.id.equals(id.value))).getSingle();
    await _mutable.queue(
      dealerId: dealerId,
      type: 'BANK_ACCOUNT',
      id: id.value,
      record: row.toJson(),
    );
  }

  String? _optional(String? value) =>
      value?.trim().isEmpty ?? true ? null : value!.trim();

  OwnedAccount _map(db.BankAccount row) => OwnedAccount(
    id: AccountId(row.id),
    dealerId: row.dealerId,
    type: row.accountType == 'CASH'
        ? OwnedAccountType.cash
        : OwnedAccountType.bank,
    label: row.accountLabel,
    bankName: row.bankName,
    accountNumber: row.accountNumber,
    iban: row.iban,
    branchName: row.branchName,
    isSystemCash: row.isSystemCash,
    archivedAt: row.archivedAt,
    createdAt: row.createdAt,
  );
}

extension on OwnedAccount {
  OwnedAccount copyWithArchived(DateTime? value) => OwnedAccount(
    id: id,
    dealerId: dealerId,
    type: type,
    label: label,
    bankName: bankName,
    accountNumber: accountNumber,
    iban: iban,
    branchName: branchName,
    isSystemCash: isSystemCash,
    archivedAt: value,
    createdAt: createdAt,
  );
}
