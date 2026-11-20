import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import 'payment_impact_preview.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../bank_cash/models/owned_account.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../deals/providers/deal_providers.dart';
import '../../parties/providers/party_providers.dart';
import '../providers/payment_providers.dart';

/// Workspace page for recording a receive payment voucher (CT-044).
///
/// Invariants (FN-04 / FN-05):
/// - Exactly one receiving owned bank or cash account.
/// - Mandatory party and positive amount.
/// - Deal reference is OPTIONAL:
///   - If omitted: updates party signed ledger and account balance ONLY, leaving all deal statuses untouched.
///   - If selected: links to the deal and contributes to that deal's collection status.
class ReceivePaymentScreen extends ConsumerStatefulWidget {
  const ReceivePaymentScreen({
    super.key,
    this.preselectedPartyId,
    this.preselectedDealId,
    this.preselectedAccountId,
    this.initialAmount,
  });

  final PartyId? preselectedPartyId;
  final DealId? preselectedDealId;
  final AccountId? preselectedAccountId;
  final PkrAmount? initialAmount;

  /// Opens the page and returns the created [PaymentVoucher] if successful.
  static Future<PaymentVoucher?> open(
    BuildContext context, {
    PartyId? preselectedPartyId,
    DealId? preselectedDealId,
    AccountId? preselectedAccountId,
    PkrAmount? initialAmount,
  }) {
    return ErpWorkflowScreen.open<PaymentVoucher>(
      context,
      routeName: '/payments/receive',

      builder: (ctx) => ReceivePaymentScreen(
        preselectedPartyId: preselectedPartyId,
        preselectedDealId: preselectedDealId,
        preselectedAccountId: preselectedAccountId,
        initialAmount: initialAmount,
      ),
    );
  }

  @override
  ConsumerState<ReceivePaymentScreen> createState() =>
      _ReceivePaymentScreenState();
}

class _ReceivePaymentScreenState extends ConsumerState<ReceivePaymentScreen> {
  final _formKey = GlobalKey<FormState>();

  AccountId? _selectedAccountId;
  PartyId? _selectedPartyId;
  DealId? _selectedDealId;
  late BusinessDate _paymentDate;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.preselectedAccountId;
    _selectedPartyId = widget.preselectedPartyId;
    _selectedDealId = widget.preselectedDealId;
    _paymentDate = BusinessDate.today();

    final initialRupees = widget.initialAmount != null
        ? (widget.initialAmount!.paisa / 100).toStringAsFixed(0)
        : '';
    _amountController = TextEditingController(text: initialRupees);
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paymentDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _paymentDate = BusinessDate(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAccountId == null) {
      ErpToast.warning(
        context,
        title: 'Account Required',
        message: 'Please select a receiving bank or cash account.',
      );
      return;
    }
    if (_selectedPartyId == null) {
      ErpToast.warning(
        context,
        title: 'Party Required',
        message: 'Please select a paying customer/party.',
      );
      return;
    }

    final amountDouble = double.tryParse(_amountController.text.trim()) ?? 0;
    if (amountDouble <= 0) {
      ErpToast.warning(
        context,
        title: 'Invalid Amount',
        message: 'Amount must be greater than zero.',
      );
      return;
    }

    final draft = ReceivePaymentDraft(
      accountId: _selectedAccountId!,
      partyId: _selectedPartyId!,
      dealId: _selectedDealId,
      amount: PkrAmount.fromRupees(amountDouble),
      paymentDate: _paymentDate,
      notes: _notesController.text.trim().isNotEmpty
          ? _notesController.text.trim()
          : null,
    );

    try {
      final voucher = await ref
          .read(receivePaymentControllerProvider.notifier)
          .submitReceivePayment(draft);

      if (mounted) {
        Navigator.of(context).pop(voucher);
        ErpToast.success(
          context,
          title: 'Payment Received',
          message:
              'Payment voucher posted successfully! Received ${draft.amount.formatPkr()}.',
        );
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e is AppFailure ? e.displayMessage : e.toString();
        ErpToast.error(context, title: 'Receipt Failed', message: errorMsg);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(ownedAccountsStreamProvider);
    final partiesAsync = ref.watch(partiesStreamProvider);
    final dealsAsync = ref.watch(dealsStreamProvider);
    final isSubmitting = ref.watch(receivePaymentControllerProvider).isLoading;

    final accounts = accountsAsync.valueOrNull ?? [];
    final parties = partiesAsync.valueOrNull ?? [];
    final deals = dealsAsync.valueOrNull ?? [];

    // Filter candidate deals: if a party is selected, prefer deals with that customer
    final filteredDeals = _selectedPartyId == null
        ? deals
        : deals.where((d) => true).toList(); // Candidate deals

    // Default first account if none selected
    if (_selectedAccountId == null && accounts.isNotEmpty) {
      _selectedAccountId = accounts.first.id;
    }

    final isMobile = MediaQuery.sizeOf(context).width < 600;

    final actionButtons = isMobile
        ? SizedBox(
            width: double.infinity,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ErpColors.amber,
                      foregroundColor: ErpColors.charcoal,
                    ),
                    onPressed: isSubmitting ? null : _submit,
                    icon: isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: ErpColors.charcoal,
                            ),
                          )
                        : const Icon(LucideIcons.check, size: 16),
                    label: Text(
                      isSubmitting ? 'Posting...' : 'Post Receive Voucher',
                    ),
                  ),
                ),
              ],
            ),
          )
        : ErpResponsiveRow(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: isSubmitting
                    ? null
                    : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ErpColors.amber,
                  foregroundColor: ErpColors.charcoal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
                onPressed: isSubmitting ? null : _submit,
                icon: isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ErpColors.charcoal,
                        ),
                      )
                    : const Icon(LucideIcons.check, size: 16),
                label: Text(
                  isSubmitting ? 'Posting...' : 'Post Receive Voucher',
                ),
              ),
            ],
          );

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Receive payment',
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 600;
          return SingleChildScrollView(
            padding: EdgeInsets.all(isCompact ? 16 : 24),
            child: Form(
              key: _formKey,
              child: ErpFormColumns(
                aside: PaymentImpactPreview(
                  receiving: true,
                  amountController: _amountController,
                  partyId: _selectedPartyId,
                  accountId: _selectedAccountId,
                ),
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: ErpColors.navy.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(ErpRadii.small),
                        ),
                        child: const Icon(
                          LucideIcons.arrowDownLeft,
                          color: ErpColors.navy,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Receive Payment Voucher',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: ErpColors.charcoal,
                              ),
                            ),
                            Text(
                              'Record money received from a business party.',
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
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 16),

                  // 1. Receiving Owned Account
                  const Text(
                    'Receiving Account *',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ErpSelectFormField<AccountId>(
                    label: 'Receiving Account',
                    isRequired: true,
                    prefixIcon: LucideIcons.wallet,
                    initialValue:
                        accounts.any((a) => a.id == _selectedAccountId)
                        ? _selectedAccountId
                        : (accounts.isNotEmpty
                              ? accounts.first.id
                              : _selectedAccountId),
                    items: [
                      if (_selectedAccountId != null &&
                          !accounts.any((a) => a.id == _selectedAccountId))
                        ErpSelectItem<AccountId>(
                          value: _selectedAccountId!,
                          label:
                              'Account (${_selectedAccountId!.value.substring(0, 8)}...)',
                        ),
                      ...accounts.map((acc) {
                        final isCash =
                            acc.type == OwnedAccountType.cash ||
                            acc.isSystemCash;
                        return ErpSelectItem<AccountId>(
                          value: acc.id,
                          label:
                              '${acc.label} (${isCash ? "Cash in Hand" : acc.bankName ?? "Bank"})',
                          subtitle: isCash
                              ? 'Cash in Hand'
                              : acc.bankName ?? 'Bank',
                          icon: isCash
                              ? LucideIcons.banknote
                              : LucideIcons.building,
                        );
                      }),
                    ],
                    onChanged: (val) =>
                        setState(() => _selectedAccountId = val),
                    validator: (val) =>
                        val == null ? 'Please select receiving account' : null,
                  ),
                  const SizedBox(height: 16),

                  // 2. Paying Party
                  const Text(
                    'Paying Customer / Party *',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ErpSelectFormField<PartyId>(
                    label: 'Paying Customer',
                    isRequired: true,
                    prefixIcon: LucideIcons.user,
                    searchable: true,
                    initialValue: parties.any((p) => p.id == _selectedPartyId)
                        ? _selectedPartyId
                        : null,
                    items: [
                      if (_selectedPartyId != null &&
                          !parties.any((p) => p.id == _selectedPartyId))
                        ErpSelectItem<PartyId>(
                          value: _selectedPartyId!,
                          label:
                              'Selected Customer (${_selectedPartyId!.value.substring(0, 8)}...)',
                        ),
                      ...parties.map((p) {
                        return ErpSelectItem<PartyId>(
                          value: p.id,
                          label: p.name,
                          subtitle:
                              p.phone ?? (p.isCustomer ? 'Customer' : 'Party'),
                          icon: LucideIcons.user,
                        );
                      }),
                    ],
                    onChanged: (val) => setState(() => _selectedPartyId = val),
                    validator: (val) =>
                        val == null ? 'Please select paying customer' : null,
                  ),
                  const SizedBox(height: 16),

                  // 3. Amount & Date Row
                  ErpResponsiveRow(
                    breakpoint: 480,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Amount (PKR) *',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: ErpColors.charcoal,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _amountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                prefixText: 'Rs  ',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Enter amount';
                                }
                                final parsed = double.tryParse(val.trim());
                                if (parsed == null || parsed <= 0) {
                                  return 'Must be > 0';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Payment Date *',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: ErpColors.charcoal,
                              ),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: isSubmitting ? null : _selectDate,
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(
                                    LucideIcons.calendar,
                                    size: 18,
                                  ),
                                  border: OutlineInputBorder(),
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                ),
                                child: Text(
                                  _paymentDate.toIsoDate(),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 4. Optional Deal Reference
                  const Text(
                    'Deal Reference (Optional)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ErpSelectFormField<DealId?>(
                    label: 'Deal Reference',
                    prefixIcon: LucideIcons.fileText,
                    searchable: true,
                    initialValue: _selectedDealId,
                    items: [
                      const ErpSelectItem<DealId?>(
                        value: null,
                        label: 'No Deal Reference (General Party Balance Only)',
                        subtitle:
                            'Updates party balance only, deal status untouched',
                      ),
                      if (_selectedDealId != null &&
                          !filteredDeals.any((d) => d.id == _selectedDealId))
                        ErpSelectItem<DealId?>(
                          value: _selectedDealId,
                          label:
                              'Deal (${_selectedDealId!.value.substring(0, 8)}...)',
                        ),
                      ...filteredDeals.map((d) {
                        return ErpSelectItem<DealId?>(
                          value: d.id,
                          label: '${d.dealNumber} (${d.status.name})',
                          subtitle: 'Status: ${d.status.name}',
                          icon: LucideIcons.fileText,
                        );
                      }),
                    ],
                    onChanged: (val) => setState(() => _selectedDealId = val),
                  ),
                  const SizedBox(height: 6),
                  // Helper badge explaining FN-04
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _selectedDealId == null
                          ? Colors.blue.shade50
                          : Colors.green.shade50,
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                      border: Border.all(
                        color: _selectedDealId == null
                            ? Colors.blue.shade200
                            : Colors.green.shade200,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _selectedDealId == null
                              ? LucideIcons.info
                              : LucideIcons.checkCircle,
                          size: 14,
                          color: _selectedDealId == null
                              ? Colors.blue.shade800
                              : Colors.green.shade800,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _selectedDealId == null
                                ? 'Unreferenced payment: Updates party balance and account only; no individual deal status is changed.'
                                : 'Deal-referenced payment: Directly links collection to the selected deal.',
                            style: TextStyle(
                              fontSize: 11,
                              color: _selectedDealId == null
                                  ? Colors.blue.shade900
                                  : Colors.green.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 5. Notes / Cheque / Online Ref
                  const Text(
                    'Remarks / Cheque / Transfer Ref',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: ErpColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _notesController,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Cheque #492819 / HBL online transfer',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                  if (!isMobile) ...[const SizedBox(height: 24), actionButtons],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
