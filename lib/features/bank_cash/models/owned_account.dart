import '../../../core/identity/identifiers.dart';

enum OwnedAccountType { cash, bank }

class OwnedAccount {
  const OwnedAccount({
    required this.id,
    required this.dealerId,
    required this.type,
    required this.label,
    required this.isSystemCash,
    required this.createdAt,
    this.bankName,
    this.accountNumber,
    this.iban,
    this.branchName,
    this.archivedAt,
  });

  final AccountId id;
  final String dealerId;
  final OwnedAccountType type;
  final String label;
  final String? bankName;
  final String? accountNumber;
  final String? iban;
  final String? branchName;
  final bool isSystemCash;
  final DateTime? archivedAt;
  final DateTime createdAt;

  bool get isArchived => archivedAt != null;
}
