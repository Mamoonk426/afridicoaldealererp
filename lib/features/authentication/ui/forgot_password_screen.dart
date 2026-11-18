import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/erp_toast.dart';
import '../providers/custom_password_reset_provider.dart';
import 'auth_brand_panel.dart';
import 'auth_window_bar.dart';
import 'login_screen.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _verifyFormKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSendOtp() async {
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;
    ref
        .read(customPasswordResetProvider.notifier)
        .setEmail(_emailController.text.trim());
    final success = await ref
        .read(customPasswordResetProvider.notifier)
        .sendOtp();
    if (!mounted) return;
    if (success) {
      final msg =
          ref.read(customPasswordResetProvider).successMessage ??
          'Recovery code sent!';
      ErpToast.success(context, message: msg, title: 'Code Sent');
    } else {
      final error =
          ref.read(customPasswordResetProvider).errorMessage ??
          'Failed to send code.';
      ErpToast.error(context, message: error, title: 'Error');
    }
  }

  Future<void> _handleResendOtp() async {
    final success = await ref
        .read(customPasswordResetProvider.notifier)
        .resendOtp();
    if (!mounted) return;
    if (success) {
      ErpToast.info(
        context,
        message: 'A fresh recovery code has been sent to your email.',
        title: 'Code Resent',
      );
    } else {
      final error =
          ref.read(customPasswordResetProvider).errorMessage ??
          'Failed to resend code.';
      ErpToast.error(context, message: error, title: 'Error');
    }
  }

  Future<void> _handleVerifyAndReset() async {
    if (!(_verifyFormKey.currentState?.validate() ?? false)) return;
    ref
        .read(customPasswordResetProvider.notifier)
        .setToken(_otpController.text.trim());
    ref
        .read(customPasswordResetProvider.notifier)
        .setNewPassword(_passwordController.text);
    ref
        .read(customPasswordResetProvider.notifier)
        .setConfirmPassword(_confirmPasswordController.text);

    final success = await ref
        .read(customPasswordResetProvider.notifier)
        .verifyAndResetPassword();
    if (!mounted) return;
    if (success) {
      ErpToast.success(
        context,
        message: 'Password updated successfully! Please log in with your new password.',
        title: 'Success',
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } else {
      final error =
          ref.read(customPasswordResetProvider).errorMessage ??
          'Verification failed.';
      ErpToast.error(context, message: error, title: 'Error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(customPasswordResetProvider);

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
                        child: Container(
                          color: ErpColors.canvas,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 32,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: SingleChildScrollView(
                              child: state.step == PasswordResetStep.requestCode
                                  ? _buildEmailRequestCard(context, state)
                                  : _buildOtpAndNewPasswordCard(context, state),
                            ),
                          ),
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

  Widget _buildEmailRequestCard(
    BuildContext context,
    CustomPasswordResetState state,
  ) {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ErpColors.amber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(ErpRadii.control),
            ),
            child: const Icon(
              LucideIcons.keyRound,
              size: 32,
              color: ErpColors.amberDark,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Forgot Password?',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: ErpColors.charcoal,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Enter your registered email address. We will send a verification recovery code directly to your inbox.',
            style: TextStyle(color: ErpColors.muted, fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'Email Address',
              hintText: 'e.g. dealer@afridicoal.com',
              prefixIcon: const Icon(LucideIcons.mail, size: 20),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ErpRadii.control),
              ),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Please enter your email.';
              }
              if (!Validators.isValidEmail(v.trim())) {
                return 'Please enter a valid email address.';
              }
              return null;
            },
            onFieldSubmitted: (_) => _handleSendOtp(),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: state.isLoading ? null : _handleSendOtp,
            style: ElevatedButton.styleFrom(
              backgroundColor: ErpColors.navy,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ErpRadii.pill),
              ),
            ),
            child: state.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Send Recovery Code',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
          ),
          const SizedBox(height: 20),
          Center(
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(LucideIcons.arrowLeft, size: 18),
              label: const Text('Back to Sign In'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpAndNewPasswordCard(
    BuildContext context,
    CustomPasswordResetState state,
  ) {
    return Form(
      key: _verifyFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ErpColors.success.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(ErpRadii.control),
            ),
            child: const Icon(
              LucideIcons.shieldCheck,
              size: 32,
              color: ErpColors.success,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Enter Recovery Code',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: ErpColors.charcoal,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'We sent a recovery code to ${state.email}. Enter the code and your new password below.',
            style: const TextStyle(
              color: ErpColors.muted,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          // OTP recovery code input
          TextFormField(
            controller: _otpController,
            keyboardType: TextInputType.text,
            maxLength: 8,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: 4,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Enter code from email',
              labelText: 'Recovery Code',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ErpRadii.control),
              ),
            ),
            validator: (v) {
              final trimmed = v?.trim() ?? '';
              if (trimmed.isEmpty) {
                return 'Please enter the code from your email.';
              }
              if (trimmed.length < 6 || trimmed.length > 8) {
                return 'Code should be 6 to 8 characters.';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          // New Password
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'New Password',
              prefixIcon: const Icon(LucideIcons.lock, size: 20),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? LucideIcons.eyeOff : LucideIcons.eye,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ErpRadii.control),
              ),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Please enter a new password.';
              if (v.length < 6) {
                return 'Password must be at least 6 characters.';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          // Confirm Password
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirmPassword,
            decoration: InputDecoration(
              labelText: 'Confirm New Password',
              prefixIcon: const Icon(LucideIcons.lock, size: 20),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword
                      ? LucideIcons.eyeOff
                      : LucideIcons.eye,
                  size: 20,
                ),
                onPressed: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ErpRadii.control),
              ),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) {
                return 'Please confirm your new password.';
              }
              if (v != _passwordController.text) {
                return 'Passwords do not match.';
              }
              return null;
            },
            onFieldSubmitted: (_) => _handleVerifyAndReset(),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: state.isLoading ? null : _handleVerifyAndReset,
            style: ElevatedButton.styleFrom(
              backgroundColor: ErpColors.navy,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(ErpRadii.pill),
              ),
            ),
            child: state.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Reset Password',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () {
                  ref
                      .read(customPasswordResetProvider.notifier)
                      .setStep(PasswordResetStep.requestCode);
                },
                child: const Text('Change Email'),
              ),
              TextButton(
                onPressed: state.canResend ? _handleResendOtp : null,
                child: Text(
                  state.cooldownSeconds > 0
                      ? 'Resend in ${state.cooldownSeconds}s'
                      : 'Resend Code',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(LucideIcons.arrowLeft, size: 18),
              label: const Text('Back to Sign In'),
            ),
          ),
        ],
      ),
    );
  }
}
