import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../providers/check_email_provider.dart';
import 'auth_brand_panel.dart';
import 'auth_window_bar.dart';
import 'login_screen.dart';

class CheckEmailScreen extends ConsumerWidget {
  const CheckEmailScreen({super.key});

  Future<void> _resend(BuildContext context, WidgetRef ref) async {
    await ref.read(checkEmailProvider.notifier).resend();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('A new reset link request has been queued.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(checkEmailProvider);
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
                        child: _CheckEmailPanel(
                          state: state,
                          onResend: () => _resend(context, ref),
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

class _CheckEmailPanel extends StatelessWidget {
  const _CheckEmailPanel({required this.state, required this.onResend});
  final CheckEmailState state;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) => Container(
    color: ErpColors.canvas,
    alignment: Alignment.center,
    padding: const EdgeInsets.all(32),
    child: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 450),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              children: [
                Stack(
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: ErpColors.surfaceLow,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        LucideIcons.mail,
                        color: ErpColors.charcoal,
                        size: 34,
                      ),
                    ),
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: const BoxDecoration(
                          color: ErpColors.success,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.check,
                          color: Colors.white,
                          size: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Check Your Email',
                  style: TextStyle(
                    color: ErpColors.charcoal,
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  "If an account exists for the email you entered, you'll receive a password reset link shortly.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ErpColors.slate,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: ErpColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(LucideIcons.info, color: ErpColors.slate, size: 18),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          "Didn't receive the email? Check your spam folder.",
                          style: TextStyle(
                            color: ErpColors.slate,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ),
                    icon: const Icon(LucideIcons.arrowLeft, size: 18),
                    label: const Text('Back to Sign In'),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: state.isResending ? null : onResend,
                  icon: state.isResending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.refreshCw, size: 16),
                  label: Text(state.isResending ? 'Sending...' : 'Resend Link'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
