import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_toast.dart';
import '../providers/auth_state_provider.dart';
import '../providers/new_password_provider.dart';
import 'auth_brand_panel.dart';
import 'auth_window_bar.dart';
import 'login_screen.dart';

class CreateNewPasswordScreen extends ConsumerStatefulWidget {
  const CreateNewPasswordScreen({super.key});

  @override
  ConsumerState<CreateNewPasswordScreen> createState() =>
      _CreateNewPasswordScreenState();
}

class _CreateNewPasswordScreenState
    extends ConsumerState<CreateNewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final updated = await ref.read(newPasswordProvider.notifier).submit();
    if (!mounted) return;
    if (updated) {
      await ref.read(appAuthStateProvider.notifier).signOut();
      if (!mounted) return;
      ErpToast.success(
        context,
        message: 'Password updated successfully. Please sign in.',
        title: 'Success',
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } else {
      final error =
          ref.read(newPasswordProvider).errorMessage ??
          'Failed to update password.';
      ErpToast.error(context, message: error, title: 'Error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(newPasswordProvider);
    final passwordObscured = ref.watch(newPasswordObscuredProvider);
    final confirmObscured = ref.watch(confirmPasswordObscuredProvider);
    return Scaffold(
      backgroundColor: ErpColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            const AuthWindowBar(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 980;
                  return Row(
                    children: [
                      if (!compact)
                        const Expanded(flex: 42, child: AuthBrandPanel()),
                      Expanded(
                        flex: compact ? 1 : 58,
                        child: _PasswordPanel(
                          state: state,
                          passwordObscured: passwordObscured,
                          confirmObscured: confirmObscured,
                          formKey: _formKey,
                          passwordController: _passwordController,
                          confirmController: _confirmController,
                          onSubmit: _submit,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordPanel extends StatelessWidget {
  const _PasswordPanel({
    required this.state,
    required this.passwordObscured,
    required this.confirmObscured,
    required this.formKey,
    required this.passwordController,
    required this.confirmController,
    required this.onSubmit,
  });
  final NewPasswordState state;
  final bool passwordObscured;
  final bool confirmObscured;
  final GlobalKey<FormState> formKey;
  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => Container(
    color: ErpColors.canvas,
    alignment: Alignment.center,
    padding: const EdgeInsets.all(32),
    child: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Form(
              key: formKey,
              child: Column(
                children: [
                  Stack(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: ErpColors.surfaceLow,
                          borderRadius: BorderRadius.circular(ErpRadii.control),
                        ),
                        child: const Icon(
                          LucideIcons.lockKeyhole,
                          color: ErpColors.charcoal,
                          size: 27,
                        ),
                      ),
                      Positioned(
                        right: 2,
                        top: 2,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: ErpColors.amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Create New Password',
                    style: TextStyle(
                      color: ErpColors.charcoal,
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Enter and confirm your new password to continue.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ErpColors.slate, fontSize: 14),
                  ),
                  const SizedBox(height: 28),
                  _PasswordField(
                    label: 'New Password',
                    hint: 'Enter new password',
                    controller: passwordController,
                    obscureText: passwordObscured,
                    onChanged: (value) => context
                        .findAncestorStateOfType<
                          _CreateNewPasswordScreenState
                        >()
                        ?.ref
                        .read(newPasswordProvider.notifier)
                        .setPassword(value),
                    onToggle: () =>
                        context
                                .findAncestorStateOfType<
                                  _CreateNewPasswordScreenState
                                >()
                                ?.ref
                                .read(newPasswordObscuredProvider.notifier)
                                .state =
                            !passwordObscured,
                    validator: (value) => value == null || value.length < 8
                        ? 'Use at least 8 characters'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  _PasswordField(
                    label: 'Confirm New Password',
                    hint: 'Confirm your new password',
                    controller: confirmController,
                    obscureText: confirmObscured,
                    onChanged: (value) => context
                        .findAncestorStateOfType<
                          _CreateNewPasswordScreenState
                        >()
                        ?.ref
                        .read(newPasswordProvider.notifier)
                        .setConfirmPassword(value),
                    onToggle: () =>
                        context
                                .findAncestorStateOfType<
                                  _CreateNewPasswordScreenState
                                >()
                                ?.ref
                                .read(confirmPasswordObscuredProvider.notifier)
                                .state =
                            !confirmObscured,
                    validator: (value) => value != passwordController.text
                        ? 'Passwords do not match'
                        : null,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: state.isValid && !state.isSubmitting
                          ? onSubmit
                          : null,
                      child: Text(
                        state.isSubmitting ? 'Updating...' : 'Update Password',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ),
                    icon: const Icon(LucideIcons.arrowLeft, size: 16),
                    label: const Text('Back to Sign In'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.obscureText,
    required this.onChanged,
    required this.onToggle,
    required this.validator,
  });
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool obscureText;
  final ValueChanged<String> onChanged;
  final VoidCallback onToggle;
  final FormFieldValidator<String> validator;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      TextFormField(
        controller: controller,
        obscureText: obscureText,
        onChanged: onChanged,
        validator: validator,
        decoration: InputDecoration(
          prefixIcon: const Icon(LucideIcons.lock),
          suffixIcon: IconButton(
            onPressed: onToggle,
            icon: Icon(obscureText ? LucideIcons.eye : LucideIcons.eyeOff),
          ),
          hintText: hint,
        ),
      ),
    ],
  );
}
