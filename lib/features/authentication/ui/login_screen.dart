import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
      // AuthGate is the route root. Drop this pushed login route (if any) and
      // let the gate present AppShell for the authenticated state.
      Navigator.of(
        context,
        rootNavigator: true,
      ).popUntil((route) => route.isFirst);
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
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.sizeOf(context).width;
        final isMobile = constraints.maxWidth < 600 || screenWidth < 600;
        final isUltraCompact = constraints.maxWidth < 360 || screenWidth < 360;

        return Container(
          color: ErpColors.canvas,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(
            horizontal: isUltraCompact ? 12 : (isMobile ? 16 : 32),
            vertical: isMobile ? 16 : 32,
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isMobile ? 440 : 580),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isMobile) ...[
                    const _MobileBrandHeader(),
                    const SizedBox(height: 16),
                  ],
                  Card(
                    elevation: 0,
                    color: ErpColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ErpRadii.card),
                      side: const BorderSide(color: ErpColors.border, width: 1),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isUltraCompact ? 14 : (isMobile ? 20 : 44),
                        vertical: isMobile ? 24 : 40,
                      ),
                      child: Form(
                        key: formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (form.errorMessage != null) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: ErpColors.errorSurface,
                                  borderRadius: BorderRadius.circular(
                                    ErpRadii.control,
                                  ),
                                  border: Border.all(
                                    color: ErpColors.error.withValues(
                                      alpha: 0.3,
                                    ),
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
                                        form.errorMessage!,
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
                              const SizedBox(height: 18),
                            ],
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: isMobile ? 48 : 58,
                                  height: isMobile ? 48 : 58,
                                  decoration: BoxDecoration(
                                    color: ErpColors.amberSurface,
                                    borderRadius: BorderRadius.circular(
                                      isMobile ? 12 : 16,
                                    ),
                                    border: Border.all(
                                      color: ErpColors.amber.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Icon(
                                    LucideIcons.lock,
                                    color: ErpColors.amberDark,
                                    size: isMobile ? 24 : 30,
                                  ),
                                ),
                                SizedBox(width: isMobile ? 14 : 18),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Welcome Back',
                                        style: Theme.of(context)
                                            .textTheme
                                            .displayLarge
                                            ?.copyWith(
                                              fontSize: isMobile ? 24 : 30,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: -0.5,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Sign in to access your business workspace.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              fontSize: isMobile ? 13 : 14.5,
                                              color: ErpColors.muted,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: isMobile ? 24 : 34),
                            _fieldLabel(context, 'Email Address'),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [
                                AutofillHints.email,
                                AutofillHints.username,
                              ],
                              autocorrect: false,
                              enableSuggestions: true,
                              onChanged: (value) => ref
                                  .read(loginFormProvider.notifier)
                                  .setEmail(value),
                              decoration: const InputDecoration(
                                prefixIcon: Icon(LucideIcons.mail, size: 20),
                                hintText: 'Enter your email address',
                              ),
                              validator: Validators.validateEmail,
                            ),
                            SizedBox(height: isMobile ? 16 : 22),
                            _fieldLabel(context, 'Password'),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: passwordController,
                              obscureText: form.passwordObscured,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              onFieldSubmitted: (_) => onSubmit(),
                              onChanged: (value) => ref
                                  .read(loginFormProvider.notifier)
                                  .setPassword(value),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(
                                  LucideIcons.lock,
                                  size: 20,
                                ),
                                hintText: 'Enter your password',
                                suffixIcon: IconButton(
                                  tooltip: form.passwordObscured
                                      ? 'Show password'
                                      : 'Hide password',
                                  onPressed: () => ref
                                      .read(loginFormProvider.notifier)
                                      .togglePasswordVisibility(),
                                  icon: Icon(
                                    form.passwordObscured
                                        ? LucideIcons.eye
                                        : LucideIcons.eyeOff,
                                    color: ErpColors.slate,
                                    size: 20,
                                  ),
                                ),
                              ),
                              validator: (value) =>
                                  value == null || value.isEmpty
                                  ? 'Enter your password'
                                  : null,
                            ),
                            SizedBox(height: isMobile ? 12 : 14),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              runSpacing: 4,
                              children: [
                                InkWell(
                                  onTap: () => ref
                                      .read(loginFormProvider.notifier)
                                      .setRememberDevice(!form.rememberDevice),
                                  borderRadius: BorderRadius.circular(
                                    ErpRadii.small,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: Checkbox(
                                            value: form.rememberDevice,
                                            activeColor: ErpColors.amber,
                                            materialTapTargetSize:
                                                MaterialTapTargetSize
                                                    .shrinkWrap,
                                            visualDensity:
                                                VisualDensity.compact,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    ErpRadii.small,
                                                  ),
                                            ),
                                            onChanged: (value) => ref
                                                .read(
                                                  loginFormProvider.notifier,
                                                )
                                                .setRememberDevice(
                                                  value ?? false,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            'Remember this device',
                                            style: TextStyle(
                                              color: ErpColors.slate,
                                              fontSize: isMobile ? 13 : 14,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const ForgotPasswordScreen(),
                                    ),
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    'Forgot Password?',
                                    style: TextStyle(
                                      color: ErpColors.amberDark,
                                      fontWeight: FontWeight.w600,
                                      fontSize: isMobile ? 13 : 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: isMobile ? 22 : 26),
                            SizedBox(
                              width: double.infinity,
                              height: isMobile ? 50 : 54,
                              child: ElevatedButton.icon(
                                onPressed: form.isSubmitting ? null : onSubmit,
                                icon: form.isSubmitting
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: ErpColors.charcoal,
                                        ),
                                      )
                                    : const Icon(
                                        LucideIcons.arrowRight,
                                        size: 20,
                                      ),
                                label: Text(
                                  form.isSubmitting
                                      ? 'Signing In...'
                                      : 'Sign In',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ErpColors.amber,
                                  foregroundColor: ErpColors.charcoal,
                                  elevation: 1,
                                  shadowColor: ErpColors.amber.withValues(
                                    alpha: 0.35,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      ErpRadii.pill,
                                    ),
                                  ),
                                  textStyle: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: isMobile ? 15 : 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: isMobile ? 18 : 22),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  LucideIcons.badgeCheck,
                                  color: ErpColors.success,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Secure access to your business records',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          fontSize: isMobile ? 12 : 13,
                                          color: ErpColors.muted,
                                          fontWeight: FontWeight.w500,
                                        ),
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
                          return Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: SizedBox(
                              width: double.infinity,
                              height: isMobile ? 46 : 50,
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const PinUnlockScreen(),
                                  ),
                                ),
                                icon: const Icon(
                                  LucideIcons.keyRound,
                                  size: 18,
                                ),
                                label: const Text('Unlock with PIN'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: ErpColors.slate,
                                  backgroundColor: ErpColors.surface,
                                  side: const BorderSide(
                                    color: ErpColors.borderStrong,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      ErpRadii.pill,
                                    ),
                                  ),
                                  textStyle: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: isMobile ? 13.5 : 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                        orElse: () => const SizedBox.shrink(),
                      ),
                  if (isMobile) ...[
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: ErpColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Offline-First Protected · v1.0.0',
                            style: TextStyle(
                              color: ErpColors.muted.withValues(alpha: 0.8),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.3,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static Widget _fieldLabel(BuildContext context, String label) =>
      Text(label, style: Theme.of(context).textTheme.labelLarge);
}

class _MobileBrandHeader extends StatelessWidget {
  const _MobileBrandHeader();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(ErpRadii.control),
          border: Border.all(
            color: ErpColors.amber.withValues(alpha: 0.35),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: ErpColors.navy.withValues(alpha: 0.15),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(ErpRadii.control),
          child: Image.asset(ErpAssets.companyLogo, fit: BoxFit.cover),
        ),
      ),
      const SizedBox(height: 10),
      const Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Coal Trading ',
              style: TextStyle(
                color: ErpColors.charcoal,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            TextSpan(
              text: 'ERP',
              style: TextStyle(
                color: ErpColors.amber,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 2),
      const Text(
        'BUSINESS MANAGEMENT SYSTEM',
        style: TextStyle(
          color: ErpColors.muted,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.4,
        ),
      ),
    ],
  );
}
