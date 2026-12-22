import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../../../core/widgets/erp_components.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../expenses/models/expense_category.dart';
import '../../expenses/models/expense_line_draft.dart';
import '../../expenses/models/expense_voucher_draft.dart';
import '../../expenses/models/freight_payment_draft.dart';
import '../../parties/providers/party_providers.dart';
import '../../payments/models/make_payment_draft.dart';
import '../../payments/models/receive_payment_draft.dart';
import '../../payments/models/internal_transfer_draft.dart';
import '../../purchases/providers/purchase_providers.dart';
import '../../sales/providers/sale_providers.dart';
import '../../trucks_drivers/providers/truck_driver_providers.dart';
import '../providers/correction_providers.dart';

enum CorrectionWizardMode { reverseAndReplace, reverseOnly }

String _rupeeInput(PkrAmount amount) =>
    (amount.paisa / 100.0).toStringAsFixed(2);

class _EditableExpenseLine {
  _EditableExpenseLine({
    required this.category,
    required PkrAmount amount,
    String? notes,
  }) : amountController = TextEditingController(text: _rupeeInput(amount)),
       notesController = TextEditingController(text: notes ?? '');

  ExpenseCategory category;
  final TextEditingController amountController;
  final TextEditingController notesController;

  void dispose() {
    amountController.dispose();
    notesController.dispose();
  }
}

/// Full correction workflow for a posted purchase or sale.
///
/// The posted original remains immutable. Confirming posts a linked reversal
/// and, in replace mode, posts a corrected replacement transaction through the
/// atomic [TransactionCorrectionService].
class TransactionCorrectionWizard extends ConsumerStatefulWidget {
  const TransactionCorrectionWizard({
    super.key,
    required this.originalOperationId,
  });

  final String originalOperationId;

  static Future<TransactionCorrectionResult?> open(
    BuildContext context, {
    required String originalOperationId,
  }) {
    return Navigator.of(context).push<TransactionCorrectionResult>(
      MaterialPageRoute(
        builder: (_) => TransactionCorrectionWizard(
          originalOperationId: originalOperationId,
        ),
      ),
    );
  }

  @override
  ConsumerState<TransactionCorrectionWizard> createState() =>
      _TransactionCorrectionWizardState();
}

class _TransactionCorrectionWizardState
    extends ConsumerState<TransactionCorrectionWizard> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _rateController = TextEditingController();
  final _mineController = TextEditingController();
  final _reasonController = TextEditingController();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _biltyController = TextEditingController();
  final _truckPlateController = TextEditingController();
  final _driverNameController = TextEditingController();
  final _driverPhoneController = TextEditingController();
  final _transporterController = TextEditingController();
  final _freightRateController = TextEditingController();
  final _freightWeightController = TextEditingController();

  CorrectionSource? _source;
  bool _loading = true;
  String? _loadError;
  String? _submitError;

  String? _partyId;
  String? _truckId;
  String? _driverId;
  String? _accountId;
  String? _destinationAccountId;
  String? _payeeId;
  DealId? _dealId;
  bool _isOnAccount = false;
  final List<_EditableExpenseLine> _expenseLines = [];
  BusinessDate _transactionDate = BusinessDate.today();
  BusinessDate _postingDate = BusinessDate.today();
  CorrectionWizardMode _mode = CorrectionWizardMode.reverseAndReplace;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _weightController.addListener(_onFieldChanged);
    _rateController.addListener(_onFieldChanged);
    _mineController.addListener(_onFieldChanged);
    _loadSource();
  }

  @override
  void dispose() {
    _weightController.removeListener(_onFieldChanged);
    _rateController.removeListener(_onFieldChanged);
    _mineController.removeListener(_onFieldChanged);
    _weightController.dispose();
    _rateController.dispose();
    _mineController.dispose();
    _reasonController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    _descriptionController.dispose();
    _biltyController.dispose();
    _truckPlateController.dispose();
    _driverNameController.dispose();
    _driverPhoneController.dispose();
    _transporterController.dispose();
    _freightRateController.dispose();
    _freightWeightController.dispose();
    for (final line in _expenseLines) {
      line.dispose();
    }
    super.dispose();
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  void _setExpenseLines(List<ExpenseLineDraft> lines) {
    for (final line in _expenseLines) {
      line.dispose();
    }
    _expenseLines
      ..clear()
      ..addAll(
        lines.map(
          (line) => _EditableExpenseLine(
            category: line.category,
            amount: line.amount,
            notes: line.notes,
          ),
        ),
      );
  }

  Future<void> _loadSource() async {
    try {
      final service = ref.read(transactionCorrectionServiceProvider);
      final source = await service.loadCorrectionSourceForOperation(
        widget.originalOperationId,
      );
      if (!mounted) return;
      if (source == null) {
        setState(() {
          _loading = false;
          _loadError = 'This correction form supports posted purchases, sales, internal transfers, receipts, payments, direct/freight expenses, and general expenses.';
        });
        return;
      }
      setState(() {
        _source = source;
        _loading = false;
        _loadError = null;
        if (source is PurchaseCorrectionSource) {
          _partyId = source.supplierPartyId.value;
          _truckId = source.truckId?.value;
          _driverId = source.driverId?.value;
          _transactionDate = source.purchaseDate;
          _weightController.text = source.purchasedWeight.inMt.toString();
          _rateController.text = (source.ratePaisaPerMt / 100.0)
              .toStringAsFixed(2);
          _mineController.text = source.mineName ?? '';
        } else if (source is SaleCorrectionSource) {
          _partyId = source.customerPartyId.value;
          _transactionDate = source.saleDate;
          _weightController.text = source.soldWeight.inMt.toString();
          _rateController.text = (source.ratePaisaPerMt / 100.0)
              .toStringAsFixed(2);
          _mineController.text = source.mineNo ?? '';
        } else if (source is InternalTransferCorrectionSource) {
          _accountId = source.sourceAccountId.value;
          _destinationAccountId = source.destinationAccountId.value;
          _transactionDate = source.transferDate;
          _amountController.text = _rupeeInput(source.amount);
          _notesController.text = source.notes ?? '';
        } else if (source is CustomerReceiptCorrectionSource) {
          _accountId = source.accountId.value;
          _partyId = source.partyId.value;
          _dealId = source.dealId;
          _transactionDate = source.paymentDate;
          _amountController.text = _rupeeInput(source.amount);
          _notesController.text = source.notes ?? '';
        } else if (source is SupplierPaymentCorrectionSource) {
          _accountId = source.accountId.value;
          _partyId = source.partyId.value;
          _dealId = source.dealId;
          _transactionDate = source.paymentDate;
          _amountController.text = _rupeeInput(source.amount);
          _notesController.text = source.notes ?? '';
        } else if (source is DirectExpenseCorrectionSource) {
          _dealId = source.dealId;
          _isOnAccount = source.payeeId != null;
          _accountId = source.accountId?.value;
          _payeeId = source.payeeId?.value;
          _transactionDate = source.expenseDate;
          _descriptionController.text = source.description ?? '';
          _setExpenseLines(source.lines);
        } else if (source is FreightExpenseCorrectionSource) {
          _dealId = source.dealId;
          _isOnAccount = source.payeeId != null;
          _accountId = source.accountId?.value;
          _payeeId = source.payeeId?.value;
          _transactionDate = source.paymentDate;
          _amountController.text = _rupeeInput(source.amount);
          _notesController.text = source.notes ?? '';
          _biltyController.text = source.biltyNumber ?? '';
          _truckPlateController.text = source.truckPlate ?? '';
          _driverNameController.text = source.driverName ?? '';
          _driverPhoneController.text = source.driverPhone ?? '';
          _transporterController.text = source.transporterName ?? '';
          if (source.ratePerMt != null) {
            _freightRateController.text = _rupeeInput(source.ratePerMt!);
          }
          if (source.weightMt != null) {
            _freightWeightController.text = source.weightMt!.inMt.toString();
          }
        } else if (source is GeneralExpenseCorrectionSource) {
          _isOnAccount = false;
          _accountId = source.accountId.value;
          _transactionDate = source.expenseDate;
          _descriptionController.text = source.description ?? '';
          _setExpenseLines(source.lines);
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error is AppFailure ? error.message : error.toString();
      });
    }
  }

  bool get _isPurchase => _source is PurchaseCorrectionSource;

  String get _title {
    if (_source is PurchaseCorrectionSource) return 'Correct Purchase';
    if (_source is SaleCorrectionSource) return 'Correct Sale';
    if (_source is InternalTransferCorrectionSource) {
      return 'Correct Internal Transfer';
    }
    if (_source is CustomerReceiptCorrectionSource) {
      return 'Correct Customer Receipt';
    }
    if (_source is SupplierPaymentCorrectionSource) {
      return 'Correct Supplier Payment';
    }
    if (_source is DirectExpenseCorrectionSource) {
      return 'Correct Direct Expense';
    }
    if (_source is FreightExpenseCorrectionSource) {
      return 'Correct Freight Expense';
    }
    if (_source is GeneralExpenseCorrectionSource) {
      return 'Correct General Expense';
    }
    return 'Correct Transaction';
  }

  String get _transactionLabel {
    final source = _source;
    if (source is PurchaseCorrectionSource) return 'purchase';
    if (source is SaleCorrectionSource) return 'sale';
    if (source is InternalTransferCorrectionSource) return 'internal transfer';
    if (source is CustomerReceiptCorrectionSource) return 'customer receipt';
    if (source is SupplierPaymentCorrectionSource) return 'supplier payment';
    if (source is DirectExpenseCorrectionSource) return 'direct expense';
    if (source is FreightExpenseCorrectionSource) return 'freight expense';
    if (source is GeneralExpenseCorrectionSource) return 'general expense';
    return 'transaction';
  }

  String get _dateFieldLabel {
    final source = _source;
    if (source is PurchaseCorrectionSource) return 'Purchase date *';
    if (source is SaleCorrectionSource) return 'Sale date *';
    if (source is InternalTransferCorrectionSource ||
        source is CustomerReceiptCorrectionSource ||
        source is SupplierPaymentCorrectionSource) {
      return 'Payment date *';
    }
    if (source is FreightExpenseCorrectionSource) return 'Payment date *';
    return 'Expense date *';
  }

  PkrAmount? _parsePositiveAmount(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final parsed = PkrAmount.tryParse(text);
    if (parsed == null || !parsed.isPositive) return null;
    return parsed;
  }

  WeightMt? _parsePositiveWeight(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final parsed = WeightMt.tryParse(text);
    if (parsed == null || !parsed.isPositive) return null;
    return parsed;
  }

  String? _optionalText(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  String? _validatePositiveAmount(String? value) {
    if (_parsePositiveAmount(value) == null) {
      return 'Enter an amount greater than zero';
    }
    return null;
  }

  String? _validateOptionalPositiveAmount(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    if (_parsePositiveAmount(value) == null) {
      return 'Enter an amount greater than zero';
    }
    return null;
  }

  String? _validateOptionalPositiveWeight(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    if (_parsePositiveWeight(value) == null) {
      return 'Enter a weight greater than zero';
    }
    return null;
  }

  String? _validateRequiredSelection(String? value, String message) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  Future<void> _pickTransactionDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _transactionDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(
        () => _transactionDate = BusinessDate(
          picked.year,
          picked.month,
          picked.day,
        ),
      );
    }
  }

  Future<void> _pickPostingDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _postingDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(
        () =>
            _postingDate = BusinessDate(picked.year, picked.month, picked.day),
      );
    }
  }

  String? _validateWeight(String? value) {
    if (!_isPurchase) {
      try {
        ref.read(saleCalculationServiceProvider).validateSoldWeight(value);
        return null;
      } on ValidationFailure catch (e) {
        return e.message;
      } catch (_) {
        return 'Enter a valid weight';
      }
    }
    try {
      ref.read(purchaseCalculationServiceProvider).validateWeight(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Enter a valid weight';
    }
  }

  String? _validateRate(String? value) {
    if (!_isPurchase) {
      try {
        ref.read(saleCalculationServiceProvider).validateSaleRate(value);
        return null;
      } on ValidationFailure catch (e) {
        return e.message;
      } catch (_) {
        return 'Enter a valid rate';
      }
    }
    try {
      ref.read(purchaseCalculationServiceProvider).validateRate(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Enter a valid rate';
    }
  }

  String? _validateMine(String? value) {
    if (_isPurchase) return null;
    try {
      ref.read(saleCalculationServiceProvider).validateMineNo(value);
      return null;
    } on ValidationFailure catch (e) {
      return e.message;
    }
  }

  String? _validateReason(String? value) {
    if ((value ?? '').trim().length < 5) {
      return 'Enter at least 5 characters explaining the correction.';
    }
    return null;
  }

  String? _validateParty(String? value) {
    if (value == null || value.trim().isEmpty) {
      return _isPurchase
          ? 'Please select a supplier'
          : 'Please select a customer';
    }
    return null;
  }

  WeightMt? get _enteredWeight =>
      WeightMt.tryParse(_weightController.text.trim());

  PkrAmount? get _expenseLinesTotal {
    var totalPaisa = 0;
    for (final line in _expenseLines) {
      final amount = _parsePositiveAmount(line.amountController.text);
      if (amount == null) return null;
      totalPaisa += amount.paisa;
    }
    return totalPaisa > 0 ? PkrAmount.fromPaisa(totalPaisa) : null;
  }

  PkrAmount? get _replacementTotal {
    final source = _source;
    if (source is PurchaseCorrectionSource || source is SaleCorrectionSource) {
      final weight = _enteredWeight;
      if (weight == null || !weight.isPositive) return null;
      final rateRupees = double.tryParse(_rateController.text.trim());
      if (rateRupees == null || rateRupees <= 0) return null;
      final ratePaisa = (rateRupees * 100).round();
      final totalPaisa = (weight.inKg * ratePaisa / 1000).round();
      return PkrAmount.fromPaisa(totalPaisa);
    }
    if (source is InternalTransferCorrectionSource ||
        source is CustomerReceiptCorrectionSource ||
        source is SupplierPaymentCorrectionSource ||
        source is FreightExpenseCorrectionSource) {
      return _parsePositiveAmount(_amountController.text);
    }
    if (source is DirectExpenseCorrectionSource ||
        source is GeneralExpenseCorrectionSource) {
      return _expenseLinesTotal;
    }
    return null;
  }

  ExpenseVoucherDraft? _buildExpenseDraft({
    required bool allowOnAccount,
    required DealId? dealId,
  }) {
    final onAccount = allowOnAccount && _isOnAccount;
    final accountId = onAccount ? null : _accountId;
    final payeeId = onAccount ? _payeeId : null;
    if (onAccount && (payeeId == null || payeeId.isEmpty)) return null;
    if (!onAccount && (accountId == null || accountId.isEmpty)) return null;
    if (_expenseLines.isEmpty) return null;
    final lines = <ExpenseLineDraft>[];
    for (final line in _expenseLines) {
      final amount = _parsePositiveAmount(line.amountController.text);
      if (amount == null) return null;
      lines.add(
        ExpenseLineDraft(
          category: line.category,
          amount: amount,
          dealId: dealId,
          notes: _optionalText(line.notesController),
        ),
      );
    }
    return ExpenseVoucherDraft(
      accountId: accountId == null ? null : AccountId(accountId),
      payeeId: payeeId == null ? null : PartyId(payeeId),
      expenseDate: _transactionDate,
      description: _optionalText(_descriptionController),
      lines: lines,
    );
  }

  CorrectionReplacement? _buildReplacement() {
    final source = _source;
    if (source == null || _mode == CorrectionWizardMode.reverseOnly) {
      return null;
    }
    if (source is InternalTransferCorrectionSource) {
      final sourceAccountId = _accountId;
      final destinationAccountId = _destinationAccountId;
      final amount = _parsePositiveAmount(_amountController.text);
      if (sourceAccountId == null ||
          destinationAccountId == null ||
          amount == null) {
        return null;
      }
      return InternalTransferReplacement(
        InternalTransferDraft(
          sourceAccountId: AccountId(sourceAccountId),
          destinationAccountId: AccountId(destinationAccountId),
          amount: amount,
          transferDate: _transactionDate,
          notes: _optionalText(_notesController),
        ),
      );
    }
    if (source is CustomerReceiptCorrectionSource) {
      final accountId = _accountId;
      final partyId = _partyId;
      final amount = _parsePositiveAmount(_amountController.text);
      if (accountId == null || partyId == null || amount == null) return null;
      return ReceivePaymentReplacement(
        ReceivePaymentDraft(
          accountId: AccountId(accountId),
          partyId: PartyId(partyId),
          dealId: _dealId,
          amount: amount,
          paymentDate: _transactionDate,
          notes: _optionalText(_notesController),
        ),
      );
    }
    if (source is SupplierPaymentCorrectionSource) {
      final accountId = _accountId;
      final partyId = _partyId;
      final amount = _parsePositiveAmount(_amountController.text);
      if (accountId == null || partyId == null || amount == null) return null;
      return MakePaymentReplacement(
        MakePaymentDraft(
          accountId: AccountId(accountId),
          partyId: PartyId(partyId),
          dealId: _dealId,
          amount: amount,
          paymentDate: _transactionDate,
          notes: _optionalText(_notesController),
        ),
      );
    }
    if (source is DirectExpenseCorrectionSource) {
      final draft = _buildExpenseDraft(
        allowOnAccount: true,
        dealId: source.dealId,
      );
      if (draft == null) return null;
      return DirectExpenseReplacement(draft: draft, dealId: source.dealId);
    }
    if (source is FreightExpenseCorrectionSource) {
      final onAccount = _isOnAccount;
      final accountId = onAccount ? null : _accountId;
      final payeeId = onAccount ? _payeeId : null;
      final amount = _parsePositiveAmount(_amountController.text);
      if (onAccount && (payeeId == null || payeeId.isEmpty)) return null;
      if (!onAccount && (accountId == null || accountId.isEmpty)) return null;
      if (amount == null) return null;
      final rateText = _freightRateController.text.trim();
      final weightText = _freightWeightController.text.trim();
      final ratePerMt = rateText.isEmpty
          ? null
          : _parsePositiveAmount(rateText);
      final weightMt = weightText.isEmpty
          ? null
          : _parsePositiveWeight(weightText);
      if (rateText.isNotEmpty && ratePerMt == null) return null;
      if (weightText.isNotEmpty && weightMt == null) return null;
      return FreightExpenseReplacement(
        FreightPaymentDraft(
          dealId: source.dealId,
          accountId: accountId == null ? null : AccountId(accountId),
          payeeId: payeeId == null ? null : PartyId(payeeId),
          amount: amount,
          paymentDate: _transactionDate,
          truckPlate: _optionalText(_truckPlateController),
          driverName: _optionalText(_driverNameController),
          driverPhone: _optionalText(_driverPhoneController),
          transporterName: _optionalText(_transporterController),
          biltyNumber: _optionalText(_biltyController),
          ratePerMt: ratePerMt,
          weightMt: weightMt,
          notes: _optionalText(_notesController),
        ),
      );
    }
    if (source is GeneralExpenseCorrectionSource) {
      final draft = _buildExpenseDraft(allowOnAccount: false, dealId: null);
      if (draft == null) return null;
      return GeneralExpenseReplacement(draft);
    }
    if (_partyId == null) return null;
    if (source is PurchaseCorrectionSource) {
      final calc = ref.read(purchaseCalculationServiceProvider);
      final weight = calc.validateWeight(_weightController.text);
      final rate = calc.validateRate(_rateController.text);
      return PurchaseReplacement(
        supplierPartyId: PartyId(_partyId!),
        purchaseDate: _transactionDate,
        purchasedWeight: weight,
        ratePaisaPerMt: rate.paisaPerMt,
        mineName: _mineController.text.trim().isEmpty
            ? null
            : _mineController.text.trim(),
        truckId: _truckId == null || _truckId!.isEmpty
            ? null
            : TruckId(_truckId!),
        driverId: _driverId == null || _driverId!.isEmpty
            ? null
            : DriverId(_driverId!),
      );
    }
    if (source is SaleCorrectionSource) {
      final calc = ref.read(saleCalculationServiceProvider);
      final weight = calc.validateSoldWeight(_weightController.text);
      final rate = calc.validateSaleRate(_rateController.text);
      final mineNo = calc.validateMineNo(_mineController.text);
      return SaleReplacement(
        customerPartyId: PartyId(_partyId!),
        saleDate: _transactionDate,
        soldWeight: weight,
        ratePaisaPerMt: rate.paisaPerMt,
        mineNo: mineNo,
      );
    }
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final replacement = _buildReplacement();
    if (_mode == CorrectionWizardMode.reverseAndReplace &&
        replacement == null) {
      setState(() {
        _submitError = 'Complete valid replacement details before posting the reversal and replacement.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      final service = ref.read(transactionCorrectionServiceProvider);
      final result = await service.correctTransaction(
        originalOperationId: widget.originalOperationId,
        reason: _reasonController.text.trim(),
        replacement: replacement,
        postingDate: _postingDate,
      );
      ref.invalidate(correctionHistoryStreamProvider);
      if (!mounted) return;
      await _showResultDialog(result);
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      final message = error is AppFailure ? error.message : error.toString();
      setState(() {
        _saving = false;
        _submitError = message;
      });
      ErpToast.error(context, title: 'Correction failed', message: message);
    }
  }

  Future<void> _showResultDialog(TransactionCorrectionResult result) async {
    final correction = result.correction;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('correction_result_dialog'),
        icon: const Icon(LucideIcons.circleCheck, color: ErpColors.success),
        title: Text(
          correction.hasReplacement
              ? 'Reversal and replacement posted'
              : 'Reversal posted',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (result.warning != null &&
                  result.warning!.trim().isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ErpColors.warningSurface,
                    borderRadius: BorderRadius.circular(ErpRadii.small),
                    border: Border.all(color: ErpColors.amber),
                  ),
                  child: Text(result.warning!),
                ),
                const SizedBox(height: 12),
              ],
              _resultRow('Correction reference', correction.id),
              if (correction.reversalJournalEntryId != null)
                _resultRow(
                  'Reversal journal',
                  correction.reversalJournalEntryId!,
                ),
              if (correction.hasReplacement) ...[
                _resultRow(
                  'Replacement transaction reference',
                  correction.replacementTransactionId!,
                ),
                if (correction.replacementOperationId != null)
                  _resultRow(
                    'Replacement operation',
                    correction.replacementOperationId!,
                  ),
                if (correction.replacementDealId != null)
                  _resultRow('Replacement deal', correction.replacementDealId!),
              ],
              const SizedBox(height: 8),
              Text(
                'The original posted transaction remains unchanged. '
                'A linked correction entry was recorded in correction history '
                'and queued for sync.',
                style: const TextStyle(color: ErpColors.muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            key: const ValueKey('correction_result_done'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _resultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: ErpColors.muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          SelectableText(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ErpColors.charcoal,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _loadError != null || _source == null) {
      return ErpContentScaffold(
        backgroundColor: ErpColors.canvas,
        maxWidth: 920,
        heading: Text(_title),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(ErpSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.alertTriangle,
                        color: ErpColors.warning,
                        size: 32,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _loadError ?? 'Unable to load the posted transaction.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: const Text('Go Back'),
                      ),
                    ],
                  ),
                ),
              ),
      );
    }

    final source = _source!;
    final needsParties =
        source is! GeneralExpenseCorrectionSource &&
        source is! InternalTransferCorrectionSource;
    final isPurchase = source is PurchaseCorrectionSource;
    final needsAccounts = !isPurchase && source is! SaleCorrectionSource;
    final partiesAsync = needsParties
        ? ref.watch(partiesStreamProvider)
        : AsyncValue<List<Party>>.data(const <Party>[]);
    final trucksAsync = isPurchase
        ? ref.watch(trucksStreamProvider)
        : AsyncValue<List<Truck>>.data(const <Truck>[]);
    final driversAsync = isPurchase
        ? ref.watch(driversStreamProvider)
        : AsyncValue<List<Driver>>.data(const <Driver>[]);
    final accountsAsync = needsAccounts
        ? ref.watch(ownedAccountsStreamProvider)
        : AsyncValue<List<OwnedAccount>>.data(const <OwnedAccount>[]);
    final parties = partiesAsync.valueOrNull ?? const <Party>[];
    final trucks = trucksAsync.valueOrNull ?? const <Truck>[];
    final drivers = driversAsync.valueOrNull ?? const <Driver>[];
    final accounts = accountsAsync.valueOrNull ?? const <OwnedAccount>[];

    return ErpContentScaffold(
      backgroundColor: ErpColors.canvas,
      maxWidth: 920,
      heading: Text(_title),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          return SingleChildScrollView(
            padding: EdgeInsets.all(
              isMobile ? ErpSpacing.compactPage : ErpSpacing.page,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildOriginalCard(
                    source,
                    parties,
                    trucks,
                    drivers,
                    accounts,
                  ),
                  const SizedBox(height: 16),
                  _buildModeSelector(),
                  const SizedBox(height: 16),
                  if (_mode == CorrectionWizardMode.reverseAndReplace) ...[
                    _buildReplacementCard(
                      source,
                      partiesAsync: partiesAsync,
                      trucksAsync: trucksAsync,
                      driversAsync: driversAsync,
                      accounts: accounts,
                    ),
                    const SizedBox(height: 16),
                    _buildPreviewCard(source, parties, accounts),
                    const SizedBox(height: 16),
                  ],
                  _buildCorrectionDetailsCard(isMobile),
                  if (_submitError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ErpColors.errorSurface,
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(color: ErpColors.error),
                      ),
                      child: Text(
                        _submitError!,
                        style: const TextStyle(color: ErpColors.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.of(context).maybePop(),
                        child: const Text('Cancel'),
                      ),
                      FilledButton.icon(
                        key: const ValueKey('correction_submit_button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: ErpColors.navy,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _saving ? null : _submit,
                        icon: const Icon(LucideIcons.rotateCcw, size: 16),
                        label: Text(
                          _saving
                              ? 'Posting...'
                              : (_mode == CorrectionWizardMode.reverseAndReplace
                                    ? 'Post reversal and replacement'
                                    : 'Post reversal only'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildOriginalCard(
    CorrectionSource source,
    List<Party> parties,
    List<Truck> trucks,
    List<Driver> drivers,
    List<OwnedAccount> accounts,
  ) {
    String partyName(String id) =>
        parties.where((p) => p.id.value == id).map((p) => p.name).firstOrNull ??
        id;

    String accountName(String id) =>
        accounts
            .where((a) => a.id.value == id)
            .map((a) => a.label)
            .firstOrNull ??
        id;

    String? truckName(String? id) => id == null
        ? null
        : trucks
                  .where((t) => t.id.value == id)
                  .map((t) => t.plateNumber)
                  .firstOrNull ??
              id;

    String? driverName(String? id) => id == null
        ? null
        : drivers
                  .where((d) => d.id.value == id)
                  .map((d) => d.name)
                  .firstOrNull ??
              id;

    final rows = <Widget>[];
    if (source is PurchaseCorrectionSource) {
      rows.addAll([
        _infoRow('Supplier', partyName(source.supplierPartyId.value)),
        _infoRow('Purchase date', source.purchaseDate.formatIso()),
        _infoRow('Purchased weight', source.purchasedWeight.format()),
        _infoRow('Rate', (source.ratePaisaPerMt / 100.0).toStringAsFixed(2)),
        _infoRow('Mine', source.mineName ?? '—'),
        _infoRow('Truck', truckName(source.truckId?.value) ?? '—'),
        _infoRow('Driver', driverName(source.driverId?.value) ?? '—'),
      ]);
    } else if (source is SaleCorrectionSource) {
      rows.addAll([
        _infoRow('Customer', partyName(source.customerPartyId.value)),
        _infoRow('Sale date', source.saleDate.formatIso()),
        _infoRow('Sold weight', source.soldWeight.format()),
        _infoRow('Rate', (source.ratePaisaPerMt / 100.0).toStringAsFixed(2)),
        _infoRow('Mine No.', source.mineNo ?? '—'),
      ]);
    } else if (source is InternalTransferCorrectionSource) {
      rows.addAll([
        _infoRow('From account', accountName(source.sourceAccountId.value)),
        _infoRow('To account', accountName(source.destinationAccountId.value)),
        _infoRow('Amount', source.amount.formatPkr()),
        _infoRow('Transfer date', source.transferDate.formatIso()),
        if (source.notes != null && source.notes!.trim().isNotEmpty)
          _infoRow('Notes', source.notes!),
      ]);
    } else if (source is CustomerReceiptCorrectionSource) {
      rows.addAll([
        _infoRow('Customer / Party', partyName(source.partyId.value)),
        _infoRow('Amount', source.amount.formatPkr()),
        _infoRow('Payment date', source.paymentDate.formatIso()),
        _infoRow('Receiving account', accountName(source.accountId.value)),
        _infoRow(
          'Deal reference',
          source.dealId == null
              ? 'No deal reference'
              : (source.dealNumber ?? source.dealId!.value),
        ),
        if (source.notes != null && source.notes!.trim().isNotEmpty)
          _infoRow('Notes', source.notes!),
      ]);
    } else if (source is SupplierPaymentCorrectionSource) {
      rows.addAll([
        _infoRow('Supplier / Party', partyName(source.partyId.value)),
        _infoRow('Amount', source.amount.formatPkr()),
        _infoRow('Payment date', source.paymentDate.formatIso()),
        _infoRow('Paying account', accountName(source.accountId.value)),
        _infoRow(
          'Deal reference',
          source.dealId == null
              ? 'No deal reference'
              : (source.dealNumber ?? source.dealId!.value),
        ),
        if (source.notes != null && source.notes!.trim().isNotEmpty)
          _infoRow('Notes', source.notes!),
      ]);
    } else if (source is DirectExpenseCorrectionSource) {
      final total = _sumSourceLines(source.lines);
      rows.addAll([
        _infoRow('Deal', source.dealNumber ?? source.dealId.value),
        _infoRow(
          'Settlement',
          source.payeeId != null
              ? 'On account • ${partyName(source.payeeId!.value)}'
              : 'Paid • ${accountName(source.accountId?.value ?? '')}',
        ),
        _infoRow('Expense date', source.expenseDate.formatIso()),
        _infoRow('Description', source.description ?? '—'),
        for (var i = 0; i < source.lines.length; i++)
          _infoRow(
            'Line ${i + 1}',
            '${source.lines[i].category.displayName}: '
                '${source.lines[i].amount.formatPkr()}'
                '${source.lines[i].notes == null ? '' : ' — ${source.lines[i].notes}'}',
          ),
        _infoRow('Total', total.formatPkr()),
      ]);
    } else if (source is FreightExpenseCorrectionSource) {
      rows.addAll([
        _infoRow('Deal', source.dealNumber ?? source.dealId.value),
        _infoRow(
          'Settlement',
          source.payeeId != null
              ? 'On account • ${partyName(source.payeeId!.value)}'
              : 'Paid • ${accountName(source.accountId?.value ?? '')}',
        ),
        _infoRow('Amount', source.amount.formatPkr()),
        _infoRow('Payment date', source.paymentDate.formatIso()),
        _infoRow('Bilty / LR', source.biltyNumber ?? '—'),
        _infoRow('Truck', source.truckPlate ?? '—'),
        _infoRow('Driver', source.driverName ?? '—'),
        if (source.driverPhone != null)
          _infoRow('Driver phone', source.driverPhone!),
        _infoRow('Transporter', source.transporterName ?? '—'),
        _infoRow(
          'Rate / MT',
          source.ratePerMt == null ? '—' : source.ratePerMt!.formatPkr(),
        ),
        _infoRow(
          'Weight',
          source.weightMt == null ? '—' : source.weightMt!.format(),
        ),
        if (source.notes != null && source.notes!.trim().isNotEmpty)
          _infoRow('Notes', source.notes!),
      ]);
    } else if (source is GeneralExpenseCorrectionSource) {
      final total = _sumSourceLines(source.lines);
      rows.addAll([
        _infoRow('Paying account', accountName(source.accountId.value)),
        _infoRow('Expense date', source.expenseDate.formatIso()),
        _infoRow('Description', source.description ?? '—'),
        for (var i = 0; i < source.lines.length; i++)
          _infoRow(
            'Line ${i + 1}',
            '${source.lines[i].category.displayName}: '
                '${source.lines[i].amount.formatPkr()}'
                '${source.lines[i].notes == null ? '' : ' — ${source.lines[i].notes}'}',
          ),
        _infoRow('Total', total.formatPkr()),
      ]);
    }
    final dealNumber = switch (source) {
      PurchaseCorrectionSource s => s.dealNumber,
      InternalTransferCorrectionSource _ => null,
      SaleCorrectionSource s => s.dealNumber,
      CustomerReceiptCorrectionSource s => s.dealNumber,
      SupplierPaymentCorrectionSource s => s.dealNumber,
      DirectExpenseCorrectionSource s => s.dealNumber,
      FreightExpenseCorrectionSource s => s.dealNumber,
      GeneralExpenseCorrectionSource _ => null,
    };

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.history, color: ErpColors.navy),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Original posted $_transactionLabel'
                    '${dealNumber == null ? '' : ' • $dealNumber'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'These posted values are immutable and remain unchanged after correction.',
              style: TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            ...rows,
          ],
        ),
      ),
    );
  }

  PkrAmount _sumSourceLines(List<ExpenseLineDraft> lines) {
    var totalPaisa = 0;
    for (final line in lines) {
      totalPaisa += line.amount.paisa;
    }
    return PkrAmount.fromPaisa(totalPaisa);
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSelector() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Correction type',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const ValueKey('correction_mode_replace'),
                  label: const Text('Reverse and replace'),
                  selected: _mode == CorrectionWizardMode.reverseAndReplace,
                  onSelected: _saving
                      ? null
                      : (_) => setState(
                          () => _mode = CorrectionWizardMode.reverseAndReplace,
                        ),
                ),
                ChoiceChip(
                  key: const ValueKey('correction_mode_reverse_only'),
                  label: const Text('Reverse only'),
                  selected: _mode == CorrectionWizardMode.reverseOnly,
                  onSelected: _saving
                      ? null
                      : (_) => setState(
                          () => _mode = CorrectionWizardMode.reverseOnly,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReplacementCard(
    CorrectionSource source, {
    required AsyncValue<List<Party>> partiesAsync,
    required AsyncValue<List<Truck>> trucksAsync,
    required AsyncValue<List<Driver>> driversAsync,
    required List<OwnedAccount> accounts,
  }) {
    if (source is InternalTransferCorrectionSource) {
      return _buildInternalTransferCorrectionCard(accounts: accounts);
    }
    if (source is CustomerReceiptCorrectionSource) {
      return _buildPaymentCorrectionCard(
        isReceipt: true,
        partiesAsync: partiesAsync,
        accounts: accounts,
      );
    }
    if (source is SupplierPaymentCorrectionSource) {
      return _buildPaymentCorrectionCard(
        isReceipt: false,
        partiesAsync: partiesAsync,
        accounts: accounts,
      );
    }
    if (source is DirectExpenseCorrectionSource) {
      return _buildExpenseCorrectionCard(
        source: source,
        partiesAsync: partiesAsync,
        accounts: accounts,
      );
    }
    if (source is FreightExpenseCorrectionSource) {
      return _buildFreightCorrectionCard(
        partiesAsync: partiesAsync,
        accounts: accounts,
      );
    }
    if (source is GeneralExpenseCorrectionSource) {
      return _buildExpenseCorrectionCard(
        source: source,
        partiesAsync: partiesAsync,
        accounts: accounts,
      );
    }
    final isPurchase = source is PurchaseCorrectionSource;
    final partyLabel = isPurchase ? 'Supplier *' : 'Customer *';
    final partyItems = partiesAsync.when(
      loading: () => const <ErpSelectItem<String>>[],
      error: (_, _) => const <ErpSelectItem<String>>[],
      data: (parties) {
        final eligible = parties
            .where((p) => isPurchase ? p.isSupplier : p.isCustomer)
            .toList();
        final currentId = _partyId ?? '';
        if (currentId.isNotEmpty &&
            !eligible.any((p) => p.id.value == currentId)) {
          eligible.addAll(parties.where((p) => p.id.value == currentId));
        }
        return eligible
            .map((p) => ErpSelectItem<String>(value: p.id.value, label: p.name))
            .toList();
      },
    );

    final truckItems = trucksAsync.when(
      loading: () => const <ErpSelectItem<String>>[],
      error: (_, _) => const <ErpSelectItem<String>>[],
      data: (trucks) => [
        const ErpSelectItem<String>(value: '', label: 'None / Unassigned'),
        ...trucks.map(
          (t) => ErpSelectItem<String>(value: t.id.value, label: t.plateNumber),
        ),
        if (_truckId != null &&
            _truckId!.isNotEmpty &&
            !trucks.any((t) => t.id.value == _truckId))
          ErpSelectItem<String>(value: _truckId!, label: _truckId!),
      ],
    );

    final driverItems = driversAsync.when(
      loading: () => const <ErpSelectItem<String>>[],
      error: (_, _) => const <ErpSelectItem<String>>[],
      data: (drivers) => [
        const ErpSelectItem<String>(value: '', label: 'None / Unassigned'),
        ...drivers.map(
          (d) => ErpSelectItem<String>(value: d.id.value, label: d.name),
        ),
        if (_driverId != null &&
            _driverId!.isNotEmpty &&
            !drivers.any((d) => d.id.value == _driverId))
          ErpSelectItem<String>(value: _driverId!, label: _driverId!),
      ],
    );

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.pencil, color: ErpColors.navy),
                const SizedBox(width: 8),
                const Text(
                  'Replacement details',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Edit the values that should have been posted. A new replacement '
              'transaction will be posted alongside the linked reversal.',
              style: TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            partiesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => Text(
                'Unable to load parties: $error',
                style: const TextStyle(color: ErpColors.error),
              ),
              data: (_) => ErpSelectFormField<String>(
                key: const ValueKey('correction_party_field'),
                initialValue: _partyId,
                label: partyLabel,
                isRequired: true,
                showFloatingLabel: true,
                items: partyItems,
                onChanged: (value) => setState(() => _partyId = value),
                validator: _validateParty,
              ),
            ),
            if (isPurchase) ...[
              const SizedBox(height: 14),
              ErpResponsiveRow(
                children: [
                  Expanded(
                    child: ErpSelectFormField<String>(
                      key: const ValueKey('correction_truck_field'),
                      initialValue: _truckId ?? '',
                      label: 'Truck (Optional)',
                      showFloatingLabel: true,
                      items: truckItems,
                      onChanged: (value) => setState(
                        () => _truckId = value == null || value.isEmpty
                            ? null
                            : value,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ErpSelectFormField<String>(
                      key: const ValueKey('correction_driver_field'),
                      initialValue: _driverId ?? '',
                      label: 'Driver (Optional)',
                      showFloatingLabel: true,
                      items: driverItems,
                      onChanged: (value) => setState(
                        () => _driverId = value == null || value.isEmpty
                            ? null
                            : value,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            InkWell(
              key: const ValueKey('correction_transaction_date'),
              onTap: _saving ? null : _pickTransactionDate,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: isPurchase ? 'Purchase date *' : 'Sale date *',
                  suffixIcon: const Icon(LucideIcons.calendar, size: 18),
                ),
                child: Text(_transactionDate.formatIso()),
              ),
            ),
            const SizedBox(height: 14),
            ErpResponsiveRow(
              children: [
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('correction_weight_field'),
                    controller: _weightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: isPurchase
                          ? 'Purchased weight (MT) *'
                          : 'Sold weight (MT) *',
                    ),
                    validator: _validateWeight,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('correction_rate_field'),
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: isPurchase
                          ? 'Purchase rate (PKR/MT) *'
                          : 'Sale rate (PKR/MT) *',
                    ),
                    validator: _validateRate,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('correction_mine_field'),
              controller: _mineController,
              decoration: InputDecoration(
                labelText: isPurchase ? 'Mine name (Optional)' : 'Mine No. *',
              ),
              validator: _validateMine,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInternalTransferCorrectionCard({
    required List<OwnedAccount> accounts,
  }) {
    final accountItems = _accountSelectItems(accounts);
    return _replacementCardShell(
      description: 'Edit the source account, destination account, amount, and date. The original transfer will be reversed and a corrected transfer posted.',
      children: [
        ErpResponsiveRow(
          children: [
            Expanded(
              child: ErpSelectFormField<String>(
                key: const ValueKey('correction_transfer_source_account_field'),
                initialValue: _accountId,
                label: 'From account *',
                showFloatingLabel: true,
                isRequired: true,
                items: accountItems,
                onChanged: (value) => setState(() => _accountId = value),
                validator: (value) => _validateRequiredSelection(
                  value,
                  'Please select the source account',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ErpSelectFormField<String>(
                key: const ValueKey(
                  'correction_transfer_destination_account_field',
                ),
                initialValue: _destinationAccountId,
                label: 'To account *',
                showFloatingLabel: true,
                isRequired: true,
                items: accountItems,
                onChanged: (value) =>
                    setState(() => _destinationAccountId = value),
                validator: (value) {
                  final requiredError = _validateRequiredSelection(
                    value,
                    'Please select the destination account',
                  );
                  if (requiredError != null) return requiredError;
                  if (value == _accountId) {
                    return 'Choose a different destination account';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ErpResponsiveRow(
          children: [
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_amount_field'),
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Amount (PKR) *'),
                validator: _validatePositiveAmount,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                key: const ValueKey('correction_transaction_date'),
                onTap: _saving ? null : _pickTransactionDate,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: _dateFieldLabel,
                    suffixIcon: const Icon(LucideIcons.calendar, size: 18),
                  ),
                  child: Text(_transactionDate.formatIso()),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const ValueKey('correction_notes_field'),
          controller: _notesController,
          decoration: const InputDecoration(
            labelText: 'Transfer reference / notes (Optional)',
          ),
          maxLines: 2,
        ),
      ],
    );
  }

  Widget _buildPaymentCorrectionCard({
    required bool isReceipt,
    required AsyncValue<List<Party>> partiesAsync,
    required List<OwnedAccount> accounts,
  }) {
    final parties = partiesAsync.valueOrNull ?? const <Party>[];
    final accountItems = _accountSelectItems(accounts);
    final partyItems = _partySelectItems(parties);
    return _replacementCardShell(
      description: 'Edit the posted receipt or payment values. A new voucher will be posted alongside the linked reversal.',
      children: [
        ErpResponsiveRow(
          children: [
            Expanded(
              child: ErpSelectFormField<String>(
                key: const ValueKey('correction_account_field'),
                initialValue: _accountId,
                label: isReceipt ? 'Receiving account *' : 'Paying account *',
                showFloatingLabel: true,
                isRequired: true,
                items: accountItems,
                onChanged: (value) => setState(() => _accountId = value),
                validator: (value) => _validateRequiredSelection(
                  value,
                  'Please select an owned account',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ErpSelectFormField<String>(
                key: const ValueKey('correction_party_field'),
                initialValue: _partyId,
                label: isReceipt ? 'Customer / Party *' : 'Supplier / Payee *',
                showFloatingLabel: true,
                isRequired: true,
                items: partyItems,
                onChanged: (value) => setState(() => _partyId = value),
                validator: (value) => _validateRequiredSelection(
                  value,
                  isReceipt
                      ? 'Please select the paying party'
                      : 'Please select the payee party',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ErpResponsiveRow(
          children: [
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_amount_field'),
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Amount (PKR) *'),
                validator: _validatePositiveAmount,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                key: const ValueKey('correction_transaction_date'),
                onTap: _saving ? null : _pickTransactionDate,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: _dateFieldLabel,
                    suffixIcon: const Icon(LucideIcons.calendar, size: 18),
                  ),
                  child: Text(_transactionDate.formatIso()),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const ValueKey('correction_notes_field'),
          controller: _notesController,
          decoration: const InputDecoration(
            labelText: 'Cheque / Reference / Notes (Optional)',
          ),
          maxLines: 2,
        ),
      ],
    );
  }

  Widget _buildExpenseCorrectionCard({
    required CorrectionSource source,
    required AsyncValue<List<Party>> partiesAsync,
    required List<OwnedAccount> accounts,
  }) {
    final isDirect = source is DirectExpenseCorrectionSource;
    final parties = partiesAsync.valueOrNull ?? const <Party>[];
    final accountItems = _accountSelectItems(accounts);
    final payeeItems = _payeeSelectItems(parties);
    final availableCategories = isDirect
        ? ExpenseCategory.directCategories
        : ExpenseCategory.generalCategories;
    return _replacementCardShell(
      description: 'Edit the itemized expense lines and settlement details. A new voucher will be posted alongside the linked reversal.',
      children: [
        if (isDirect) ...[
          _buildSettlementToggle(accounts: accounts),
          const SizedBox(height: 14),
          if (_isOnAccount)
            ErpSelectFormField<String>(
              key: const ValueKey('correction_payee_field'),
              initialValue: _payeeId,
              label: 'On-account payee (transporter / service provider) *',
              showFloatingLabel: true,
              isRequired: true,
              items: payeeItems,
              onChanged: (value) => setState(() => _payeeId = value),
              validator: (value) => _validateRequiredSelection(
                value,
                'Please select a transporter or service provider',
              ),
            )
          else
            ErpSelectFormField<String>(
              key: const ValueKey('correction_account_field'),
              initialValue: _accountId,
              label: 'Paying account *',
              showFloatingLabel: true,
              isRequired: true,
              items: accountItems,
              onChanged: (value) => setState(() => _accountId = value),
              validator: (value) => _validateRequiredSelection(
                value,
                'Please select a paying account',
              ),
            ),
          const SizedBox(height: 14),
        ] else ...[
          ErpSelectFormField<String>(
            key: const ValueKey('correction_account_field'),
            initialValue: _accountId,
            label: 'Paying account *',
            showFloatingLabel: true,
            isRequired: true,
            items: accountItems,
            onChanged: (value) => setState(() => _accountId = value),
            validator: (value) => _validateRequiredSelection(
              value,
              'Please select a paying account',
            ),
          ),
          const SizedBox(height: 14),
        ],
        ErpResponsiveRow(
          children: [
            Expanded(
              child: InkWell(
                key: const ValueKey('correction_transaction_date'),
                onTap: _saving ? null : _pickTransactionDate,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: _dateFieldLabel,
                    suffixIcon: const Icon(LucideIcons.calendar, size: 18),
                  ),
                  child: Text(_transactionDate.formatIso()),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_description_field'),
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Voucher description / memo (Optional)',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Itemized expense lines',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
            TextButton.icon(
              key: const ValueKey('correction_add_line_button'),
              onPressed:
                  _saving ||
                      _expenseLines.isEmpty ||
                      availableCategories.isEmpty
                  ? null
                  : () {
                      setState(() {
                        _expenseLines.add(
                          _EditableExpenseLine(
                            category: availableCategories.first,
                            amount: const PkrAmount.zero(),
                          ),
                        );
                      });
                    },
              icon: const Icon(LucideIcons.plus, size: 14),
              label: const Text('Add line'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ..._expenseLines.indexed.map((item) {
          final (index, line) = item;
          final categoryItems = <ErpSelectItem<ExpenseCategory>>[
            ...availableCategories.map(
              (category) => ErpSelectItem<ExpenseCategory>(
                value: category,
                label: category.displayName,
              ),
            ),
            if (!availableCategories.contains(line.category))
              ErpSelectItem<ExpenseCategory>(
                value: line.category,
                label: line.category.displayName,
              ),
          ];
          return Padding(
            key: ValueKey('correction_line_$index'),
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ErpColors.canvas,
                borderRadius: BorderRadius.circular(ErpRadii.small),
                border: Border.all(color: ErpColors.border),
              ),
              child: Column(
                children: [
                  ErpResponsiveRow(
                    children: [
                      Expanded(
                        flex: 3,
                        child: ErpSelectFormField<ExpenseCategory>(
                          key: ValueKey(
                            index == 0
                                ? 'correction_category_field'
                                : 'correction_line_${index}_category',
                          ),
                          initialValue: line.category,
                          label: 'Category *',
                          showFloatingLabel: true,
                          isRequired: true,
                          items: categoryItems,
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => line.category = value);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          key: ValueKey(
                            index == 0
                                ? 'correction_amount_field'
                                : 'correction_line_${index}_amount',
                          ),
                          controller: line.amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Amount (PKR) *',
                          ),
                          validator: _validatePositiveAmount,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                            index == 0
                                ? 'correction_line_notes_field'
                                : 'correction_line_${index}_notes',
                          ),
                          controller: line.notesController,
                          decoration: const InputDecoration(
                            labelText: 'Line notes (Optional)',
                          ),
                        ),
                      ),
                      if (_expenseLines.length > 1) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          key: ValueKey('correction_remove_line_$index'),
                          tooltip: 'Remove line',
                          onPressed: _saving
                              ? null
                              : () {
                                  setState(() {
                                    final removed = _expenseLines.removeAt(
                                      index,
                                    );
                                    removed.dispose();
                                  });
                                },
                          icon: const Icon(
                            LucideIcons.trash2,
                            color: ErpColors.error,
                            size: 18,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildFreightCorrectionCard({
    required AsyncValue<List<Party>> partiesAsync,
    required List<OwnedAccount> accounts,
  }) {
    final parties = partiesAsync.valueOrNull ?? const <Party>[];
    final accountItems = _accountSelectItems(accounts);
    final payeeItems = _payeeSelectItems(parties);
    return _replacementCardShell(
      description: 'Edit the transport freight payment details. A new freight voucher will be posted alongside the linked reversal.',
      children: [
        _buildSettlementToggle(accounts: accounts),
        const SizedBox(height: 14),
        if (_isOnAccount)
          ErpSelectFormField<String>(
            key: const ValueKey('correction_payee_field'),
            initialValue: _payeeId,
            label: 'On-account payee (transporter / service provider) *',
            showFloatingLabel: true,
            isRequired: true,
            items: payeeItems,
            onChanged: (value) => setState(() => _payeeId = value),
            validator: (value) => _validateRequiredSelection(
              value,
              'Please select a transporter or service provider',
            ),
          )
        else
          ErpSelectFormField<String>(
            key: const ValueKey('correction_account_field'),
            initialValue: _accountId,
            label: 'Paying account *',
            showFloatingLabel: true,
            isRequired: true,
            items: accountItems,
            onChanged: (value) => setState(() => _accountId = value),
            validator: (value) => _validateRequiredSelection(
              value,
              'Please select a paying account',
            ),
          ),
        const SizedBox(height: 14),
        ErpResponsiveRow(
          children: [
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_amount_field'),
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Amount (PKR) *'),
                validator: _validatePositiveAmount,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                key: const ValueKey('correction_transaction_date'),
                onTap: _saving ? null : _pickTransactionDate,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: _dateFieldLabel,
                    suffixIcon: const Icon(LucideIcons.calendar, size: 18),
                  ),
                  child: Text(_transactionDate.formatIso()),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ErpResponsiveRow(
          children: [
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_bilty_field'),
                controller: _biltyController,
                decoration: const InputDecoration(
                  labelText: 'Bilty / LR number (Optional)',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_truck_plate_field'),
                controller: _truckPlateController,
                decoration: const InputDecoration(
                  labelText: 'Truck plate (Optional)',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ErpResponsiveRow(
          children: [
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_driver_name_field'),
                controller: _driverNameController,
                decoration: const InputDecoration(
                  labelText: 'Driver name (Optional)',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_driver_phone_field'),
                controller: _driverPhoneController,
                decoration: const InputDecoration(
                  labelText: 'Driver phone (Optional)',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const ValueKey('correction_transporter_field'),
          controller: _transporterController,
          decoration: const InputDecoration(
            labelText: 'Transporter name (Optional)',
          ),
        ),
        const SizedBox(height: 14),
        ErpResponsiveRow(
          children: [
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_freight_rate_field'),
                controller: _freightRateController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Rate per MT (PKR, Optional)',
                ),
                validator: _validateOptionalPositiveAmount,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                key: const ValueKey('correction_freight_weight_field'),
                controller: _freightWeightController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Weight (MT, Optional)',
                ),
                validator: _validateOptionalPositiveWeight,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const ValueKey('correction_notes_field'),
          controller: _notesController,
          decoration: const InputDecoration(
            labelText: 'Freight notes / reference (Optional)',
          ),
          maxLines: 2,
        ),
      ],
    );
  }

  Widget _replacementCardShell({
    required String description,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(LucideIcons.pencil, color: ErpColors.navy),
                SizedBox(width: 8),
                Text(
                  'Replacement details',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: const TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildSettlementToggle({required List<OwnedAccount> accounts}) {
    return Wrap(
      key: const ValueKey('correction_settlement_toggle'),
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          key: const ValueKey('correction_paid_chip'),
          label: const Text('Paid from owned account'),
          selected: !_isOnAccount,
          onSelected: _saving
              ? null
              : (_) {
                  setState(() {
                    _isOnAccount = false;
                    final active = accounts
                        .where((account) => !account.isArchived)
                        .firstOrNull;
                    if ((_accountId == null || _accountId!.isEmpty) &&
                        active != null) {
                      _accountId = active.id.value;
                    }
                  });
                },
        ),
        ChoiceChip(
          key: const ValueKey('correction_on_account_chip'),
          label: const Text('On account (pay later)'),
          selected: _isOnAccount,
          onSelected: _saving
              ? null
              : (_) => setState(() => _isOnAccount = true),
        ),
      ],
    );
  }

  List<ErpSelectItem<String>> _accountSelectItems(List<OwnedAccount> accounts) {
    final selected = _accountId;
    final items = accounts
        .where((account) => !account.isArchived)
        .map(
          (account) => ErpSelectItem<String>(
            value: account.id.value,
            label: account.label,
          ),
        )
        .toList();
    if (selected != null && selected.isNotEmpty) {
      final selectedAccount = accounts
          .where((account) => account.id.value == selected)
          .firstOrNull;
      if (selectedAccount != null &&
          !items.any((item) => item.value == selected)) {
        items.add(
          ErpSelectItem<String>(
            value: selected,
            label:
                '${selectedAccount.label}${selectedAccount.isArchived ? ' (Archived)' : ''}',
          ),
        );
      } else if (selectedAccount == null &&
          !items.any((item) => item.value == selected)) {
        items.add(
          ErpSelectItem<String>(
            value: selected,
            label: 'Selected account ($selected)',
          ),
        );
      }
    }
    return items;
  }

  List<ErpSelectItem<String>> _partySelectItems(List<Party> parties) {
    final selected = _partyId;
    final items = parties
        .where((party) => party.isActive)
        .map(
          (party) =>
              ErpSelectItem<String>(value: party.id.value, label: party.name),
        )
        .toList();
    if (selected != null && selected.isNotEmpty) {
      final selectedParty = parties
          .where((party) => party.id.value == selected)
          .firstOrNull;
      if (selectedParty != null &&
          !items.any((item) => item.value == selected)) {
        items.add(
          ErpSelectItem<String>(value: selected, label: selectedParty.name),
        );
      } else if (selectedParty == null &&
          !items.any((item) => item.value == selected)) {
        items.add(
          ErpSelectItem<String>(
            value: selected,
            label: 'Selected party ($selected)',
          ),
        );
      }
    }
    return items;
  }

  List<ErpSelectItem<String>> _payeeSelectItems(List<Party> parties) {
    final selected = _payeeId;
    final items = parties
        .where(
          (party) =>
              party.isActive &&
              (party.isTransporter || party.isServiceProvider),
        )
        .map(
          (party) =>
              ErpSelectItem<String>(value: party.id.value, label: party.name),
        )
        .toList();
    if (selected != null && selected.isNotEmpty) {
      final selectedParty = parties
          .where((party) => party.id.value == selected)
          .firstOrNull;
      if (selectedParty != null &&
          !items.any((item) => item.value == selected)) {
        items.add(
          ErpSelectItem<String>(value: selected, label: selectedParty.name),
        );
      } else if (selectedParty == null &&
          !items.any((item) => item.value == selected)) {
        items.add(
          ErpSelectItem<String>(
            value: selected,
            label: 'Selected payee ($selected)',
          ),
        );
      }
    }
    return items;
  }

  Widget _buildPreviewCard(
    CorrectionSource source,
    List<Party> parties,
    List<OwnedAccount> accounts,
  ) {
    if (source is! PurchaseCorrectionSource &&
        source is! SaleCorrectionSource) {
      return _buildNonTradePreviewCard(source, parties, accounts);
    }
    String partyName(String id) =>
        parties.where((p) => p.id.value == id).map((p) => p.name).firstOrNull ??
        id;

    final total = _replacementTotal;
    final weight = _enteredWeight;
    final ratePaisa = (double.tryParse(_rateController.text.trim()) ?? 0) * 100;
    final isPurchase = source is PurchaseCorrectionSource;

    final changes = <String>[];
    if (source is PurchaseCorrectionSource) {
      if (weight != null && weight != source.purchasedWeight) {
        changes.add(
          'Weight: ${source.purchasedWeight.format()} → ${weight.format()}',
        );
      }
      if (ratePaisa.round() != source.ratePaisaPerMt) {
        changes.add(
          'Rate: ${(source.ratePaisaPerMt / 100.0).toStringAsFixed(2)} → '
          '${((ratePaisa.round()) / 100.0).toStringAsFixed(2)}',
        );
      }
      final mine = _mineController.text.trim();
      if (mine != (source.mineName ?? '')) {
        changes.add(
          'Mine: ${source.mineName ?? '—'} → ${mine.isEmpty ? '—' : mine}',
        );
      }
      if (_partyId != null && _partyId != source.supplierPartyId.value) {
        changes.add(
          'Supplier: ${partyName(source.supplierPartyId.value)} → '
          '${partyName(_partyId!)}',
        );
      }
    } else if (source is SaleCorrectionSource) {
      if (weight != null && weight != source.soldWeight) {
        changes.add(
          'Sold weight: ${source.soldWeight.format()} → ${weight.format()}',
        );
      }
      if (ratePaisa.round() != source.ratePaisaPerMt) {
        changes.add(
          'Rate: ${(source.ratePaisaPerMt / 100.0).toStringAsFixed(2)} → '
          '${((ratePaisa.round()) / 100.0).toStringAsFixed(2)}',
        );
      }
      final mine = _mineController.text.trim();
      if (mine != (source.mineNo ?? '')) {
        changes.add(
          'Mine No.: ${source.mineNo ?? '—'} → ${mine.isEmpty ? '—' : mine}',
        );
      }
      if (_partyId != null && _partyId != source.customerPartyId.value) {
        changes.add(
          'Customer: ${partyName(source.customerPartyId.value)} → '
          '${partyName(_partyId!)}',
        );
      }
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.eye, color: ErpColors.navy),
                const SizedBox(width: 8),
                const Text(
                  'Preview before posting',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'The original posted ${isPurchase ? 'purchase' : 'sale'} remains unchanged. '
              'Posting creates a linked reversal and a replacement ${isPurchase ? 'purchase' : 'sale'}.',
              style: const TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            if (changes.isEmpty)
              const Text(
                'No replacement value has been changed yet.',
                style: TextStyle(color: ErpColors.muted),
              )
            else
              ...changes.map(
                (change) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        LucideIcons.arrowRight,
                        size: 14,
                        color: ErpColors.navy,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          change,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const Divider(height: 24),
            _infoRow(
              'Reversal',
              'Linked reversal posts on ${_postingDate.formatIso()}',
            ),
            _infoRow(
              'Replacement total',
              total == null ? 'Enter valid weight and rate' : total.formatPkr(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNonTradePreviewCard(
    CorrectionSource source,
    List<Party> parties,
    List<OwnedAccount> accounts,
  ) {
    String partyName(String id) =>
        parties.where((p) => p.id.value == id).map((p) => p.name).firstOrNull ??
        id;
    String accountName(String? id) {
      if (id == null) return '—';
      return accounts
              .where((account) => account.id.value == id)
              .map((account) => account.label)
              .firstOrNull ??
          id;
    }

    String? trimOrNull(String value) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final changes = <String>[];
    final newAmount = _parsePositiveAmount(_amountController.text);
    final newDate = _transactionDate.formatIso();
    final newNotes = trimOrNull(_notesController.text);
    final newDescription = trimOrNull(_descriptionController.text);

    if (source is InternalTransferCorrectionSource) {
      if (newAmount != null && newAmount != source.amount) {
        changes.add(
          'Amount: ${source.amount.formatPkr()} → ${newAmount.formatPkr()}',
        );
      }
      if (_accountId != null && _accountId != source.sourceAccountId.value) {
        changes.add(
          'From account: ${accountName(source.sourceAccountId.value)} → ${accountName(_accountId)}',
        );
      }
      if (_destinationAccountId != null &&
          _destinationAccountId != source.destinationAccountId.value) {
        changes.add(
          'To account: ${accountName(source.destinationAccountId.value)} → ${accountName(_destinationAccountId)}',
        );
      }
      if (newDate != source.transferDate.formatIso()) {
        changes.add(
          'Transfer date: ${source.transferDate.formatIso()} → $newDate',
        );
      }
      if (newNotes != source.notes) {
        changes.add('Notes: ${source.notes ?? '—'} → ${newNotes ?? '—'}');
      }
    } else if (source is CustomerReceiptCorrectionSource) {
      if (newAmount != null && newAmount != source.amount) {
        changes.add(
          'Amount: ${source.amount.formatPkr()} → ${newAmount.formatPkr()}',
        );
      }
      if (_partyId != null && _partyId != source.partyId.value) {
        changes.add(
          'Customer / Party: ${partyName(source.partyId.value)} → ${partyName(_partyId!)}',
        );
      }
      if (_accountId != null && _accountId != source.accountId.value) {
        changes.add(
          'Account: ${accountName(source.accountId.value)} → ${accountName(_accountId)}',
        );
      }
      if (newDate != source.paymentDate.formatIso()) {
        changes.add(
          'Payment date: ${source.paymentDate.formatIso()} → $newDate',
        );
      }
      if (newNotes != source.notes) {
        changes.add('Notes: ${source.notes ?? '—'} → ${newNotes ?? '—'}');
      }
    } else if (source is SupplierPaymentCorrectionSource) {
      if (newAmount != null && newAmount != source.amount) {
        changes.add(
          'Amount: ${source.amount.formatPkr()} → ${newAmount.formatPkr()}',
        );
      }
      if (_partyId != null && _partyId != source.partyId.value) {
        changes.add(
          'Supplier / Party: ${partyName(source.partyId.value)} → ${partyName(_partyId!)}',
        );
      }
      if (_accountId != null && _accountId != source.accountId.value) {
        changes.add(
          'Account: ${accountName(source.accountId.value)} → ${accountName(_accountId)}',
        );
      }
      if (newDate != source.paymentDate.formatIso()) {
        changes.add(
          'Payment date: ${source.paymentDate.formatIso()} → $newDate',
        );
      }
      if (newNotes != source.notes) {
        changes.add('Notes: ${source.notes ?? '—'} → ${newNotes ?? '—'}');
      }
    } else if (source is DirectExpenseCorrectionSource) {
      final newTotal = _replacementTotal;
      final oldTotal = _sumSourceLines(source.lines);
      if (newTotal != null && newTotal != oldTotal) {
        changes.add('Total: ${oldTotal.formatPkr()} → ${newTotal.formatPkr()}');
      }
      if (newDescription != source.description) {
        changes.add(
          'Description: ${source.description ?? '—'} → ${newDescription ?? '—'}',
        );
      }
      if (newDate != source.expenseDate.formatIso()) {
        changes.add(
          'Expense date: ${source.expenseDate.formatIso()} → $newDate',
        );
      }
      if (_isOnAccount &&
          source.payeeId != null &&
          _payeeId != null &&
          _payeeId != source.payeeId!.value) {
        changes.add(
          'Payee: ${partyName(source.payeeId!.value)} → ${partyName(_payeeId!)}',
        );
      } else if (!_isOnAccount &&
          source.accountId != null &&
          _accountId != null &&
          _accountId != source.accountId!.value) {
        changes.add(
          'Account: ${accountName(source.accountId!.value)} → ${accountName(_accountId)}',
        );
      }
    } else if (source is FreightExpenseCorrectionSource) {
      if (newAmount != null && newAmount != source.amount) {
        changes.add(
          'Amount: ${source.amount.formatPkr()} → ${newAmount.formatPkr()}',
        );
      }
      if (newDate != source.paymentDate.formatIso()) {
        changes.add(
          'Payment date: ${source.paymentDate.formatIso()} → $newDate',
        );
      }
      if (_isOnAccount &&
          source.payeeId != null &&
          _payeeId != null &&
          _payeeId != source.payeeId!.value) {
        changes.add(
          'Payee: ${partyName(source.payeeId!.value)} → ${partyName(_payeeId!)}',
        );
      } else if (!_isOnAccount &&
          source.accountId != null &&
          _accountId != null &&
          _accountId != source.accountId!.value) {
        changes.add(
          'Account: ${accountName(source.accountId!.value)} → ${accountName(_accountId)}',
        );
      }
      final bilty = trimOrNull(_biltyController.text);
      if (bilty != source.biltyNumber) {
        changes.add(
          'Bilty / LR: ${source.biltyNumber ?? '—'} → ${bilty ?? '—'}',
        );
      }
      final truck = trimOrNull(_truckPlateController.text);
      if (truck != source.truckPlate) {
        changes.add('Truck: ${source.truckPlate ?? '—'} → ${truck ?? '—'}');
      }
      final driver = trimOrNull(_driverNameController.text);
      if (driver != source.driverName) {
        changes.add('Driver: ${source.driverName ?? '—'} → ${driver ?? '—'}');
      }
      final transporter = trimOrNull(_transporterController.text);
      if (transporter != source.transporterName) {
        changes.add(
          'Transporter: ${source.transporterName ?? '—'} → ${transporter ?? '—'}',
        );
      }
    } else if (source is GeneralExpenseCorrectionSource) {
      final newTotal = _replacementTotal;
      final oldTotal = _sumSourceLines(source.lines);
      if (newTotal != null && newTotal != oldTotal) {
        changes.add('Total: ${oldTotal.formatPkr()} → ${newTotal.formatPkr()}');
      }
      if (newDescription != source.description) {
        changes.add(
          'Description: ${source.description ?? '—'} → ${newDescription ?? '—'}',
        );
      }
      if (newDate != source.expenseDate.formatIso()) {
        changes.add(
          'Expense date: ${source.expenseDate.formatIso()} → $newDate',
        );
      }
      if (_accountId != null && _accountId != source.accountId.value) {
        changes.add(
          'Account: ${accountName(source.accountId.value)} → ${accountName(_accountId)}',
        );
      }
    }

    final total = _replacementTotal;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(LucideIcons.eye, color: ErpColors.navy),
                SizedBox(width: 8),
                Text(
                  'Preview before posting',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'The original posted $_transactionLabel remains unchanged. '
              'Posting creates a linked reversal and a replacement $_transactionLabel.',
              style: const TextStyle(color: ErpColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            if (changes.isEmpty)
              const Text(
                'No replacement value has been changed yet.',
                style: TextStyle(color: ErpColors.muted),
              )
            else
              ...changes.map(
                (change) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        LucideIcons.arrowRight,
                        size: 14,
                        color: ErpColors.navy,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          change,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const Divider(height: 24),
            _infoRow(
              'Reversal',
              'Linked reversal posts on ${_postingDate.formatIso()}',
            ),
            _infoRow(
              'Replacement total',
              total == null
                  ? 'Enter valid replacement details'
                  : total.formatPkr(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCorrectionDetailsCard(bool isMobile) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: const BorderSide(color: ErpColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Correction audit details',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('correction_reason_field'),
              controller: _reasonController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Correction reason *',
                hintText: 'Explain why the original transaction is incorrect',
              ),
              validator: _validateReason,
            ),
            const SizedBox(height: 14),
            InkWell(
              key: const ValueKey('correction_posting_date'),
              onTap: _saving ? null : _pickPostingDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Posting date *',
                  suffixIcon: Icon(LucideIcons.calendar, size: 18),
                ),
                child: Text(_postingDate.formatIso()),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isMobile
                  ? 'Choose the posting date carefully. Closed accounting periods cannot be used.'
                  : 'Choose the posting date carefully. Closed accounting periods cannot be used; closed-period corrections post through an open current period.',
              style: const TextStyle(color: ErpColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
