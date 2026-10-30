import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/app_shell.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../providers/auth_state_provider.dart';
import '../providers/login_provider.dart';
import '../providers/pin_setup_provider.dart';
import 'auth_brand_panel.dart';
import 'auth_window_bar.dart';
import 'forgot_password_screen.dart';
import 'pin_setup_screen.dart';
import 'pin_unlock_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final success = await ref.read(loginFormProvider.notifier).submit();
    if (!mounted || !success) return;

    ref.read(appAuthStateProvider.notifier).markUnlocked();

    final hasPin = await ref.read(pinStorageServiceProvider).hasEnrolledPin();
    if (!mounted) return;
    if (hasPin) {
      await Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: (_) => const AppShell()));
    } else {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const PinSetupScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(loginFormProvider);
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
                        child: _LoginPanel(
                          form: form,
                          formKey: _formKey,
                          emailController: _emailController,
                          passwordController: _passwordController,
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

class _LoginPanel extends ConsumerWidget {
  const _LoginPanel({
    required this.form,
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.onSubmit,
  });
  final LoginFormState form;
  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    color: ErpColors.canvas,
    alignment: Alignment.center,
    padding: const EdgeInsets.all(32),
    child: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Card(
              elevation: 0,
              color: ErpColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: ErpColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(52),
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (form.errorMessage != null) ...[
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
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.alertCircle,
                                color: ErpColors.error,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  form.errorMessage!,
                                  style: const TextStyle(
                                    color: ErpColors.error,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: ErpColors.surfaceContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              LucideIcons.lock,
                              color: ErpColors.amber,
                              size: 32,
                            ),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome Back',
                                  style: Theme.of(context)
                                      .textTheme
                                      .displayLarge
                                      ?.copyWith(fontSize: 32),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Sign in to access your business workspace.',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontSize: 15),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 38),
                      _fieldLabel(context, 'Email Address'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        onChanged: (value) => ref
                            .read(loginFormProvider.notifier)
                            .setEmail(value),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(LucideIcons.mail),
                          hintText: 'Enter your email address',
                        ),
                        validator: Validators.validateEmail,
                      ),
                      const SizedBox(height: 22),
                      _fieldLabel(context, 'Password'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: passwordController,
                        obscureText: form.passwordObscured,
                        onChanged: (value) => ref
                            .read(loginFormProvider.notifier)
                            .setPassword(value),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(LucideIcons.lock),
                          hintText: 'Enter your password',
                          suffixIcon: IconButton(
                            onPressed: () => ref
                                .read(loginFormProvider.notifier)
                                .togglePasswordVisibility(),
                            icon: Icon(
                              form.passwordObscured
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff,
                              color: ErpColors.slate,
                            ),
                          ),
                        ),
                        validator: (value) => value == null || value.isEmpty
                            ? 'Enter your password'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        runSpacing: 4,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: form.rememberDevice,
                                activeColor: ErpColors.amber,
                                onChanged: (value) => ref
                                    .read(loginFormProvider.notifier)
                                    .setRememberDevice(value ?? false),
                              ),
                              Text(
                                'Remember this device',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ForgotPasswordScreen(),
                              ),
                            ),
                            child: Text(
                              'Forgot Password?',
                              style: TextStyle(
                                color: ErpColors.amberDark,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: form.isSubmitting ? null : onSubmit,
                          icon: form.isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: ErpColors.charcoal,
                                  ),
                                )
                              : const Icon(LucideIcons.arrowRight, size: 21),
                          label: Text(
                            form.isSubmitting ? 'Signing In...' : 'Sign In',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ErpColors.amber,
                            foregroundColor: ErpColors.charcoal,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            LucideIcons.badgeCheck,
                            color: ErpColors.success,
                            size: 19,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Secure access to your business records',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ref
                .watch(pinEnrollmentProvider)
                .maybeWhen(
                  data: (hasEnrolledPin) {
                    if (!hasEnrolledPin) return const SizedBox.shrink();
                    return Column(
                      children: [
                        const SizedBox(height: 14),
                        TextButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PinUnlockScreen(),
                            ),
                          ),
                          icon: const Icon(LucideIcons.keyRound, size: 20),
                          label: const Text('Unlock with PIN'),
                          style: TextButton.styleFrom(
                            foregroundColor: ErpColors.slate,
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                  orElse: () => const SizedBox.shrink(),
                ),
          ],
        ),
      ),
    ),
  );

  static Widget _fieldLabel(BuildContext context, String label) =>
      Text(label, style: Theme.of(context).textTheme.labelLarge);
}
