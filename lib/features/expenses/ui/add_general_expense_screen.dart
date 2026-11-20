import '../../../core/widgets/erp_components.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../providers/expense_providers.dart';

/// Workspace page for recording itemized paid general operating expenses (CT-052).
///
/// Invariants:
/// - General expenses are operating overhead (rent, utilities, tea, salaries) without deal attribution (FN-12).
/// - Must be Paid immediately upon entry; no Unpaid status or payable (FN-10).
/// - Strictly debits General Operating Expense and credits one paying bank or cash account.
/// - Does not affect Virtual Coal Inventory or deal gross margins.
class AddGeneralExpenseScreen extends ConsumerStatefulWidget {
  const AddGeneralExpenseScreen({super.key});

  static Future<bool?> open(BuildContext context) =>
      ErpWorkflowScreen.open<bool>(
        context,
        routeName: '/expenses/new',
        builder: (_) => const AddGeneralExpenseScreen(),
      );

  @override
  ConsumerState<AddGeneralExpenseScreen> createState() =>
      _AddGeneralExpenseScreenState();
}

class _LineItemForm {
  ExpenseCategory category = ExpenseCategory.officeRent;
  final TextEditingController amountController = TextEditingController();
  final TextEditingController notesController = TextEditingController();

  void dispose() {
    amountController.dispose();
    notesController.dispose();
  }
}

class _AddGeneralExpenseScreenState
    extends ConsumerState<AddGeneralExpenseScreen> {
  final _formKey = GlobalKey<FormState>();

  AccountId? _selectedAccountId;
  BusinessDate _expenseDate = BusinessDate.today();
  final TextEditingController _descController = TextEditingController();

  final List<_LineItemForm> _lines = [];
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _addLine();
  }

  @override
  void dispose() {
    _descController.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _addLine() {
    final line = _LineItemForm();
    line.category = _lines.isEmpty
        ? ExpenseCategory.officeRent
        : ExpenseCategory.generalOverhead;
    line.amountController.addListener(() => setState(() {}));
    setState(() {
      _lines.add(line);
    });
  }

  void _removeLine(int index) {
    if (_lines.length <= 1) return;
    final removed = _lines.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  PkrAmount get _totalAmount {
    var sumRupees = 0.0;
    for (final l in _lines) {
      final val = double.tryParse(l.amountController.text.trim()) ?? 0.0;
      if (val > 0) {
        sumRupees += val;
      }
    }
    return PkrAmount.fromRupees(sumRupees);
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expenseDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() {
        _expenseDate = BusinessDate.fromDateTime(picked);
      });
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedAccountId == null) {
      setState(() {
        _errorMessage = 'Please select a paying bank or cash account.';
      });
      return;
    }

    final total = _totalAmount;
    if (total.paisa <= 0) {
      setState(() {
        _errorMessage = 'Total general expense must be greater than zero.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final lineDrafts = _lines.map((l) {
        final rupees = double.parse(l.amountController.text.trim());
        return ExpenseLineDraft(
          category: l.category,
          amount: PkrAmount.fromRupees(rupees),
          notes: l.notesController.text.trim().isEmpty
              ? null
              : l.notesController.text.trim(),
        );
      }).toList();

      final draft = ExpenseVoucherDraft(
        accountId: _selectedAccountId!,
        expenseDate: _expenseDate,
        description: _descController.text.trim().isEmpty
            ? null
            : _descController.text.trim(),
        lines: lineDrafts,
      );

      final service = ref.read(expenseServiceProvider);
      await service.postGeneralExpenseVoucher(draft: draft);

      if (mounted) {
        Navigator.of(context).pop(true);
        ErpToast.success(
          context,
          title: 'Expense Posted',
          message:
              'Successfully posted general expense voucher (${total.formatPkr()}).',
        );
      }
    } on InsufficientFundsFailure catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } on ValidationFailure catch (e) {
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to post general expense: $e';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(ownedAccountsStreamProvider);
    final isMobile = MediaQuery.sizeOf(context).width < 600;

    final actionButtons = isMobile
        ? SizedBox(
            width: double.infinity,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _handleSubmit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(LucideIcons.check, size: 16),
                    label: Text(
                      _isSubmitting ? 'Posting...' : 'Post General Expense',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ErpColors.navy,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          )
        : Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: _isSubmitting
                    ? null
                    : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _handleSubmit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(LucideIcons.check, size: 16),
                label: Text(
                  _isSubmitting ? 'Posting...' : 'Post General Expense',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: ErpColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
              ),
            ],
          );

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Record expense',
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
                child: actionButtons,
              ),
            )
          : null,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                        color: ErpColors.navy.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.receipt,
                        color: ErpColors.navy,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Record General Expense',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: ErpColors.charcoal,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Itemized operating overhead (rent, utilities, tea, salaries) without deal attribution.',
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
                  const SizedBox(height: 14),
                ],

                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Account & Date row
                    ErpResponsiveRow(
                      breakpoint: 600,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: accountsAsync.when(
                            data: (accounts) => _buildAccountField(accounts),
                            loading: () => const LinearProgressIndicator(),
                            error: (err, _) =>
                                Text('Error loading accounts: $err'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: _buildDateField()),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Description / Memo Field
                    TextFormField(
                      controller: _descController,
                      decoration: const InputDecoration(
                        labelText: 'Overall Memo / Description (Optional)',
                        hintText:
                            'e.g. October utilities and office stationery',
                        prefixIcon: Icon(LucideIcons.fileText, size: 18),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Line items section header
                    ErpResponsiveRow(
                      breakpoint: 600,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Itemized Overhead Lines',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _addLine,
                          icon: const Icon(LucideIcons.plus, size: 14),
                          label: const Text('Add Line'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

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
                          'Total General Expense:',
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
                    if (!isMobile) actionButtons,
                  ],
                ),
              ],
            ),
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
          label: 'Paying Bank / Cash Account',
          isRequired: true,
          showFloatingLabel: true,
          prefixIcon: LucideIcons.wallet,
          items: accounts.map((acc) {
            final typeLabel = acc.type == OwnedAccountType.cash
                ? 'Cash'
                : 'Bank';
            return ErpSelectItem<AccountId>(
              value: acc.id,
              label: '${acc.label} ($typeLabel)',
              subtitle:
                  acc.bankName ??
                  (acc.type == OwnedAccountType.cash
                      ? 'Cash Account'
                      : 'Bank Account'),
              icon: acc.type == OwnedAccountType.cash
                  ? LucideIcons.banknote
                  : LucideIcons.building,
            );
          }).toList(),
          onChanged: (val) {
            setState(() {
              _selectedAccountId = val;
            });
          },
          validator: (val) =>
              val == null ? 'Please select paying account' : null,
        ),
        if (_selectedAccountId != null) ...[
          const SizedBox(height: 4),
          Consumer(
            builder: (context, ref, _) {
              final balanceAsync = ref.watch(
                accountBalanceProvider(_selectedAccountId!),
              );
              return balanceAsync.when(
                data: (bal) => Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    'Available balance: ${bal.currentBalance.formatPkr()}',
                    style: TextStyle(
                      fontSize: 12,
                      color: bal.currentBalance.paisa < _totalAmount.paisa
                          ? ErpColors.error
                          : ErpColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildDateField() {
    return InkWell(
      onTap: _selectDate,
      borderRadius: BorderRadius.circular(ErpRadii.control),
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Expense Date *',
          prefixIcon: Icon(LucideIcons.calendar, size: 18),
        ),
        child: Text(
          _expenseDate.formatHuman(),
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }

  Widget _buildLineCard(int index) {
    final line = _lines[index];
    final generalCats = ExpenseCategory.generalCategories;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ErpColors.canvas,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(color: ErpColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Line #${index + 1}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: ErpColors.navy,
                ),
              ),
              const Spacer(),
              if (_lines.length > 1)
                IconButton(
                  icon: const Icon(
                    LucideIcons.trash2,
                    size: 16,
                    color: ErpColors.error,
                  ),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove line',
                  onPressed: () => _removeLine(index),
                ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final isMobile = constraints.maxWidth < 600;

              final categoryField = ErpSelectFormField<ExpenseCategory>(
                initialValue: line.category,
                label: 'Expense Category',
                isRequired: true,
                showFloatingLabel: true,
                items: generalCats.map((cat) {
                  return ErpSelectItem<ExpenseCategory>(
                    value: cat,
                    label: cat.displayName,
                    icon: LucideIcons.tag,
                  );
                }).toList(),
                onChanged: (cat) {
                  if (cat != null) {
                    setState(() {
                      line.category = cat;
                    });
                  }
                },
              );

              final amountField = TextFormField(
                controller: line.amountController,
                keyboardType: const TextInputKeypadNumberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Amount (PKR) *',
                  hintText: '0',
                  isDense: true,
                  prefixText: 'Rs ',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Required';
                  }
                  final num = double.tryParse(val.trim());
                  if (num == null || num <= 0) {
                    return '> 0';
                  }
                  return null;
                },
              );

              if (isMobile) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    categoryField,
                    const SizedBox(height: 10),
                    amountField,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: categoryField),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: amountField),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          // Notes for this line
          TextFormField(
            controller: line.notesController,
            decoration: const InputDecoration(
              labelText: 'Line Notes / Remarks (Optional)',
              hintText: 'e.g. October office electricity bill paid via cash',
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }
}

class TextInputKeypadNumberWithOptions extends TextInputType {
  const TextInputKeypadNumberWithOptions({bool decimal = false})
    : super.numberWithOptions(decimal: decimal);
}
