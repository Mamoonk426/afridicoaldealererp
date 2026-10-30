import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/app_shell.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/security/pin_storage_service.dart';
import '../providers/auth_state_provider.dart';
import '../providers/pin_unlock_provider.dart';
import 'auth_brand_panel.dart';
import 'auth_window_bar.dart';
import 'login_screen.dart';

class PinUnlockScreen extends ConsumerWidget {
  const PinUnlockScreen({super.key});

  Future<void> _unlock(BuildContext context, WidgetRef ref) async {
    final result = await ref.read(pinUnlockProvider.notifier).verify();
    if (!context.mounted) return;

    if (result == PinVerificationResult.success) {
      ref.read(appAuthStateProvider.notifier).markUnlocked();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const AppShell()),
      );
    } else if (result == PinVerificationResult.lockedOut) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Too many attempts. Device locked for 10 minutes.'),
          backgroundColor: ErpColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(pinUnlockProvider);
    return Scaffold(
      backgroundColor: ErpColors.canvas,
      body: SafeArea(
        child: Column(children: [
          const AuthWindowBar(),
          Expanded(
            child: LayoutBuilder(builder: (context, constraints) {
              final compact = constraints.maxWidth < 980;
              return Row(children: [
                if (!compact) const Expanded(flex: 42, child: AuthBrandPanel()),
                Expanded(
                  flex: compact ? 1 : 58,
                  child: _UnlockPanel(
                    state: state,
                    onDigit: ref.read(pinUnlockProvider.notifier).addDigit,
                    onBackspace: ref.read(pinUnlockProvider.notifier).removeDigit,
                    onUnlock: () => _unlock(context, ref),
                  ),
                ),
              ]);
            }),
          ),
        ]),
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
  Widget build(BuildContext context) => Container(
        color: ErpColors.canvas,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(36),
                child: Column(children: [
                  Stack(children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: ErpColors.surfaceLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        state.isLockedOut ? LucideIcons.lockKeyhole : LucideIcons.lock,
                        color: state.isLockedOut ? ErpColors.error : ErpColors.charcoal,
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
                          color: state.isLockedOut ? ErpColors.error : ErpColors.amber,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ]),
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
                        : 'Enter your 6-digit PIN to unlock the application.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: state.isLockedOut ? ErpColors.error : ErpColors.slate,
                      fontSize: 14,
                    ),
                  ),
                  if (state.isLockedOut) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: ErpColors.errorSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: ErpColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(LucideIcons.clock, color: ErpColors.error, size: 18),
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
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: ErpColors.errorSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: ErpColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        state.errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: ErpColors.error, fontSize: 13),
                      ),
                    ),
                  ],
                  const SizedBox(height: 26),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      6,
                      (index) => Container(
                        width: 44,
                        height: 48,
                        margin: EdgeInsets.only(right: index == 5 ? 0 : 10),
                        decoration: BoxDecoration(
                          color: state.isLockedOut ? ErpColors.surfaceLow : ErpColors.canvas,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: state.isLockedOut
                                ? ErpColors.border
                                : index == state.enteredPin.length
                                    ? ErpColors.amber
                                    : ErpColors.borderStrong,
                            width: index == state.enteredPin.length ? 2 : 1,
                          ),
                        ),
                        child: Center(
                          child: index < state.enteredPin.length
                              ? const Icon(LucideIcons.circle,
                                  color: ErpColors.charcoal, size: 10)
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  _Keypad(
                    enabled: !state.isLockedOut,
                    onDigit: onDigit,
                    onBackspace: onBackspace,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: (!state.isLockedOut && state.enteredPin.length == 6)
                          ? onUnlock
                          : null,
                      child: Text(
                        state.isLockedOut
                            ? 'Locked (${_formatDuration(state.lockoutRemaining)})'
                            : 'Unlock',
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ),
                    icon: const Icon(LucideIcons.pencil, size: 16),
                    label: const Text('Sign In with Password'),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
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
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.1,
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
