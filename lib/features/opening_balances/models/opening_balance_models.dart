import 'package:flutter/foundation.dart';

import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';
import '../../bank_cash/models/owned_account.dart';

/// Draft of an owned account starting balance at go-live (CT-054).
@immutable
class AccountOpeningBalanceDraft {
  const AccountOpeningBalanceDraft({
    required this.accountId,
    required this.accountLabel,
    required this.type,
    required this.balance,
  });

  final AccountId accountId;
  final String accountLabel;
  final OwnedAccountType type;
  final PkrAmount balance;
}

/// Draft of a supplier or customer signed net balance at go-live (CT-054).
///
/// Invariant (FN-01 / FN-02):
/// - Positive (+) = Customer receivable (party owes dealer money)
/// - Negative (-) = Supplier payable / advance (dealer owes party money)
@immutable
class PartyOpeningBalanceDraft {
  const PartyOpeningBalanceDraft({
    required this.partyId,
    required this.partyName,
    required this.isSupplier,
    required this.isCustomer,
    required this.signedNetBalance,
  });

  final PartyId partyId;
  final String partyName;
  final bool isSupplier;
  final bool isCustomer;
  final PkrAmount signedNetBalance;

  bool get isReceivable => signedNetBalance.paisa > 0;
  bool get isPayable => signedNetBalance.paisa < 0;
  bool get isZero => signedNetBalance.isZero;
}

/// Draft of a legacy unsold coal inventory lot at go-live (CT-054).
///
/// Invariant (FN-02 / DT-04):
/// - Represents unsold coal physically on hand or in transit at go-live date.
/// - Enters virtual inventory as a pending sale deal to enable subsequent sale finalization.
@immutable
class InventoryOpeningLotDraft {
  const InventoryOpeningLotDraft({
    required this.dealNumber,
    this.supplierPartyId,
    this.mineName,
    this.truckNumber,
    required this.weightMt,
    required this.ratePerMt,
    required this.costBasis,
  });

  final String dealNumber;
  final PartyId? supplierPartyId;
  final String? mineName;
  final String? truckNumber;
  final WeightMt weightMt;
  final RatePerMt ratePerMt;
  final PkrAmount costBasis;

  factory InventoryOpeningLotDraft.create({
    required String dealNumber,
    PartyId? supplierPartyId,
    String? mineName,
    String? truckNumber,
    required WeightMt weightMt,
    required RatePerMt ratePerMt,
  }) {
    final costBasis = PkrAmount.fromRupees(weightMt.inMt * ratePerMt.inRupees);
    return InventoryOpeningLotDraft(
      dealNumber: dealNumber,
      supplierPartyId: supplierPartyId,
      mineName: mineName,
      truckNumber: truckNumber,
      weightMt: weightMt,
      ratePerMt: ratePerMt,
      costBasis: costBasis,
    );
  }
}

/// The complete go-live opening balance migration setup payload (CT-054).
@immutable
class OpeningBalanceSetup {
  const OpeningBalanceSetup({
    required this.goLiveDate,
    this.accountBalances = const [],
    this.partyBalances = const [],
    this.inventoryLots = const [],
  });

  final BusinessDate goLiveDate;
  final List<AccountOpeningBalanceDraft> accountBalances;
  final List<PartyOpeningBalanceDraft> partyBalances;
  final List<InventoryOpeningLotDraft> inventoryLots;

  /// Total opening cash & bank funds.
  PkrAmount get totalAccountFunds {
    var sum = 0;
    for (final a in accountBalances) {
      if (!a.balance.isNegative) {
        sum += a.balance.paisa;
      }
    }
    return PkrAmount.fromPaisa(sum);
  }

  /// Total customer receivables (positive party balances).
  PkrAmount get totalReceivables {
    var sum = 0;
    for (final p in partyBalances) {
      if (p.signedNetBalance.paisa > 0) {
        sum += p.signedNetBalance.paisa;
      }
    }
    return PkrAmount.fromPaisa(sum);
  }

  /// Total supplier payables (negative party balances, absolute).
  PkrAmount get totalPayables {
    var sum = 0;
    for (final p in partyBalances) {
      if (p.signedNetBalance.paisa < 0) {
        sum += p.signedNetBalance.paisa.abs();
      }
    }
    return PkrAmount.fromPaisa(sum);
  }

  /// Total virtual inventory opening cost basis valuation.
  PkrAmount get totalInventoryValuation {
    var sum = 0;
    for (final lot in inventoryLots) {
      sum += lot.costBasis.paisa;
    }
    return PkrAmount.fromPaisa(sum);
  }

  /// Total opening assets = Owned Funds + Customer Receivables + Inventory Valuation.
  PkrAmount get totalAssets {
    return PkrAmount.fromPaisa(
      totalAccountFunds.paisa +
          totalReceivables.paisa +
          totalInventoryValuation.paisa,
    );
  }

  /// Total opening liabilities = Supplier Payables.
  PkrAmount get totalLiabilities => totalPayables;

  /// Net Owner Opening Equity = Assets - Liabilities.
  PkrAmount get netOpeningEquity {
    return PkrAmount.fromPaisa(totalAssets.paisa - totalLiabilities.paisa);
  }

  void validate() {
    for (final acc in accountBalances) {
      if (acc.balance.isNegative) {
        throw ArgumentError(
          'Account opening balance for "${acc.accountLabel}" cannot be negative.',
        );
      }
    }

    for (final lot in inventoryLots) {
      if (!lot.weightMt.isPositive) {
        throw ArgumentError(
          'Opening inventory lot "${lot.dealNumber}" weight must be positive.',
        );
      }
      if (lot.ratePerMt.paisaPerMt <= 0) {
        throw ArgumentError(
          'Opening inventory lot "${lot.dealNumber}" rate must be positive.',
        );
      }
    }
  }
}

/// Summary returned after successfully executing go-live opening balance migration (CT-054).
@immutable
class OpeningBalanceSummary {
  const OpeningBalanceSummary({
    required this.goLiveDate,
    required this.accountsCount,
    required this.totalAccountFunds,
    required this.partiesCount,
    required this.totalReceivables,
    required this.totalPayables,
    required this.inventoryLotsCount,
    required this.totalInventoryValuation,
    required this.netOpeningEquity,
  });

  final BusinessDate goLiveDate;
  final int accountsCount;
  final PkrAmount totalAccountFunds;
  final int partiesCount;
  final PkrAmount totalReceivables;
  final PkrAmount totalPayables;
  final int inventoryLotsCount;
  final PkrAmount totalInventoryValuation;
  final PkrAmount netOpeningEquity;
}

/// Type of entity subject to an opening-balance adjustment (CT-055).
enum OpeningAdjustmentTargetType {
  party('Party (Customer / Supplier)'),
  account('Bank / Cash Account');

  const OpeningAdjustmentTargetType(this.displayName);
  final String displayName;
}

/// Draft of a post-setup opening balance adjustment voucher (CT-055 / FN-03).
///
/// Invariants:
/// - Original opening voucher is immutable and never edited directly.
/// - Posts a delta journal entry linking reason, actor, and original reference.
/// - Closed-period corrections post in the current open period.
@immutable
class OpeningBalanceAdjustmentDraft {
  const OpeningBalanceAdjustmentDraft({
    required this.targetType,
    this.partyId,
    this.accountId,
    required this.targetLabel,
    required this.currentBalance,
    required this.adjustedBalance,
    required this.adjustmentDate,
    required this.reason,
    this.actor,
    this.deviceId,
  });

  final OpeningAdjustmentTargetType targetType;
  final PartyId? partyId;
  final AccountId? accountId;
  final String targetLabel;
  final PkrAmount currentBalance;
  final PkrAmount adjustedBalance;
  final BusinessDate adjustmentDate;
  final String reason;
  final String? actor;
  final String? deviceId;

  /// The net change: `adjustedBalance - currentBalance`.
  PkrAmount get difference =>
      PkrAmount.fromPaisa(adjustedBalance.paisa - currentBalance.paisa);

  void validate() {
    if (reason.trim().isEmpty) {
      throw ArgumentError(
        'Adjustment reason is mandatory for auditable opening balance corrections.',
      );
    }
    if (targetType == OpeningAdjustmentTargetType.party && partyId == null) {
      throw ArgumentError('PartyId is required for party opening adjustments.');
    }
    if (targetType == OpeningAdjustmentTargetType.account &&
        accountId == null) {
      throw ArgumentError(
        'AccountId is required for account opening adjustments.',
      );
    }
    if (difference.isZero) {
      throw ArgumentError(
        'Adjusted balance must differ from the current balance.',
      );
    }
  }
}

/// Confirmed opening balance adjustment record (CT-055).
@immutable
class OpeningBalanceAdjustment {
  const OpeningBalanceAdjustment({
    required this.id,
    required this.operationId,
    required this.targetType,
    this.partyId,
    this.accountId,
    required this.targetLabel,
    required this.difference,
    required this.adjustmentDate,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final OperationId operationId;
  final OpeningAdjustmentTargetType targetType;
  final PartyId? partyId;
  final AccountId? accountId;
  final String targetLabel;
  final PkrAmount difference;
  final BusinessDate adjustmentDate;
  final String reason;
  final DateTime createdAt;
}
