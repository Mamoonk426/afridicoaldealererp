import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../parties/providers/party_providers.dart';
import '../../parties/ui/party_form_screen.dart';
import '../providers/expense_providers.dart';

/// Workspace page for recording itemized direct expenses for a coal deal (CT-051).
///
/// Invariants:
/// - Direct expenses attach to a specific deal (freight, loading, unloading, weighbridge, etc.).
/// - Supports "Pay now" (owned bank/cash account) or "Pay later" (on-account payable to transporter or service provider).
/// - Capitalizes to Virtual Coal Inventory if unsold; adjusts COGS if deal is completed (FN-12).
class AddDirectExpenseScreen extends ConsumerStatefulWidget {
  const AddDirectExpenseScreen({
    super.key,
    required this.dealId,
    required this.dealNumber,
    this.preselectedAccountId,
    this.stageForPurchase = false,
    this.initialDate,
  });

  final DealId? dealId;
  final String dealNumber;
  final AccountId? preselectedAccountId;
  final bool stageForPurchase;
  final BusinessDate? initialDate;

  /// Opens the page and returns the created [ExpenseVoucher] if successful.
  static Future<ExpenseVoucher?> open(
    BuildContext context, {
    required DealId dealId,
    required String dealNumber,
    AccountId? preselectedAccountId,
  }) {
    return ErpWorkflowScreen.open<ExpenseVoucher>(
      context,
      routeName: '/deals/${dealId.value}/expenses/new',

      builder: (ctx) => AddDirectExpenseScreen(
        dealId: dealId,
        dealNumber: dealNumber,
        preselectedAccountId: preselectedAccountId,
      ),
    );
  }

  /// Collects a direct paid expense during purchase entry without posting it.
  static Future<ExpenseVoucherDraft?> stage(
    BuildContext context, {
    required BusinessDate purchaseDate,
  }) => ErpWorkflowScreen.open<ExpenseVoucherDraft>(
    context,
    routeName: '/purchases/expenses/new',
    builder: (_) => AddDirectExpenseScreen(
      dealId: null,
      dealNumber: 'new purchase',
      stageForPurchase: true,
      initialDate: purchaseDate,
    ),
  );

  @override
  ConsumerState<AddDirectExpenseScreen> createState() =>
      _AddDirectExpenseScreenState();
}

class _LineItemEntry {
  _LineItemEntry({
    this.category = ExpenseCategory.freight,
    String initialAmount = '',
    String initialNotes = '',
  }) : amountController = TextEditingController(text: initialAmount),
       notesController = TextEditingController(text: initialNotes);

  ExpenseCategory category;
  final TextEditingController amountController;
  final TextEditingController notesController;

  PkrAmount? get parsedAmount {
    final raw = amountController.text.trim().replaceAll(',', '');
    final val = double.tryParse(raw);
    if (val == null || val <= 0) return null;
    return PkrAmount.fromRupees(val);
  }

  void dispose() {
    amountController.dispose();
    notesController.dispose();
  }
}

class _AddDirectExpenseScreenState
    extends ConsumerState<AddDirectExpenseScreen> {
  final _formKey = GlobalKey<FormState>();

  bool _isPayLater = false;
  AccountId? _selectedAccountId;
  PartyId? _selectedPayeeId;
  late BusinessDate _expenseDate;
  late final TextEditingController _descriptionController;
  late final List<_LineItemEntry> _lines;

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.preselectedAccountId;
    _expenseDate = widget.initialDate ?? BusinessDate.today();
    _descriptionController = TextEditingController();
    _lines = [_LineItemEntry(category: ExpenseCategory.freight)];
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  PkrAmount get _totalAmount {
    var totalPaisa = 0;
    for (final line in _lines) {
      final amt = line.parsedAmount;
      if (amt != null) {
        totalPaisa += amt.paisa;
      }
    }
    return PkrAmount.fromPaisa(totalPaisa);
  }

  void _addLine() {
    setState(() {
      _lines.add(_LineItemEntry(category: ExpenseCategory.loading));
    });
  }

  void _removeLine(int index) {
    if (_lines.length <= 1) return;
    setState(() {
      final removed = _lines.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _handleSubmit() async {
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) return;

    if (_isPayLater) {
      if (_selectedPayeeId == null) {
        setState(
          () => _errorMessage =
              'Please select a payee (transporter or service provider).',
        );
        return;
      }
    } else if (_selectedAccountId == null) {
      setState(() => _errorMessage = 'Please select a paying account.');
      return;
    }

    final lineDrafts = <ExpenseLineDraft>[];
    for (var i = 0; i < _lines.length; i++) {
      final line = _lines[i];
      final amount = line.parsedAmount;
      if (amount == null || !amount.isPositive) {
        setState(
          () => _errorMessage =
              'Line #${i + 1} must have an amount greater than zero.',
        );
        return;
      }
      lineDrafts.add(
        ExpenseLineDraft(
          category: line.category,
          amount: amount,
          dealId: widget.dealId,
          notes: line.notesController.text.trim().isEmpty
              ? null
              : line.notesController.text.trim(),
        ),
      );
    }

    setState(() => _isSubmitting = true);

    try {
      final draft = ExpenseVoucherDraft(
        accountId: _isPayLater ? null : _selectedAccountId,
        payeeId: _isPayLater ? _selectedPayeeId : null,
        expenseDate: _expenseDate,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        lines: lineDrafts,
      );

      if (widget.stageForPurchase) {
        if (mounted) Navigator.of(context).pop(draft);
        return;
      }

      final voucher = await ref
          .read(expenseServiceProvider)
          .postDirectExpenseVoucher(draft: draft, dealId: widget.dealId!);

      if (mounted) {
        Navigator.of(context).pop(voucher);
        ErpToast.success(
          context,
          title: _isPayLater ? 'Payable Recorded' : 'Expense Posted',
          message: _isPayLater
              ? 'On-account expense of ${_totalAmount.formatPkr()} added to ${widget.dealNumber}.'
              : 'Direct expense of ${_totalAmount.formatPkr()} added to ${widget.dealNumber}.',
        );
      }
    } on InsufficientFundsFailure catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } on AppFailure catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to post direct expense: $e';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = _isPayLater
        ? null
        : ref.watch(ownedAccountsStreamProvider);
    final payeesAsync = _isPayLater
        ? ref.watch(eligibleExpensePayeesProvider)
        : null;
    final selectedPayee = _selectedPayeeId == null
        ? null
        : payeesAsync?.valueOrNull
              ?.where((p) => p.id == _selectedPayeeId)
              .firstOrNull;
    final isMobile = MediaQuery.sizeOf(context).width < 600;

    final actionButtons = ErpFormActions(
      onCancel: () => Navigator.of(context).pop(),
      onSubmit: _handleSubmit,
      isSubmitting: _isSubmitting,
      submitLabel: widget.stageForPurchase
          ? 'Add to Purchase'
          : 'Post Direct Expense',
    );

    return ErpWorkflowScreen(
      showTitle: false,
      title: widget.stageForPurchase
          ? 'Purchase expense'
          : 'Direct deal expense',
      bottomNavigationBar: isMobile
          ? SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  color: ErpColors.surface,
                  border: Border(top: BorderSide(color: ErpColors.border)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Cost:',
                          style: TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                        Text(
                          _totalAmount.formatPkr(),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: ErpColors.navy,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    actionButtons,
                  ],
                ),
              ),
            )
          : null,
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ErpColors.amber.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.truck,
                      color: ErpColors.amberDark,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add Direct Landed Cost (${widget.dealNumber})',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.stageForPurchase
                              ? 'Saved with the draft; paid only when the purchase is confirmed.'
                              : 'Itemized freight, loading, and landed charges tied to this deal.',
                          style: TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ErpColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                    border: Border.all(
                      color: ErpColors.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.alertCircle,
                        color: ErpColors.error,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: ErpColors.error,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Body (Scrollable)
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Settlement mode toggle: Pay now vs Pay later
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Payment Timing:',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment<bool>(
                                value: false,
                                label: Text('Pay now'),
                                icon: Icon(LucideIcons.wallet, size: 14),
                              ),
                              ButtonSegment<bool>(
                                value: true,
                                label: Text('Pay later'),
                                icon: Icon(LucideIcons.clock, size: 14),
                              ),
                            ],
                            selected: {_isPayLater},
                            onSelectionChanged: (selection) {
                              setState(() {
                                _isPayLater = selection.first;
                                _errorMessage = null;
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Paying Account (Pay now) OR Payee Party (Pay later)
                      if (!_isPayLater)
                        accountsAsync!.when(
                          loading: () => const LinearProgressIndicator(),
                          error: (e, _) => Text(
                            'Error loading accounts: $e',
                            style: const TextStyle(color: ErpColors.error),
                          ),
                          data: (accounts) {
                            final activeAccounts = accounts
                                .where((a) => !a.isArchived)
                                .toList();
                            return _buildAccountField(activeAccounts);
                          },
                        )
                      else ...[
                        payeesAsync!.when(
                          loading: () => const LinearProgressIndicator(),
                          error: (e, _) => Text(
                            'Error loading payees: $e',
                            style: const TextStyle(color: ErpColors.error),
                          ),
                          data: (payees) => _buildPayeeField(payees),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(ErpRadii.small),
                            border: Border.all(color: Colors.amber.shade300),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.clock,
                                size: 16,
                                color: Colors.amber.shade900,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Added to payable: ${selectedPayee?.name ?? 'Select payee'}. No cash moves now.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.amber.shade900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),

                      // Date and Description Row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _buildDateField()),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _descriptionController,
                              decoration: const InputDecoration(
                                labelText: 'Voucher Memo (Optional)',
                                hintText: 'e.g. Primary transport batch',
                                prefixIcon: Icon(
                                  LucideIcons.fileText,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Section Heading
                      ErpResponsiveRow(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Itemized Cost Lines',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _addLine,
                            icon: const Icon(LucideIcons.plus, size: 14),
                            label: const Text('Add Another Cost'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Line items list
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _lines.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, index) => _buildLineCard(index),
                      ),
                    ],
                  ),
                ),
              ),

              if (!isMobile) ...[
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),

                // Footer with Total and Actions
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Direct Expense:',
                          style: TextStyle(
                            fontSize: 12,
                            color: ErpColors.muted,
                          ),
                        ),
                        Text(
                          _totalAmount.formatPkr(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: ErpColors.navy,
                          ),
                        ),
                      ],
                    ),
                    actionButtons,
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountField(List<OwnedAccount> accounts) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ErpSelectFormField<AccountId>(
          initialValue: _selectedAccountId,
          label: 'Paying Bank or Cash Account',
          isRequired: true,
          showFloatingLabel: true,
          prefixIcon: LucideIcons.wallet,
          items: accounts.map((account) {
            final typeLabel = account.type == OwnedAccountType.cash
                ? 'Cash'
                : 'Bank';
            return ErpSelectItem<AccountId>(
              value: account.id,
              label: '${account.label} ($typeLabel)',
              subtitle:
                  account.bankName ??
                  (account.type == OwnedAccountType.cash
                      ? 'Cash Account'
                      : 'Bank Account'),
              icon: account.type == OwnedAccountType.cash
                  ? LucideIcons.banknote
                  : LucideIcons.building,
            );
          }).toList(),
          onChanged: (val) {
            setState(() => _selectedAccountId = val);
          },
          validator: (val) =>
              val == null ? 'Please select a paying account' : null,
        ),
        if (_selectedAccountId != null) ...[
          const SizedBox(height: 6),
          Consumer(
            builder: (context, ref, _) {
              final balAsync = ref.watch(
                accountBalanceProvider(_selectedAccountId!),
              );
              return balAsync.when(
                loading: () => const Text(
                  'Checking balance...',
                  style: TextStyle(fontSize: 12, color: ErpColors.muted),
                ),
                error: (e, _) => Text(
                  'Balance error: $e',
                  style: const TextStyle(fontSize: 12, color: ErpColors.error),
                ),
                data: (bal) => Text(
                  'Available balance: ${bal.currentBalance.formatPkr()}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ErpColors.navy,
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Future<void> _addNewPayee() async {
    final created = await PartyFormScreen.open(
      context,
      defaultSupplier: false,
      defaultCustomer: false,
      defaultServiceProvider: true,
    );
    if (!mounted || created == null) return;
    if (created.isTransporter || created.isServiceProvider) {
      setState(() => _selectedPayeeId = created.id);
    }
  }

  Widget _buildPayeeField(List<Party> payees) {
    final effectiveValue = payees.any((p) => p.id == _selectedPayeeId)
        ? _selectedPayeeId
        : null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ErpSelectFormField<PartyId>(
            key: ValueKey('direct_expense_payee_${payees.length}'),
            initialValue: effectiveValue,
            label: 'Payee (Transporter / Service Provider)',
            isRequired: true,
            showFloatingLabel: true,
            searchable: true,
            prefixIcon: LucideIcons.userCheck,
            items: payees.map((party) {
              final roles = [
                if (party.isTransporter) 'Transporter',
                if (party.isServiceProvider) 'Service provider',
              ].join(' • ');
              return ErpSelectItem<PartyId>(
                value: party.id,
                label: party.name,
                subtitle: roles.isNotEmpty ? roles : 'Eligible Payee',
                icon: LucideIcons.user,
              );
            }).toList(),
            onChanged: (val) => setState(() => _selectedPayeeId = val),
            validator: (val) => _isPayLater && val == null
                ? 'Please select a payee (transporter or service provider)'
                : null,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: OutlinedButton.icon(
            onPressed: _addNewPayee,
            icon: const Icon(LucideIcons.userPlus, size: 15),
            label: const Text('Add new'),
          ),
        ),
      ],
    );
  }

  Widget _buildDateField() {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _expenseDate.toDateTime(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() => _expenseDate = BusinessDate.fromDateTime(picked));
        }
      },
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Expense Effective Date *',
          prefixIcon: Icon(LucideIcons.calendar, size: 18),
        ),
        child: Text(
          _expenseDate.toIsoDate(),
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }

  Widget _buildLineCard(int index) {
    final entry = _lines[index];
    final directCategories = ExpenseCategory.values
        .where((c) => c.isDirectLandedCost)
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;

        final categorySelector = ErpSelectFormField<ExpenseCategory>(
          initialValue: entry.category,
          label: 'Category',
          isRequired: true,
          showFloatingLabel: true,
          items: directCategories.map((cat) {
            return ErpSelectItem<ExpenseCategory>(
              value: cat,
              label: cat.displayName,
              icon: LucideIcons.tag,
            );
          }).toList(),
          onChanged: (cat) {
            if (cat != null) setState(() => entry.category = cat);
          },
        );

        final amountField = TextFormField(
          controller: entry.amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Amount (PKR) *',
            hintText: 'e.g. 50,000',
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
          onChanged: (_) => setState(() {}),
          validator: (val) {
            if (val == null || val.trim().isEmpty) return 'Required';
            final p = double.tryParse(val.trim().replaceAll(',', ''));
            if (p == null || p <= 0) return '> 0';
            return null;
          },
        );

        final notesField = TextFormField(
          controller: entry.notesController,
          decoration: const InputDecoration(
            labelText: 'Remarks / Slip # (Optional)',
            hintText: 'e.g. Bilty #8102',
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
        );

        final deleteButton = _lines.length > 1
            ? IconButton(
                icon: const Icon(
                  LucideIcons.trash2,
                  size: 16,
                  color: ErpColors.error,
                ),
                tooltip: 'Remove Line',
                onPressed: () => _removeLine(index),
              )
            : null;

        if (isMobile) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ErpColors.surfaceLow,
              borderRadius: BorderRadius.circular(ErpRadii.control),
              border: Border.all(color: ErpColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Cost Line #${index + 1}',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.slate,
                      ),
                    ),
                    ?deleteButton,
                  ],
                ),
                const SizedBox(height: 8),
                categorySelector,
                const SizedBox(height: 10),
                amountField,
                const SizedBox(height: 10),
                notesField,
              ],
            ),
          );
        }

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ErpColors.surfaceLow,
            borderRadius: BorderRadius.circular(ErpRadii.control),
            border: Border.all(color: ErpColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: categorySelector),
              const SizedBox(width: 8),
              Expanded(flex: 3, child: amountField),
              const SizedBox(width: 8),
              Expanded(flex: 4, child: notesField),
              if (deleteButton != null) ...[
                const SizedBox(width: 4),
                deleteButton,
              ],
            ],
          ),
        );
      },
    );
  }
}
