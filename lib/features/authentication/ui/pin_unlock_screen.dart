import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/security/pin_storage_service.dart';
import '../providers/auth_state_provider.dart';
import '../providers/pin_unlock_provider.dart';
import 'auth_brand_panel.dart';
import 'auth_window_bar.dart';
import 'login_screen.dart';
import 'pin_setup_screen.dart';

class PinUnlockScreen extends ConsumerStatefulWidget {
  const PinUnlockScreen({super.key});

  @override
  ConsumerState<PinUnlockScreen> createState() => _PinUnlockScreenState();
}

class _PinUnlockScreenState extends ConsumerState<PinUnlockScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FocusManager.instance.primaryFocus?.unfocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    });
  }

  Future<void> _unlock(BuildContext context, WidgetRef ref) async {
    try {
      final result = await ref.read(pinUnlockProvider.notifier).verify();
      if (!context.mounted) return;

      if (result == PinVerificationResult.success) {
        // AuthGate is the route root; unlocking just flips the auth state and
        // the gate swaps in AppShell itself.
        ref.read(appAuthStateProvider.notifier).markUnlocked();
      } else if (result == PinVerificationResult.lockedOut) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Too many attempts. Device locked for 10 minutes.'),
            backgroundColor: ErpColors.error,
          ),
        );
      }
    } catch (_) {
      if (!context.mounted) return;
      // Last-resort UI protection: unexpected failures must never look like
      // a successful tap that did nothing.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'PIN verification failed. Please try again or sign in with your password.',
          ),
          backgroundColor: ErpColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(pinUnlockProvider);
    return Scaffold(
      backgroundColor: ErpColors.canvas,
      resizeToAvoidBottomInset: true,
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
                        child: _UnlockPanel(
                          state: state,
                          onDigit: ref
                              .read(pinUnlockProvider.notifier)
                              .addDigit,
                          onBackspace: ref
                              .read(pinUnlockProvider.notifier)
                              .removeDigit,
                          onUnlock: () => _unlock(context, ref),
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

class _UnlockPanel extends StatelessWidget {
  const _UnlockPanel({
    required this.state,
    required this.onDigit,
    required this.onBackspace,
    required this.onUnlock,
  });

  final PinUnlockState state;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onUnlock;

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final isBlocked = state.isLockedOut || state.needsRecovery;
    return Container(
      color: ErpColors.canvas,
      alignment: Alignment.center,
      padding: EdgeInsets.all(
        MediaQuery.sizeOf(context).shortestSide < 600 ? 12 : 24,
      ),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(
                MediaQuery.sizeOf(context).shortestSide < 600 ? 20 : 36,
              ),
              child: Column(
                children: [
                  Stack(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: ErpColors.surfaceLow,
                          borderRadius: BorderRadius.circular(ErpRadii.control),
                        ),
                        child: Icon(
                          isBlocked
                              ? LucideIcons.lockKeyhole
                              : LucideIcons.lock,
                          color: isBlocked
                              ? ErpColors.error
                              : ErpColors.charcoal,
                          size: 25,
                        ),
                      ),
                      Positioned(
                        right: 1,
                        top: 1,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isBlocked
                                ? ErpColors.error
                                : ErpColors.amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Welcome Back',
                    style: TextStyle(
                      color: ErpColors.charcoal,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    state.isLockedOut
                        ? 'Keypad temporarily locked after 5 failed attempts.'
                        : state.needsRecovery
                        ? 'PIN recovery required to unlock this device.'
                        : 'Enter your 6-digit PIN to unlock the application.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isBlocked ? ErpColors.error : ErpColors.slate,
                      fontSize: 14,
                    ),
                  ),
                  if (state.isLockedOut) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: ErpColors.errorSurface,
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(
                          color: ErpColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: ErpResponsiveRow(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            LucideIcons.clock,
                            color: ErpColors.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Try again in ${_formatDuration(state.lockoutRemaining)}',
                            style: const TextStyle(
                              color: ErpColors.error,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (state.errorMessage != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: ErpColors.errorSurface,
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(
                          color: ErpColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        state.errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: ErpColors.error,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 26),
                  Row(
                    children: List.generate(
                      6,
                      (index) => Expanded(
                        child: Container(
                          key: ValueKey('pin_slot_$index'),
                          height: 48,
                          margin: EdgeInsets.only(right: index == 5 ? 0 : 6),
                          decoration: BoxDecoration(
                            color: isBlocked
                                ? ErpColors.surfaceLow
                                : ErpColors.canvas,
                            borderRadius: BorderRadius.circular(ErpRadii.small),
                            border: Border.all(
                              color: isBlocked
                                  ? ErpColors.border
                                  : index == state.enteredPin.length
                                  ? ErpColors.amber
                                  : ErpColors.borderStrong,
                              width:
                                  !isBlocked && index == state.enteredPin.length
                                  ? 2
                                  : 1,
                            ),
                          ),
                          child: Center(
                            child: index < state.enteredPin.length
                                ? const Icon(
                                    LucideIcons.circle,
                                    color: ErpColors.charcoal,
                                    size: 10,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  _Keypad(
                    enabled: !isBlocked && !state.isVerifying,
                    onDigit: onDigit,
                    onBackspace: onBackspace,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed:
                          (!isBlocked &&
                              !state.isVerifying &&
                              state.enteredPin.length == 6)
                          ? onUnlock
                          : null,
                      child: state.isVerifying
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              state.isLockedOut
                                  ? 'Locked (${_formatDuration(state.lockoutRemaining)})'
                                  : 'Unlock',
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (state.isLockedOut || state.needsRecovery) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: () => ErpWorkflowScreen.open<void>(
                          context,
                          workspace: false,
                          routeName: '/auth/pin/recovery',
                          builder: (_) => const PinRecoveryScreen(),
                        ),
                        icon: const Icon(
                          LucideIcons.shieldAlert,
                          size: 16,
                          color: ErpColors.amber,
                        ),
                        label: const Text('Recover PIN via Account Password'),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                        ),
                        icon: const Icon(LucideIcons.logIn, size: 14),
                        label: const Text('Sign In with Password'),
                      ),
                      TextButton.icon(
                        onPressed: () => ErpWorkflowScreen.open<void>(
                          context,
                          workspace: false,
                          routeName: '/auth/pin/recovery',
                          builder: (_) => const PinRecoveryScreen(),
                        ),
                        icon: const Icon(LucideIcons.keyRound, size: 14),
                        label: const Text('Forgot / Reset PIN'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog enabling online account re-authentication to recover and reset PIN (CT-016 / Requirements v5 §4.2).
class PinRecoveryScreen extends ConsumerStatefulWidget {
  const PinRecoveryScreen({super.key});

  @override
  ConsumerState<PinRecoveryScreen> createState() => _PinRecoveryScreenState();
}

class _PinRecoveryScreenState extends ConsumerState<PinRecoveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitRecovery() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final success = await ref
        .read(pinUnlockProvider.notifier)
        .recoverWithOnlineCredentials(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
    });

    if (success) {
      final navigator = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Online re-authentication verified! Please set up a new 6-digit PIN.',
          ),
          backgroundColor: ErpColors.success,
        ),
      );
      navigator.push(MaterialPageRoute(builder: (_) => const PinSetupScreen()));
    } else {
      final error =
          ref.read(pinUnlockProvider).errorMessage ??
          'Online re-authentication failed.';
      setState(() {
        _errorMessage = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ErpWorkflowScreen(
      title: 'Reset PIN via Password',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Enter your dealer account credentials to verify ownership and unlock this device to configure a new PIN.',
                    style: TextStyle(
                      fontSize: 13,
                      color: ErpColors.slate,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ErpColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(color: ErpColors.error),
                      ),
                      child: ErpResponsiveRow(
                        children: [
                          const Icon(
                            LucideIcons.alertTriangle,
                            size: 16,
                            color: ErpColors.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: ErpColors.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Account Email',
                      prefixIcon: Icon(LucideIcons.mail, size: 18),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Please enter account email';
                      }
                      if (!val.contains('@')) return 'Invalid email address';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Account Password',
                      prefixIcon: const Icon(LucideIcons.lock, size: 18),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? LucideIcons.eyeOff
                              : LucideIcons.eye,
                          size: 18,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.isEmpty) {
                        return 'Please enter account password';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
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
                  onPressed: _isSubmitting ? null : _submitRecovery,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: ErpColors.charcoal,
                          ),
                        )
                      : const Text('Verify & Reset PIN'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.enabled,
    required this.onDigit,
    required this.onBackspace,
  });

  final bool enabled;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9'];
    return LayoutBuilder(
      builder: (context, constraints) => GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: constraints.maxWidth < 360 ? 1.7 : 2.1,
        children: [
          ...keys.map(
            (key) => _KeyButton(
              label: key,
              enabled: enabled,
              onPressed: enabled ? () => onDigit(key) : null,
            ),
          ),
          const SizedBox.shrink(),
          _KeyButton(
            label: '0',
            enabled: enabled,
            onPressed: enabled ? () => onDigit('0') : null,
          ),
          _KeyButton(
            icon: LucideIcons.delete,
            enabled: enabled,
            onPressed: enabled ? onBackspace : null,
          ),
        ],
      ),
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({
    this.label,
    this.icon,
    this.onPressed,
    required this.enabled,
  });

  final String? label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      backgroundColor: enabled ? ErpColors.surface : ErpColors.surfaceLow,
      side: const BorderSide(color: ErpColors.border),
      textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
    ),
    child: icon == null
        ? Text(
            label!,
            style: TextStyle(
              color: enabled ? ErpColors.charcoal : ErpColors.muted,
            ),
          )
        : Icon(
            icon,
            color: enabled ? ErpColors.slate : ErpColors.muted,
            size: 20,
          ),
  );
}
