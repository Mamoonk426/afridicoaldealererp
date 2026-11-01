import 'package:drift/drift.dart';

import '../../../core/accounting/journal_draft.dart';
import '../../../core/accounting/period_management_service.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/unit_of_work.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/types/business_date.dart';
import '../../deals/models/deal_status.dart';
import '../models/opening_balance_models.dart';

/// Domain service for executing the one-time Go-Live Opening-Balance Migration Wizard (CT-054).
///
/// Invariants (FN-02, DT-04, AC-18):
/// - Sets the immutable global `go_live_date` cut-off.
/// - Posts balanced double-entry opening vouchers for owned accounts, parties, and legacy inventory.
/// - Total opening assets = total opening liabilities + net opening equity.
/// - Once established, subsequent standard business transactions dated before `go_live_date` are strictly blocked.
/// - Pre-cutoff double posts are completely prohibited.
class OpeningBalanceService {
  OpeningBalanceService({
    required AppDatabase db,
    UnitOfWork? unitOfWork,
    UuidService? uuidService,
    PeriodManagementService? periodService,
    String? dealerId,
  }) : _uuidService = uuidService ?? const UuidService(),
       _unitOfWork = unitOfWork ?? UnitOfWork(db: db, uuidService: uuidService),
       _periodService = periodService ?? PeriodManagementService(db),
       _dealerId = dealerId ?? '00000000-0000-0000-0000-000000000001';

  final UnitOfWork _unitOfWork;
  final UuidService _uuidService;
  final PeriodManagementService _periodService;
  final String _dealerId;

  /// Checks whether go-live opening balances have already been configured.
  Future<bool> isGoLiveConfigured() async {
    final date = await _periodService.getGoLiveDate();
    return date != null;
  }

  /// Retrieves the established go-live cut-off date, if any.
  Future<BusinessDate?> getGoLiveDate() async {
    return _periodService.getGoLiveDate();
  }

  /// Executes the atomic opening balance setup and locks in the go-live cut-off.
  Future<OpeningBalanceSummary> postOpeningBalances(
    OpeningBalanceSetup setup,
  ) async {
    // 1. Invariant check: Cannot re-run go-live wizard if already established
    final existingDate = await _periodService.getGoLiveDate();
    if (existingDate != null) {
      throw ValidationFailure(
        message:
            'Go-live opening balances have already been established on ${existingDate.formatIso()}. '
            'Corrections must be recorded via Opening-Balance Adjustment Vouchers (CT-055).',
      );
    }

    // 2. Validate input domain constraints
    setup.validate();

    // 3. Set the global go-live date
    await _periodService.setGoLiveDate(setup.goLiveDate);

    var accountsCount = 0;
    var partiesCount = 0;
    var inventoryLotsCount = 0;

    // 4. Post Owned Account Opening Vouchers
    for (final acc in setup.accountBalances) {
      if (acc.balance.paisa <= 0) continue;

      final opId = _uuidService.generateOperationId();
      final journal = JournalEntryDraft(
        memo: 'Opening balance: ${acc.accountLabel}',
        lines: [
          JournalLineDraft.debit(
            accountId: acc.accountId,
            accountType: AccountType.asset,
            amount: acc.balance,
            memo: 'Starting funds in ${acc.accountLabel}',
          ),
          JournalLineDraft.credit(
            accountType: AccountType.equity,
            amount: acc.balance,
            memo: 'Owner opening equity (${acc.accountLabel})',
          ),
        ],
      );

      await _unitOfWork.executeCommand(
        operationId: opId,
        aggregateType: 'account',
        aggregateId: acc.accountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: setup.goLiveDate,
        journalEntry: journal,
        payload: {
          'account_id': acc.accountId.value,
          'account_label': acc.accountLabel,
          'amount_paisa': acc.balance.paisa,
          'go_live_date': setup.goLiveDate.formatIso(),
        },
        action: (_) async {},
      );

      accountsCount++;
    }

    // 5. Post Party Signed Opening Balances
    for (final p in setup.partyBalances) {
      if (p.signedNetBalance.isZero) continue;

      final opId = _uuidService.generateOperationId();
      final isReceivable = p.signedNetBalance.paisa > 0;
      final amount = isReceivable
          ? p.signedNetBalance
          : p.signedNetBalance.abs();

      final JournalEntryDraft journal;
      if (isReceivable) {
        // Customer owes dealer money (Receivable Asset)
        journal = JournalEntryDraft(
          memo: 'Opening balance: ${p.partyName} (Receivable)',
          lines: [
            JournalLineDraft.debit(
              partyId: p.partyId,
              accountType: AccountType.asset,
              amount: amount,
              memo: 'Opening customer receivable: ${p.partyName}',
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: amount,
              memo: 'Owner opening equity (${p.partyName})',
            ),
          ],
        );
      } else {
        // Dealer owes supplier money (Supplier Payable Liability)
        journal = JournalEntryDraft(
          memo: 'Opening balance: ${p.partyName} (Payable)',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.equity,
              amount: amount,
              memo: 'Owner opening equity debit (${p.partyName})',
            ),
            JournalLineDraft.credit(
              partyId: p.partyId,
              accountType: AccountType.liability,
              amount: amount,
              memo: 'Opening supplier payable: ${p.partyName}',
            ),
          ],
        );
      }

      await _unitOfWork.executeCommand(
        operationId: opId,
        aggregateType: 'party',
        aggregateId: p.partyId.value,
        eventType: 'OPENING_BALANCE_PARTY',
        accountingDate: setup.goLiveDate,
        journalEntry: journal,
        payload: {
          'party_id': p.partyId.value,
          'party_name': p.partyName,
          'signed_net_paisa': p.signedNetBalance.paisa,
          'is_receivable': isReceivable,
          'go_live_date': setup.goLiveDate.formatIso(),
        },
        action: (_) async {},
      );

      partiesCount++;
    }

    // 6. Post Legacy Virtual Coal Inventory Lots
    var lotSequence = 1;
    for (final lot in setup.inventoryLots) {
      final opId = _uuidService.generateOperationId();
      final dealId = _uuidService.generateDealId();
      final purchaseId = _uuidService.generatePurchaseId();
      final lotId = _uuidService.generate();
      final now = DateTime.now();

      final journal = JournalEntryDraft(
        memo: 'Opening inventory lot: ${lot.dealNumber}',
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.asset,
            amount: lot.costBasis,
            memo:
                'Virtual inventory lot: ${lot.dealNumber} (${lot.weightMt.format()})',
          ),
          JournalLineDraft.credit(
            accountType: AccountType.equity,
            amount: lot.costBasis,
            memo: 'Owner opening equity from coal stock (${lot.dealNumber})',
          ),
        ],
      );

      await _unitOfWork.executeCommand(
        operationId: opId,
        aggregateType: 'deal',
        aggregateId: dealId.value,
        eventType: 'OPENING_BALANCE_INVENTORY',
        accountingDate: setup.goLiveDate,
        journalEntry: journal,
        payload: {
          'deal_id': dealId.value,
          'deal_number': lot.dealNumber,
          'purchase_id': purchaseId.value,
          'inventory_lot_id': lotId,
          'supplier_party_id': lot.supplierPartyId?.value ?? _dealerId,
          'weight_kg': lot.weightMt.inKg,
          'rate_paisa_per_mt': lot.ratePerMt.paisaPerMt,
          'cost_basis_paisa': lot.costBasis.paisa,
          'mine_name': lot.mineName,
          'go_live_date': setup.goLiveDate.formatIso(),
        },
        action: (ctx) async {
          // Create Deal row in pending_sale state so it can be sold in the future
          await ctx.db
              .into(ctx.db.deals)
              .insert(
                DealsCompanion.insert(
                  id: dealId.value,
                  dealerId: _dealerId,
                  dealNumber: lot.dealNumber,
                  devicePrefix: 'MIG',
                  localSequence: lotSequence++,
                  status: DealStatus.pendingSale.name,
                  createdAt: now,
                  updatedAt: now,
                ),
              );

          // Create Purchase row
          await ctx.db
              .into(ctx.db.purchases)
              .insert(
                PurchasesCompanion.insert(
                  id: purchaseId.value,
                  dealId: dealId.value,
                  supplierPartyId: lot.supplierPartyId?.value ?? _dealerId,
                  purchaseDate: setup.goLiveDate.formatIso(),
                  purchasedWeightKg: lot.weightMt.inKg,
                  ratePaisaPerMt: lot.ratePerMt.paisaPerMt,
                  totalAmountPaisa: lot.costBasis.paisa,
                  mineName: Value(lot.mineName),
                  status: 'posted',
                  createdAt: now,
                ),
              );

          // Create Virtual Inventory Lot
          await ctx.db
              .into(ctx.db.virtualInventoryLots)
              .insert(
                VirtualInventoryLotsCompanion.insert(
                  id: lotId,
                  dealId: dealId.value,
                  weightKg: lot.weightMt.inKg,
                  costBasisPaisa: lot.costBasis.paisa,
                  isReleased: const Value(false),
                  createdAt: now,
                ),
              );
        },
      );

      inventoryLotsCount++;
    }

    return OpeningBalanceSummary(
      goLiveDate: setup.goLiveDate,
      accountsCount: accountsCount,
      totalAccountFunds: setup.totalAccountFunds,
      partiesCount: partiesCount,
      totalReceivables: setup.totalReceivables,
      totalPayables: setup.totalPayables,
      inventoryLotsCount: inventoryLotsCount,
      totalInventoryValuation: setup.totalInventoryValuation,
      netOpeningEquity: setup.netOpeningEquity,
    );
  }

  /// Posts an auditable opening balance adjustment voucher without modifying the original opening entry (CT-055 / FN-03).
  ///
  /// Invariants:
  /// - Go-live opening balances must already be established.
  /// - Original opening voucher remains completely unchanged.
  /// - Balanced double-entry delta journal is posted:
  ///   - If Party difference > 0 (more receivable / less payable):
  ///       Dr. Party Leg (Asset), Cr. Owner Equity (Equity)
  ///   - If Party difference < 0 (less receivable / more payable):
  ///       Dr. Owner Equity (Equity), Cr. Party Leg (Liability)
  ///   - If Account difference > 0 (more funds):
  ///       Dr. Account (Asset), Cr. Owner Equity (Equity)
  ///   - If Account difference < 0 (less funds):
  ///       Dr. Owner Equity (Equity), Cr. Account (Asset)
  /// - Enforces period policy (closed month adjustments post in current open period).
  /// - Mandatory reason, actor, and device ID recorded in payload.
  Future<OpeningBalanceAdjustment> postOpeningAdjustment({
    required OpeningBalanceAdjustmentDraft draft,
    OperationId? operationId,
  }) async {
    final goLive = await getGoLiveDate();
    if (goLive == null) {
      throw const ValidationFailure(
        message: 'Cannot adjust opening balances. Go-live opening balances have not been established yet.',
      );
    }

    draft.validate();

    final opId = operationId ?? _uuidService.generateOperationId();
    final adjustmentId = _uuidService.generate();
    final diff = draft.difference;
    final absDiff = diff.abs();

    final JournalEntryDraft journal;
    final String aggregateType;
    final String aggregateId;

    if (draft.targetType == OpeningAdjustmentTargetType.party) {
      aggregateType = 'party';
      aggregateId = draft.partyId!.value;

      if (diff.paisa > 0) {
        // Increases receivable / reduces payable
        journal = JournalEntryDraft(
          memo: 'Opening adjustment for ${draft.targetLabel}: ${draft.reason}',
          lines: [
            JournalLineDraft.debit(
              partyId: draft.partyId,
              accountType: AccountType.asset,
              amount: absDiff,
              memo: 'Adjustment to opening balance (+)',
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: absDiff,
              memo: 'Owner opening equity adjustment',
            ),
          ],
        );
      } else {
        // Reduces receivable / increases payable
        journal = JournalEntryDraft(
          memo: 'Opening adjustment for ${draft.targetLabel}: ${draft.reason}',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.equity,
              amount: absDiff,
              memo: 'Owner opening equity adjustment',
            ),
            JournalLineDraft.credit(
              partyId: draft.partyId,
              accountType: AccountType.liability,
              amount: absDiff,
              memo: 'Adjustment to opening balance (-)',
            ),
          ],
        );
      }
    } else {
      aggregateType = 'account';
      aggregateId = draft.accountId!.value;

      if (diff.paisa > 0) {
        // Increases account funds
        journal = JournalEntryDraft(
          memo: 'Opening adjustment for ${draft.targetLabel}: ${draft.reason}',
          lines: [
            JournalLineDraft.debit(
              accountId: draft.accountId,
              accountType: AccountType.asset,
              amount: absDiff,
              memo: 'Starting funds upward adjustment',
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: absDiff,
              memo: 'Owner opening equity adjustment',
            ),
          ],
        );
      } else {
        // Decreases account funds
        journal = JournalEntryDraft(
          memo: 'Opening adjustment for ${draft.targetLabel}: ${draft.reason}',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.equity,
              amount: absDiff,
              memo: 'Owner opening equity downward adjustment',
            ),
            JournalLineDraft.credit(
              accountId: draft.accountId,
              accountType: AccountType.asset,
              amount: absDiff,
              memo: 'Starting funds downward adjustment',
            ),
          ],
        );
      }
    }

    await _unitOfWork.executeCommand(
      operationId: opId,
      aggregateType: aggregateType,
      aggregateId: aggregateId,
      eventType: 'OPENING_BALANCE_ADJUSTMENT',
      accountingDate: draft.adjustmentDate,
      journalEntry: journal,
      payload: {
        'adjustment_id': adjustmentId,
        'target_type': draft.targetType.name,
        'party_id': draft.partyId?.value,
        'account_id': draft.accountId?.value,
        'target_label': draft.targetLabel,
        'previous_balance_paisa': draft.currentBalance.paisa,
        'adjusted_balance_paisa': draft.adjustedBalance.paisa,
        'difference_paisa': diff.paisa,
        'reason': draft.reason,
        'actor': draft.actor ?? _dealerId,
        'device_id': draft.deviceId,
        'adjustment_date': draft.adjustmentDate.formatIso(),
      },
      action: (_) async {},
    );

    return OpeningBalanceAdjustment(
      id: adjustmentId,
      operationId: opId,
      targetType: draft.targetType,
      partyId: draft.partyId,
      accountId: draft.accountId,
      targetLabel: draft.targetLabel,
      difference: diff,
      adjustmentDate: draft.adjustmentDate,
      reason: draft.reason,
      createdAt: DateTime.now(),
    );
  }
}
