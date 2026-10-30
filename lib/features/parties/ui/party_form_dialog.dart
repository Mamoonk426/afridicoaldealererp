import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../providers/party_providers.dart';

/// Modal dialog for creating or updating a unified trading party (CT-022 / CT-023).
class PartyFormDialog extends ConsumerStatefulWidget {
  const PartyFormDialog({super.key, this.party});

  final Party? party;

  static Future<void> show(BuildContext context, {Party? party}) {
    return showDialog(
      context: context,
      builder: (_) => PartyFormDialog(party: party),
    );
  }

  @override
  ConsumerState<PartyFormDialog> createState() => _PartyFormDialogState();
}

class _PartyFormDialogState extends ConsumerState<PartyFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;
  late final TextEditingController _notesController;

  late bool _isSupplier;
  late bool _isCustomer;
  late bool _isTransporter;
  late bool _isMiner;

  bool _isSubmitting = false;
  String? _errorMessage;

  List<Party> _potentialDuplicates = [];
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    final p = widget.party;
    _nameController = TextEditingController(text: p?.name ?? '');
    _phoneController = TextEditingController(text: p?.phone ?? '');
    _emailController = TextEditingController(text: p?.email ?? '');
    _addressController = TextEditingController(text: p?.address ?? '');
    _notesController = TextEditingController(text: p?.notes ?? '');

    _isSupplier = p?.isSupplier ?? true;
    _isCustomer = p?.isCustomer ?? true;
    _isTransporter = p?.isTransporter ?? false;
    _isMiner = p?.isMiner ?? false;

    _nameController.addListener(_onNameChanged);
  }

  void _onNameChanged() {
    _debounceTimer?.cancel();
    final text = _nameController.text.trim();
    if (text.length < 2) {
      if (_potentialDuplicates.isNotEmpty) {
        setState(() => _potentialDuplicates = []);
      }
      return;
    }
    _debounceTimer = Timer(const Duration(milliseconds: 250), () async {
      final service = ref.read(partyServiceProvider);
      final duplicates = await service.findPotentialDuplicates(
        name: text,
        excludePartyId: widget.party?.id,
      );
      if (!mounted) return;
      setState(() {
        _potentialDuplicates = duplicates;
      });
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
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

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final service = ref.read(partyServiceProvider);
    try {
      if (widget.party == null) {
        await service.createParty(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim().isEmpty
              ? null
              : _phoneController.text.trim(),
          email: _emailController.text.trim().isEmpty
              ? null
              : _emailController.text.trim(),
          address: _addressController.text.trim().isEmpty
              ? null
              : _addressController.text.trim(),
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          isSupplier: _isSupplier,
          isCustomer: _isCustomer,
          isTransporter: _isTransporter,
          isMiner: _isMiner,
        );
      } else {
        await service.updateParty(
          id: widget.party!.id,
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim().isEmpty
              ? null
              : _phoneController.text.trim(),
          email: _emailController.text.trim().isEmpty
              ? null
              : _emailController.text.trim(),
          address: _addressController.text.trim().isEmpty
              ? null
              : _addressController.text.trim(),
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          isSupplier: _isSupplier,
          isCustomer: _isCustomer,
          isTransporter: _isTransporter,
          isMiner: _isMiner,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.party == null
                ? 'Party created successfully.'
                : 'Party updated successfully.',
          ),
          backgroundColor: ErpColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.party != null;
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: ErpColors.surfaceLow,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isEditing
                            ? LucideIcons.userCheck
                            : LucideIcons.userPlus,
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
                  'Unified trading party: A single party can act as both supplier and customer under one signed ledger (CT-022).',
                  style: TextStyle(color: ErpColors.muted, fontSize: 13),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ErpColors.errorSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: ErpColors.error.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      _errorMessage!,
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
                if (_potentialDuplicates.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildDuplicateWarningBanner(),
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
                      selected: _isSupplier,
                      onSelected: (val) => setState(() => _isSupplier = val),
                    ),
                    FilterChip(
                      label: const Text('Coal Customer'),
                      selected: _isCustomer,
                      onSelected: (val) => setState(() => _isCustomer = val),
                    ),
                    FilterChip(
                      label: const Text('Transporter'),
                      selected: _isTransporter,
                      onSelected: (val) => setState(() => _isTransporter = val),
                    ),
                    FilterChip(
                      label: const Text('Mine Operator'),
                      selected: _isMiner,
                      onSelected: (val) => setState(() => _isMiner = val),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      child: Text(
                        _isSubmitting
                            ? 'Saving...'
                            : (isEditing ? 'Save Changes' : 'Create Party'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDuplicateWarningBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ErpColors.amber.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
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
                  'Potential Duplicate Name Detected (${_potentialDuplicates.length} match${_potentialDuplicates.length > 1 ? 'es' : ''})',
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
            'Existing party records with similar normalized names were found. If this is a distinct business entity, you can still save; profiles will never be merged automatically (CT-023).',
            style: TextStyle(fontSize: 12, color: ErpColors.charcoal),
          ),
          const SizedBox(height: 8),
          ..._potentialDuplicates.map(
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
