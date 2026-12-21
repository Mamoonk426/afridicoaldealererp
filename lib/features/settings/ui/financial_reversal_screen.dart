import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/accounting/financial_reversal_providers.dart';
import '../../../core/accounting/journal_draft.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../corrections/ui/transaction_correction_action.dart';

enum ReversalMode { pureReversal, reissueCorrection }

/// Financial Reversal & Reissue Workflow Dialog (CT-056 / INV-04).
///
/// Invariants:
/// - Immutable original: Posted journals are NEVER edited or deleted in-place.
/// - Posts compensating inverse legs and optional corrected replacement legs.
/// - Closed periods are never altered; reversals for closed periods post in the current open period.
/// - Requires mandatory audit reason, tracking actor and device.
class FinancialReversalScreen extends ConsumerStatefulWidget {
  const FinancialReversalScreen({super.key, this.initialEntryId});

  final JournalEntryId? initialEntryId;

  static Future<bool?> open(
    BuildContext context, {
    JournalEntryId? initialEntryId,
  }) {
    return ErpWorkflowScreen.open<bool>(
      context,
      routeName: '/settings/reversals',

      builder: (_) => FinancialReversalScreen(initialEntryId: initialEntryId),
    );
  }

  @override
  ConsumerState<FinancialReversalScreen> createState() =>
      _FinancialReversalScreenState();
}

class _FinancialReversalScreenState
    extends ConsumerState<FinancialReversalScreen> {
  final _formKey = GlobalKey<FormState>();

  JournalEntry? _selectedEntry;
  FinancialReversalImpact? _impact;
  bool _isOriginalPeriodClosed = false;

  ReversalMode _mode = ReversalMode.pureReversal;

  // Replacement inputs (for reissueCorrection mode)
  final TextEditingController _replacementAmountController =
      TextEditingController();
  AccountType _debitType = AccountType.expense;
  AccountType _creditType = AccountType.asset;

  // Audit inputs
  final TextEditingController _reasonController = TextEditingController();
  BusinessDate _postingDate = BusinessDate.today();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _replacementAmountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _onEntrySelected(JournalEntry? entry) async {
    if (entry == null) {
      setState(() {
        _selectedEntry = null;
        _impact = null;
        _isOriginalPeriodClosed = false;
      });
      return;
    }

    final service = ref.read(financialReversalServiceProvider);
    final isClosed = await service.isEntryPeriodClosed(entry);
    final impact = await service.getReversalImpact(entry);
    final origDate = BusinessDate.parse(entry.accountingDate);

    setState(() {
      _selectedEntry = entry;
      _impact = impact;
      _isOriginalPeriodClosed = isClosed;
      if (impact.affectsDeal) {
        _mode = ReversalMode.pureReversal;
      }
      // If period is closed, must post in today's open period; otherwise default to original date
      _postingDate = isClosed ? BusinessDate.today() : origDate;
      _errorMessage = null;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedEntry == null) {
      setState(
        () =>
            _errorMessage = 'Please select a posted journal entry to reverse.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final service = ref.read(financialReversalServiceProvider);

      JournalEntryDraft? replacement;
      if (_mode == ReversalMode.reissueCorrection) {
        final amountNum =
            double.tryParse(_replacementAmountController.text.trim()) ?? 0.0;
        final pkrAmount = PkrAmount.fromRupees(amountNum);

        replacement = JournalEntryDraft(
          memo: 'Corrected replacement: ${_reasonController.text.trim()}',
          lines: [
            JournalLineDraft.debit(
              accountType: _debitType,
              amount: pkrAmount,
              memo: 'Replacement debit (${_debitType.name})',
            ),
            JournalLineDraft.credit(
              accountType: _creditType,
              amount: pkrAmount,
              memo: 'Replacement credit (${_creditType.name})',
            ),
          ],
        );
      }

      final request = FinancialReversalRequest(
        originalEntryId: JournalEntryId(_selectedEntry!.id),
        reason: _reasonController.text.trim(),
        replacement: replacement,
        postingDate: _postingDate,
      );

      final result = await service.reverseAndReissue(request);

      if (mounted) {
        final adjustmentNote = result.isClosedPeriodAdjustment
            ? ' (posted in open period ${result.postingDate.formatIso()} per closed-month policy)'
            : '';
        if (result.warning != null && result.warning!.isNotEmpty) {
          await showDialog<void>(
            context: context,
            builder: (dialogCtx) => AlertDialog(
              icon: const Icon(
                LucideIcons.alertTriangle,
                color: ErpColors.warning,
                size: 28,
              ),
              title: Text(
                result.hasReplacement
                    ? 'Reversal & Reissue Posted — Advance Notice'
                    : 'Reversal Posted — Advance Notice',
              ),
              content: Text('${result.warning!}$adjustmentNote'),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
          if (!mounted) return;
          Navigator.of(context).pop(true);
          ErpToast.warning(
            context,
            title: result.hasReplacement
                ? 'Reversal & Reissue Posted'
                : 'Reversal Posted',
            message: '${result.warning!}$adjustmentNote',
            duration: const Duration(seconds: 6),
          );
        } else {
          Navigator.of(context).pop(true);
          ErpToast.success(
            context,
            title: result.hasReplacement
                ? 'Reversal & Reissue Posted'
                : 'Reversal Posted',
            message:
                'Financial ${result.hasReplacement ? 'reversal and reissue' : 'reversal'} posted successfully$adjustmentNote.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final errText = e is AppFailure
            ? e.message
            : (e is ArgumentError
                  ? e.message.toString()
                  : 'Failed to post financial reversal: $e');
        setState(() {
          _isSubmitting = false;
          _errorMessage = errText;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reversibleEntriesAsync = ref.watch(
      reversibleJournalEntriesStreamProvider,
    );

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Financial reversal',
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              const Row(
                children: [
                  Icon(LucideIcons.rotateCcw, color: ErpColors.navy, size: 24),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Financial Reversal / Reissue',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Record a linked reversal while preserving the original transaction and closed-period reports.',
                style: TextStyle(fontSize: 13, color: ErpColors.muted),
              ),
              const Divider(height: 24),
              OutlinedButton.icon(
                key: const ValueKey('reverse_complete_deal'),
                onPressed: _isSubmitting
                    ? null
                    : () async {
                        final changed = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => const CompleteDealReversalScreen(),
                          ),
                        );
                        if (changed == true && context.mounted && mounted) {
                          ref.invalidate(
                            reversibleJournalEntriesStreamProvider,
                          );
                          Navigator.of(context).pop(true);
                        }
                      },
                icon: const Icon(LucideIcons.rotateCcw),
                label: const Text('Reverse Complete Deal'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Cancel a whole deal, including its linked payments and expenses.',
                style: TextStyle(fontSize: 13, color: ErpColors.muted),
              ),
              const Divider(height: 32),
              const Text(
                'Reverse Single Transaction',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ErpColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(ErpRadii.small),
                    border: Border.all(
                      color: ErpColors.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.alertTriangle,
                        color: ErpColors.error,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: ErpColors.error,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 1. Original Journal Entry Selector
              reversibleEntriesAsync.when(
                data: (entries) {
                  if (entries.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: ErpColors.surfaceLow,
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(color: ErpColors.border),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            LucideIcons.info,
                            color: ErpColors.info,
                            size: 20,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'No reversible posted journal entries found. Either all entries have already been reversed or no entries have been posted.',
                              style: TextStyle(
                                fontSize: 13,
                                color: ErpColors.charcoal,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  // Auto-select initial if provided
                  if (_selectedEntry == null && widget.initialEntryId != null) {
                    final match = entries
                        .where((e) => e.id == widget.initialEntryId!.value)
                        .firstOrNull;
                    if (match != null) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _onEntrySelected(match);
                      });
                    }
                  }

                  return ErpSelectFormField<JournalEntry>(
                    initialValue: _selectedEntry,
                    label: 'Select Posted Journal Entry to Reverse *',
                    isRequired: true,
                    showFloatingLabel: true,
                    prefixIcon: LucideIcons.fileSpreadsheet,
                    enabled: !_isSubmitting,
                    items: entries.map((e) {
                      final desc = e.memo != null && e.memo!.isNotEmpty
                          ? e.memo!
                          : 'Op: ${e.operationId.substring(0, 8)}...';
                      return ErpSelectItem<JournalEntry>(
                        value: e,
                        label: '${e.accountingDate} • $desc',
                        subtitle: 'Entry #${e.id}',
                        icon: LucideIcons.fileSpreadsheet,
                      );
                    }).toList(),
                    onChanged: _isSubmitting ? null : _onEntrySelected,
                    validator: (val) => val == null
                        ? 'Please select a posted journal entry.'
                        : null,
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Error loading journal entries: $e'),
              ),
              const SizedBox(height: 16),

              // 2. Original Entry Detail & Period Status
              if (_selectedEntry != null) ...[
                _buildOriginalEntryDetails(_selectedEntry!),
                if (_impact?.affectsDeal == true) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ErpColors.errorSurface,
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                      border: Border.all(
                        color: ErpColors.error.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          LucideIcons.rotateCcw,
                          color: ErpColors.error,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _impact!.type == ReversalDomainType.sale
                                ? 'Cancel this sale and return the coal to Pending Sales. The original purchase stays active.'
                                : 'Cancel this purchase and mark the deal Reversed. Linked records may require Complete Deal Reversal.',
                            style: const TextStyle(
                              color: ErpColors.error,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
              ],

              // 3. Workflow Mode Selector
              const Text(
                'Reversal Workflow Mode',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 8),
              SegmentedButton<ReversalMode>(
                segments: [
                  const ButtonSegment(
                    value: ReversalMode.pureReversal,
                    label: Text('Full Cancellation (Inverse Only)'),
                    icon: Icon(LucideIcons.undo2, size: 16),
                  ),
                  ButtonSegment(
                    value: ReversalMode.reissueCorrection,
                    label: Text('Reissue Correction (Inverse + Replacement)'),
                    icon: Icon(LucideIcons.refreshCw, size: 16),
                    enabled: _impact?.affectsDeal != true,
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: _isSubmitting
                    ? null
                    : (newSet) => setState(() => _mode = newSet.first),
              ),
              const SizedBox(height: 16),

              // 4. Replacement Fields (if Reissue mode)
              if (_mode == ReversalMode.reissueCorrection) ...[
                _buildReplacementSection(),
                const SizedBox(height: 16),
              ],

              // 5. Mandatory Audit Reason
              TextFormField(
                controller: _reasonController,
                decoration: const InputDecoration(
                  labelText: 'Reversal Reason / Audit Note *',
                  hintText: 'e.g. Check returned unpaid; Bounced cheque reversal with customer notice',
                  prefixIcon: Icon(LucideIcons.messageSquare, size: 18),
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Reversal reason is strictly mandatory for financial audit trails.';
                  }
                  if (val.trim().length < 5) {
                    return 'Please provide a clear reason (at least 5 characters).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 6. Posting Date with Closed Period Warning
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Correction Accounting Date',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _postingDate.formatHuman(),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: ErpColors.charcoal,
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: _isSubmitting ? null : _selectDate,
                    icon: const Icon(LucideIcons.calendar, size: 16),
                    label: const Text('Change Date'),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Actions Footer
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _submit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(LucideIcons.checkCheck, size: 16),
                    label: Text(
                      _isSubmitting
                          ? 'Posting...'
                          : _mode == ReversalMode.pureReversal
                          ? 'Post Reversal Voucher'
                          : 'Post Reversal & Reissue',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ErpColors.navy,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOriginalEntryDetails(JournalEntry entry) {
    final linesAsync = ref.watch(
      journalLinesStreamProvider(JournalEntryId(entry.id)),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ErpColors.surfaceLow,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: ErpColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Closed Period Banner
          if (_isOriginalPeriodClosed) ...[
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: ErpColors.amberSurface,
                borderRadius: BorderRadius.circular(ErpRadii.small),
                border: Border.all(
                  color: ErpColors.amber.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.lock,
                    color: ErpColors.amberDark,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Original month (${entry.accountingDate.substring(0, 7)}) is CLOSED. '
                      'Reversal will post in the current open period (${_postingDate.formatIso()}). Closed reports remain unchanged.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ErpColors.amberDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: ErpColors.successSurface,
                borderRadius: BorderRadius.circular(ErpRadii.small),
                border: Border.all(
                  color: ErpColors.success.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.calendarCheck,
                    color: ErpColors.success,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Original month (${entry.accountingDate.substring(0, 7)}) is OPEN. Reversal can post with original date.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ErpColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          Text(
            'Original Entry: ${entry.memo ?? 'General Transaction'}',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: ErpColors.charcoal,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Posted Lines to be Inversed:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: ErpColors.muted,
            ),
          ),
          const SizedBox(height: 6),

          linesAsync.when(
            data: (lines) {
              if (lines.isEmpty) {
                return const Text('No posted lines found for this entry.');
              }
              return Column(
                children: lines.map((line) {
                  final isDebit = line.debitPaisa > 0;
                  final amount = isDebit
                      ? PkrAmount.fromPaisa(line.debitPaisa)
                      : PkrAmount.fromPaisa(line.creditPaisa);

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${isDebit ? 'DR' : 'CR'} • ${line.accountType.toUpperCase()} ${line.memo != null ? '(${line.memo})' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDebit ? ErpColors.navy : ErpColors.slate,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          amount.formatPkr(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.charcoal,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Error loading lines: $e'),
          ),
        ],
      ),
    );
  }

  Widget _buildReplacementSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ErpColors.surfaceLow,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: ErpColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.pencilLine, size: 16, color: ErpColors.navy),
              SizedBox(width: 6),
              Text(
                'Corrected Replacement Details',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: ErpColors.charcoal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _replacementAmountController,
            decoration: const InputDecoration(
              labelText: 'Corrected Amount (PKR) *',
              hintText: 'e.g. 5000',
              prefixText: 'PKR ',
              prefixIcon: Icon(LucideIcons.banknote, size: 18),
              border: OutlineInputBorder(),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            validator: (val) {
              if (_mode != ReversalMode.reissueCorrection) return null;
              if (val == null || val.trim().isEmpty) {
                return 'Please enter the corrected replacement amount.';
              }
              final num = double.tryParse(val.trim());
              if (num == null || num <= 0) {
                return 'Please enter a valid positive number.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<AccountType>(
                  initialValue: _debitType,
                  decoration: const InputDecoration(
                    labelText: 'Replacement Debit *',
                    border: OutlineInputBorder(),
                  ),
                  items: AccountType.values.map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(type.name.toUpperCase()),
                    );
                  }).toList(),
                  onChanged: _isSubmitting
                      ? null
                      : (val) => setState(() => _debitType = val!),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<AccountType>(
                  initialValue: _creditType,
                  decoration: const InputDecoration(
                    labelText: 'Replacement Credit *',
                    border: OutlineInputBorder(),
                  ),
                  items: AccountType.values.map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(type.name.toUpperCase()),
                    );
                  }).toList(),
                  onChanged: _isSubmitting
                      ? null
                      : (val) => setState(() => _creditType = val!),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _postingDate.toDateTime(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        _postingDate = BusinessDate.fromDateTime(picked);
      });
    }
  }
}

/// Separate, simple-English workflow for cancelling the entire recorded deal.
class CompleteDealReversalScreen extends ConsumerStatefulWidget {
  const CompleteDealReversalScreen({super.key, this.initialDealId});

  final DealId? initialDealId;

  @override
  ConsumerState<CompleteDealReversalScreen> createState() =>
      _CompleteDealReversalScreenState();
}

class _CompleteDealReversalScreenState
    extends ConsumerState<CompleteDealReversalScreen> {
  final _reason = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  late String? _dealId = widget.initialDealId?.value;
  BusinessDate _date = BusinessDate.today();
  bool _cashConfirmed = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _confirm(CompleteDealReversalPreview preview) async {
    if (_saving ||
        !_formKey.currentState!.validate() ||
        (preview.hasCashMovements && !_cashConfirmed)) {
      return;
    }
    final id = _dealId;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel this entire deal?'),
        content: Text(
          '${preview.dealNumber}: ${preview.entries.length} transactions will be reversed. '
          'The original records will stay in history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep Deal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: ErpColors.error),
            child: const Text('Reverse Deal'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(financialReversalServiceProvider)
          .reverseCompleteDeal(
            dealId: DealId(id),
            reason: _reason.text.trim(),
            postingDate: _date,
            reviewedEntryIds: preview.entries.map((entry) => entry.id).toSet(),
            cashMovementsConfirmed: _cashConfirmed,
          );
      if (!mounted) return;
      ref.invalidate(completeDealReversalCandidatesProvider);
      ErpToast.success(
        context,
        title: 'Deal Reversed',
        message: 'The complete deal was cancelled.',
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is AppFailure
            ? error.message
            : 'Could not reverse this deal: $error';
      });
      ref.invalidate(completeDealReversalPreviewProvider(DealId(id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidates = ref.watch(completeDealReversalCandidatesProvider);
    final id = _dealId;
    final previewAsync = id == null
        ? null
        : ref.watch(completeDealReversalPreviewProvider(DealId(id)));
    final preview = previewAsync?.valueOrNull;
    return ErpWorkflowScreen(
      title: 'Reverse Complete Deal',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Cancel the whole deal. Purchase, sale, linked payments and expenses will be checked.',
              ),
              const SizedBox(height: 20),
              candidates.when(
                data: (deals) => deals.isEmpty
                    ? const Text('No deals available to cancel.')
                    : DropdownButtonFormField<String>(
                        key: const ValueKey('complete_reversal_deal_selector'),
                        initialValue: deals.any((deal) => deal.id == id)
                            ? id
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Select Deal',
                        ),
                        items: [
                          for (final deal in deals)
                            DropdownMenuItem(
                              value: deal.id,
                              child: Text(
                                '${deal.dealNumber} — ${deal.status == "reversed"
                                    ? "Previously corrected"
                                    : deal.status == "completed"
                                    ? "Completed"
                                    : "Sale pending"}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _saving
                            ? null
                            : (value) {
                                setState(() {
                                  _dealId = value;
                                  _cashConfirmed = false;
                                  _error = null;
                                });
                                if (value != null) {
                                  ref.invalidate(
                                    completeDealReversalPreviewProvider(
                                      DealId(value),
                                    ),
                                  );
                                }
                              },
                      ),
                loading: () => const LinearProgressIndicator(),
                error: (error, _) => const Text('Could not load deals.'),
              ),
              if (previewAsync != null) ...[
                const SizedBox(height: 20),
                previewAsync.when(
                  data: (plan) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Transactions to Reverse',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final description in plan.descriptions)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text('• $description'),
                            ),
                          const Divider(),
                          const Text(
                            'The deal will be marked Reversed and removed from unsold coal.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  loading: () => const LinearProgressIndicator(),
                  error: (error, _) => Text(
                    error is AppFailure
                        ? error.message
                        : 'Unable to review this deal.',
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _reason,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Reason for Cancellation',
                  hintText: 'Why are you cancelling the deal?',
                ),
                maxLines: 2,
                validator: (value) => (value ?? '').trim().length < 5
                    ? 'Enter a clear reason.'
                    : null,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _saving
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _date.toDateTime(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null && mounted) {
                          setState(
                            () => _date = BusinessDate.fromDateTime(picked),
                          );
                        }
                      },
                icon: const Icon(LucideIcons.calendar),
                label: Text('Correction Date: ${_date.formatHuman()}'),
              ),
              if (preview?.hasCashMovements == true)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _cashConfirmed,
                  onChanged: _saving
                      ? null
                      : (value) =>
                            setState(() => _cashConfirmed = value == true),
                  title: const Text(
                    'Linked payments were entered by mistake or the money was returned.',
                  ),
                  subtitle: const Text(
                    'This action does not actually send or return money.',
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: ErpColors.error),
                  ),
                ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  key: const ValueKey('confirm_complete_deal_reversal'),
                  onPressed:
                      _saving ||
                          preview == null ||
                          previewAsync!.isLoading ||
                          (preview.hasCashMovements && !_cashConfirmed)
                      ? null
                      : () => _confirm(preview),
                  style: FilledButton.styleFrom(
                    backgroundColor: ErpColors.error,
                  ),
                  icon: const Icon(LucideIcons.rotateCcw),
                  label: Text(
                    _saving ? 'Reversing...' : 'Reverse Complete Deal',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Contextual whole-deal action, available only while a posted purchase remains.
class ReverseDealAction extends ConsumerWidget {
  const ReverseDealAction({
    super.key,
    required this.dealId,
    this.compact = false,
  });

  final DealId dealId;
  final bool compact;

  static Future<void> open(BuildContext context, DealId dealId) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CompleteDealReversalScreen(initialDealId: dealId),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deals = ref.watch(completeDealReversalCandidatesProvider).valueOrNull;
    if (deals == null || !deals.any((deal) => deal.id == dealId.value)) {
      return const SizedBox.shrink();
    }
    void onPressed() => open(context, dealId);
    if (compact) {
      return IconButton(
        tooltip: 'Reverse Complete Deal',
        icon: const Icon(
          LucideIcons.rotateCcw,
          size: 18,
          color: ErpColors.error,
        ),
        onPressed: onPressed,
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(LucideIcons.rotateCcw, size: 16),
      style: OutlinedButton.styleFrom(foregroundColor: ErpColors.error),
      label: const Text('Reverse Deal'),
    );
  }
}

/// The same journal reversal service is used from both ledgers and vouchers.
/// Exact journal/operation IDs are used, never a memo or amount search.
class ReverseTransactionAction extends ConsumerWidget {
  const ReverseTransactionAction({
    super.key,
    this.entryId,
    this.operationId,
    this.compact = false,
  }) : assert(entryId != null || operationId != null);

  final String? entryId;
  final String? operationId;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref
        .watch(reversibleJournalEntriesStreamProvider)
        .valueOrNull;
    final entry = entries
        ?.where(
          (row) => entryId != null
              ? row.id == entryId
              : row.operationId == operationId,
        )
        .firstOrNull;
    if (entry == null) return const SizedBox.shrink();
    final impact = ref
        .watch(contextualReversalImpactProvider(entry.id))
        .valueOrNull;
    if (impact == null) return const SizedBox.shrink();
    // Payment vouchers, owner drawings and expense vouchers use the atomic
    // correction-history/outbox workflow. This includes an expense attributed
    // to one deal; mixed-deal expense vouchers are rejected by the contextual
    // impact resolver before this action can be reached.
    if (shouldUseAtomicTransactionCorrection(
      impact.type,
      dealId: impact.dealId,
    )) {
      return TransactionCorrectionAction(
        operationId: entry.operationId,
        compact: compact,
      );
    }
    // Purchases must use the complete-deal workflow rather than inadvertently
    // stranding inventory or linked costs on a reversed deal.
    if (impact.type == ReversalDomainType.purchase && impact.dealId != null) {
      return ReverseDealAction(
        dealId: DealId(impact.dealId!),
        compact: compact,
      );
    }
    // Never expose unclassified journals (opening balances, shortage etc.)
    // as casual cash reversal actions.
    if (impact.type == ReversalDomainType.journalOnly) {
      return const SizedBox.shrink();
    }
    final isSale = impact.type == ReversalDomainType.sale;
    Future<void> onPressed() async {
      final warning = await showDialog<String?>(
        context: context,
        builder: (_) => _ContextualReversalDialog(entry: entry, isSale: isSale),
      );
      if (warning != null && warning.isNotEmpty && context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            icon: const Icon(
              LucideIcons.alertTriangle,
              color: ErpColors.warning,
              size: 28,
            ),
            title: const Text('Reversal Warning — Advance Notice'),
            content: Text(warning),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        if (context.mounted) {
          ErpToast.warning(
            context,
            title: 'Reversal Warning',
            message: warning,
            duration: const Duration(seconds: 6),
          );
        }
      }
    }

    if (compact) {
      return IconButton(
        tooltip: isSale ? 'Cancel Sale' : 'Reverse Transaction',
        icon: const Icon(
          LucideIcons.rotateCcw,
          size: 18,
          color: ErpColors.error,
        ),
        onPressed: onPressed,
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(LucideIcons.rotateCcw, size: 16),
      style: OutlinedButton.styleFrom(foregroundColor: ErpColors.error),
      label: Text(isSale ? 'Cancel Sale' : 'Reverse Transaction'),
    );
  }
}

class _ContextualReversalDialog extends ConsumerStatefulWidget {
  const _ContextualReversalDialog({required this.entry, this.isSale = false});
  final JournalEntry entry;
  final bool isSale;

  @override
  ConsumerState<_ContextualReversalDialog> createState() =>
      _ContextualReversalDialogState();
}

class _ContextualReversalDialogState
    extends ConsumerState<_ContextualReversalDialog> {
  final _reason = TextEditingController();
  bool _confirmed = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving ||
        (!widget.isSale && !_confirmed) ||
        _reason.text.trim().length < 5) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(financialReversalServiceProvider)
          .reverseAndReissue(
            FinancialReversalRequest(
              originalEntryId: JournalEntryId(widget.entry.id),
              reason: _reason.text.trim(),
            ),
          );
      if (!mounted) return;
      ref.invalidate(reversibleJournalEntriesStreamProvider);
      ref.invalidate(completeDealReversalCandidatesProvider);
      Navigator.of(context).pop(result.warning);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is AppFailure
            ? error.message
            : 'Could not reverse this transaction.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.isSale ? 'Cancel Sale?' : 'Reverse Transaction?'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.entry.memo ?? 'Selected transaction'),
              Text('Date: ${widget.entry.accountingDate}'),
              const SizedBox(height: 12),
              Text(
                widget.isSale
                    ? 'The coal will return to Pending Sales. The purchase and supplier balance will remain unchanged.'
                    : 'The original record will stay in history. The accounts will be corrected.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reason,
                enabled: !_saving,
                maxLines: 2,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Reason for Reversal',
                ),
              ),
              if (!widget.isSale)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _confirmed,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _confirmed = value == true),
                  title: const Text(
                    'The money was returned or this transaction was entered by mistake.',
                  ),
                  subtitle: const Text('This does not move real money.'),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: ErpColors.error)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed:
              _saving ||
                  (!widget.isSale && !_confirmed) ||
                  _reason.text.trim().length < 5
              ? null
              : _submit,
          style: FilledButton.styleFrom(backgroundColor: ErpColors.error),
          child: Text(
            _saving
                ? 'Reversing...'
                : widget.isSale
                ? 'Cancel Sale'
                : 'Reverse',
          ),
        ),
      ],
    );
  }
}

/// Sale-specific entry point for the Buy & Sell tab, using the exact sale ID.
class CancelSaleAction extends ConsumerWidget {
  const CancelSaleAction({super.key, required this.saleId});
  final SaleId saleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entryId = ref.watch(saleReversalEntryIdProvider(saleId)).valueOrNull;
    if (entryId == null) return const SizedBox.shrink();
    return ReverseTransactionAction(entryId: entryId);
  }
}
