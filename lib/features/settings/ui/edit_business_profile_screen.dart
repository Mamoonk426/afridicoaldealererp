import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../providers/settings_providers.dart';

/// Workspace page for editing the dealer business name, contact phone, and yard address.
class EditBusinessProfileScreen extends ConsumerStatefulWidget {
  const EditBusinessProfileScreen({super.key, required this.profile});

  final DealerProfile profile;

  static Future<void> open(BuildContext context, DealerProfile profile) {
    return ErpWorkflowScreen.open(
      context,
      routeName: '/settings/business-profile',
      builder: (_) => EditBusinessProfileScreen(profile: profile),
    );
  }

  @override
  ConsumerState<EditBusinessProfileScreen> createState() =>
      _EditBusinessProfileScreenState();
}

class _EditBusinessProfileScreenState
    extends ConsumerState<EditBusinessProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.businessName);
    _phoneController = TextEditingController(
      text: widget.profile.contactPhone ?? '',
    );
    _addressController = TextEditingController(
      text: widget.profile.address ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(dealerProfileProvider.notifier)
          .updateProfile(
            businessName: _nameController.text.trim(),
            contactPhone: _phoneController.text.trim().isEmpty
                ? null
                : _phoneController.text.trim(),
            address: _addressController.text.trim().isEmpty
                ? null
                : _addressController.text.trim(),
          );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Business profile updated successfully.'),
          backgroundColor: ErpColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Failed to update profile: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Business profile',
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 14 : 24),
        child: Form(
          key: _formKey,
          child: ErpFormColumns(
            aside: ErpFormPreview(
              title: 'Business Preferences Preview',
              fields: {
                'Business name': _nameController,
                'Contact phone': _phoneController,
                'Address': _addressController,
              },
              note: 'Currency: PKR (Rs) • Weight unit: MT',
            ),
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                      border: Border.all(color: ErpColors.border),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                      child: Image.asset(
                        ErpAssets.companyLogo,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Edit Business Profile',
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
              const SizedBox(height: 8),
              const Text(
                'Update legal dealership trade name, phone contact, and address. Fixed baseline: PKR / MT.',
                style: TextStyle(color: ErpColors.muted, fontSize: 13),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ErpColors.errorSurface,
                    borderRadius: BorderRadius.circular(ErpRadii.small),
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
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Business Trading Name *',
                  hintText: 'e.g. Afridi Coal Traders',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter business name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact Phone Number',
                  hintText: 'e.g. +92 300 1234567',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _addressController,
                keyboardType: TextInputType.streetAddress,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Business / Yard Address',
                  hintText: 'e.g. Ring Road, Peshawar, KP',
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ErpColors.surfaceLow,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  border: Border.all(color: ErpColors.border),
                ),
                child: const Row(
                  children: [
                    Icon(LucideIcons.lock, size: 16, color: ErpColors.muted),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Currency (PKR) and Weight Unit (MT) are fixed business standards.',
                        style: TextStyle(fontSize: 12, color: ErpColors.muted),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    child: Text(_isSaving ? 'Saving...' : 'Save Changes'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
