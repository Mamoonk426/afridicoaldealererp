import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';

/// Draft representation of a transport freight voucher (CT-065).
///
/// Invariants:
/// - Attached to a specific committed coal deal (CT-060 / CT-065).
/// - Supports paid mode (owning bank/cash account) or on-account mode (transporter payee).
/// - Classifies expense as direct landed cost (capitalized if unsold, adjusts COGS if sold).
/// - No duplicate postings.
@immutable
class FreightPaymentDraft {
  const FreightPaymentDraft({
    required this.dealId,
    this.accountId,
    this.payeeId,
    required this.amount,
    required this.paymentDate,
    this.truckPlate,
    this.driverName,
    this.driverPhone,
    this.transporterName,
    this.biltyNumber,
    this.ratePerMt,
    this.weightMt,
    this.notes,
  });

  final DealId dealId;
  final AccountId? accountId;
  final PartyId? payeeId;
  final PkrAmount amount;
  final BusinessDate paymentDate;
  final String? truckPlate;
  final String? driverName;
  final String? driverPhone;
  final String? transporterName;
  final String? biltyNumber;
  final PkrAmount? ratePerMt;
  final WeightMt? weightMt;
  final String? notes;

  bool get isOnAccount => payeeId != null;

  void validate() {
    UuidIdentifier.validate(dealId.value, 'DealId');
    final hasAccount = accountId != null;
    final hasPayee = payeeId != null;
    if (hasAccount == hasPayee) {
      throw const ValidationFailure(
        message:
            'Specify either a paying account (paid) or a transporter payee (on-account), not both or neither.',
      );
    }
    if (accountId != null) {
      UuidIdentifier.validate(accountId!.value, 'AccountId');
    }
    if (payeeId != null) {
      UuidIdentifier.validate(payeeId!.value, 'PayeeId');
    }
    if (amount.paisa <= 0) {
      throw const ValidationFailure(
        message: 'Transport freight payment amount must be greater than zero.',
      );
    }
  }

  /// Builds a formatted audit string summarizing the transport, driver, and bilty details.
  String formatNotes() {
    final parts = <String>[];
    if (biltyNumber != null && biltyNumber!.trim().isNotEmpty) {
      parts.add('Bilty/LR #${biltyNumber!.trim()}');
    }
    if (truckPlate != null && truckPlate!.trim().isNotEmpty) {
      parts.add('Truck: ${truckPlate!.trim()}');
    }
    if (driverName != null && driverName!.trim().isNotEmpty) {
      final phone = driverPhone != null && driverPhone!.trim().isNotEmpty
          ? ' (${driverPhone!.trim()})'
          : '';
      parts.add('Driver: ${driverName!.trim()}$phone');
    }
    if (transporterName != null && transporterName!.trim().isNotEmpty) {
      parts.add('Transporter: ${transporterName!.trim()}');
    }
    if (ratePerMt != null && weightMt != null) {
      parts.add('Calc: ${ratePerMt!.format()}/MT x ${weightMt!.format()}');
    }
    if (notes != null && notes!.trim().isNotEmpty) {
      parts.add(notes!.trim());
    }
    return parts.join(' | ');
  }
}
