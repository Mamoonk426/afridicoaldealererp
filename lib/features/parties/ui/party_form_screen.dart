import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../providers/party_providers.dart';

/// Workspace page for creating or updating a unified trading party (CT-022 / CT-023).
class PartyFormScreen extends ConsumerStatefulWidget {
  const PartyFormScreen({
    super.key,
    this.party,
    this.defaultSupplier = true,
    this.defaultCustomer = true,
    this.defaultTransporter = false,
    this.defaultMiner = false,
    this.defaultServiceProvider = false,
  });

  final Party? party;
  final bool defaultSupplier;
  final bool defaultCustomer;
  final bool defaultTransporter;
  final bool defaultMiner;
  final bool defaultServiceProvider;

  static Future<Party?> open(
    BuildContext context, {
    Party? party,
    bool defaultSupplier = true,
    bool defaultCustomer = true,
    bool defaultTransporter = false,
    bool defaultMiner = false,
    bool defaultServiceProvider = false,
  }) {
    return ErpWorkflowScreen.open<Party>(
      context,
      routeName: party == null
          ? '/parties/new'
          : '/parties/${party.id.value}/edit',
      builder: (_) => PartyFormScreen(
        party: party,
        defaultSupplier: defaultSupplier,
        defaultCustomer: defaultCustomer,
        defaultTransporter: defaultTransporter,
        defaultMiner: defaultMiner,
        defaultServiceProvider: defaultServiceProvider,
      ),
    );
  }

  @override
  ConsumerState<PartyFormScreen> createState() => _PartyFormScreenState();
}

class _PartyFormScreenState extends ConsumerState<PartyFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    final p = widget.party;
    _nameController = TextEditingController(text: p?.name ?? '');
    _phoneController = TextEditingController(text: p?.phone ?? '');
    _emailController = TextEditingController(text: p?.email ?? '');
    _addressController = TextEditingController(text: p?.address ?? '');
    _notesController = TextEditingController(text: p?.notes ?? '');

    Future<void>.microtask(() {
      if (mounted) {
        ref
            .read(partyFormControllerProvider.notifier)
            .initialize(
              p,
              defaultSupplier: widget.defaultSupplier,
              defaultCustomer: widget.defaultCustomer,
              defaultTransporter: widget.defaultTransporter,
              defaultMiner: widget.defaultMiner,
              defaultServiceProvider: widget.defaultServiceProvider,
            );
      }
    });

    _nameController.addListener(_onNameChanged);
  }

  void _onNameChanged() {
    ref
        .read(partyFormControllerProvider.notifier)
        .searchPotentialDuplicates(
          _nameController.text,
          excluding: widget.party,
        );
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final savedParty = await ref
        .read(partyFormControllerProvider.notifier)
        .submitAndReturn(
          existingParty: widget.party,
          name: _nameController.text,
          phone: _phoneController.text,
          email: _emailController.text,
          address: _addressController.text,
          notes: _notesController.text,
        );
    if (!mounted) return;
    if (savedParty != null) {
      Navigator.of(context).pop(savedParty);
      ErpToast.success(
        context,
        title: widget.party == null ? 'Party Created' : 'Party Updated',
        message: widget.party == null
            ? 'Party created successfully.'
            : 'Party updated successfully.',
      );
    } else {
      final error = ref.read(partyFormControllerProvider).errorMessage;
      if (error != null) {
        ErpToast.error(context, title: 'Error', message: error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(partyFormControllerProvider);
    final isEditing = widget.party != null;
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    final actionButtons = ErpFormActions(
      onCancel: () => Navigator.of(context).pop(),
      onSubmit: _submit,
      isSubmitting: formState.isSubmitting,
      submitLabel: isEditing ? 'Save Changes' : 'Create Party',
    );

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Party details',
      bottomNavigationBar: isCompact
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
        padding: EdgeInsets.all(isCompact ? 16 : 20),
        child: Form(
          key: _formKey,
          child: ErpFormColumns(
            aside: ErpFormPreview(
              title: 'Party Profile Preview',
              fields: {
                'Party name': _nameController,
                'Phone number': _phoneController,
                'Email address': _emailController,
                'Address': _addressController,
              },
              note: 'Purchases, sales, receipts, and payments share one party ledger.',
            ),
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: ErpColors.surfaceLow,
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                    ),
                    child: Icon(
                      isEditing ? LucideIcons.userCheck : LucideIcons.userPlus,
                      color: ErpColors.amber,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isEditing
                          ? 'Edit Trading Party'
                          : 'Add New Trading Party',
                      style: const TextStyle(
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
                'Create one party profile for purchasing, selling, and payment records.',
                style: TextStyle(color: ErpColors.muted, fontSize: 13),
              ),
              if (formState.errorMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ErpColors.errorSurface,
                    borderRadius: BorderRadius.circular(ErpRadii.small),
                    border: Border.all(
                      color: ErpColors.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    formState.errorMessage!,
                    style: const TextStyle(
                      color: ErpColors.error,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Party / Business Name *',
                  hintText: 'e.g. Al-Madina Coal Traders',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter party name';
                  }
                  return null;
                },
              ),
              if (formState.potentialDuplicates.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildDuplicateWarningBanner(formState.potentialDuplicates),
              ],
              const SizedBox(height: 16),
              if (isCompact) ...[
                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Contact Phone Number *',
                    hintText: 'e.g. +92 300 1234567',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Phone number is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email Address (Optional)',
                    hintText: 'e.g. info@almadina.com',
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _phoneController,
                        decoration: const InputDecoration(
                          labelText: 'Contact Phone Number *',
                          hintText: 'e.g. +92 300 1234567',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Phone number is required';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: 'Email Address (Optional)',
                          hintText: 'e.g. info@almadina.com',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _addressController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Yard / Business Address *',
                  hintText: 'e.g. Coal Depot Yard 4, Sariab Road, Quetta',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Address is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Internal Notes / Remarks *',
                  hintText:
                      'e.g. Reliable local supplier, payment terms 7 days',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Notes are required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              const Text(
                'Trading Roles (Both buying & selling permitted)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ErpColors.charcoal,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Coal Supplier'),
                    selected: formState.isSupplier,
                    onSelected: ref
                        .read(partyFormControllerProvider.notifier)
                        .setSupplier,
                  ),
                  FilterChip(
                    label: const Text('Coal Customer'),
                    selected: formState.isCustomer,
                    onSelected: ref
                        .read(partyFormControllerProvider.notifier)
                        .setCustomer,
                  ),
                  FilterChip(
                    label: const Text('Transporter'),
                    selected: formState.isTransporter,
                    onSelected: ref
                        .read(partyFormControllerProvider.notifier)
                        .setTransporter,
                  ),
                  FilterChip(
                    label: const Text('Mine Operator'),
                    selected: formState.isMiner,
                    onSelected: ref
                        .read(partyFormControllerProvider.notifier)
                        .setMiner,
                  ),
                  FilterChip(
                    label: const Text('Service provider'),
                    selected: formState.isServiceProvider,
                    onSelected: ref
                        .read(partyFormControllerProvider.notifier)
                        .setServiceProvider,
                  ),
                ],
              ),
              if (!isCompact) ...[const SizedBox(height: 24), actionButtons],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDuplicateWarningBanner(List<Party> potentialDuplicates) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ErpColors.amber.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: ErpColors.amber.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.alertTriangle,
                color: ErpColors.amber,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Potential Duplicate Name Detected (${potentialDuplicates.length} match${potentialDuplicates.length > 1 ? 'es' : ''})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: ErpColors.amber,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Existing party records with similar normalized names were found. If this is a distinct business entity, you can still save; profiles will never be merged automatically.',
            style: TextStyle(fontSize: 12, color: ErpColors.charcoal),
          ),
          const SizedBox(height: 8),
          ...potentialDuplicates.map(
            (p) => Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  const Text(
                    '• ',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  Expanded(
                    child: Text(
                      '${p.name} (${p.phone ?? "No phone"}${p.address != null ? ", ${p.address}" : ""})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ErpColors.charcoal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
