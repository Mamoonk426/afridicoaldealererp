import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../providers/auth_state_provider.dart';
import '../providers/pin_setup_provider.dart';
import 'auth_brand_panel.dart';
import 'auth_window_bar.dart';

class PinSetupScreen extends ConsumerStatefulWidget {
  const PinSetupScreen({super.key});

  @override
  ConsumerState<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends ConsumerState<PinSetupScreen> {
  final _createController = TextEditingController();
  final _confirmController = TextEditingController();
  final _createFocus = FocusNode();
  final _confirmFocus = FocusNode();

  @override
  void dispose() {
    _createController.dispose();
    _confirmController.dispose();
    _createFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    developer.log('Save PIN button clicked', name: 'PinSetupScreen');
    final state = ref.read(pinSetupProvider);
    if (state.createPin.length < 6) {
      ref
          .read(pinSetupProvider.notifier)
          .setErrorMessage('Please enter a 6-digit PIN.');
      _createFocus.requestFocus();
      return;
    }
    if (state.confirmPin.length < 6) {
      ref
          .read(pinSetupProvider.notifier)
          .setErrorMessage('Please confirm your 6-digit PIN.');
      _confirmFocus.requestFocus();
      return;
    }
    if (state.createPin != state.confirmPin) {
      _confirmController.clear();
      ref.read(pinSetupProvider.notifier).setConfirmPin('');
      ref
          .read(pinSetupProvider.notifier)
          .setErrorMessage('PINs do not match. Please re-enter.');
      _confirmFocus.requestFocus();
      return;
    }

    try {
      final success = await ref.read(pinSetupProvider.notifier).savePin();
      developer.log('savePin result: $success', name: 'PinSetupScreen');
      if (!mounted || !success) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PIN successfully configured! Device secured.'),
          backgroundColor: ErpColors.success,
        ),
      );
      ref.read(appAuthStateProvider.notifier).markUnlocked();
      // Unwind to the route root (AuthGate). With the authenticated state in
      // place, the gate renders AppShell; no direct push is needed.
      Navigator.of(
        context,
        rootNavigator: true,
      ).popUntil((route) => route.isFirst);
    } catch (e, stackTrace) {
      developer.log(
        'Unhandled exception in _save: $e',
        name: 'PinSetupScreen',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(pinSetupProvider);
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
                        child: _PinFormPanel(
                          state: state,
                          createController: _createController,
                          confirmController: _confirmController,
                          createFocus: _createFocus,
                          confirmFocus: _confirmFocus,
                          onSave: _save,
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

class _PinFormPanel extends ConsumerWidget {
  const _PinFormPanel({
    required this.state,
    required this.createController,
    required this.confirmController,
    required this.createFocus,
    required this.confirmFocus,
    required this.onSave,
  });
  final PinSetupState state;
  final TextEditingController createController;
  final TextEditingController confirmController;
  final FocusNode createFocus;
  final FocusNode confirmFocus;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    color: ErpColors.canvas,
    alignment: Alignment.center,
    padding: const EdgeInsets.all(32),
    child: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 530),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: ErpColors.surfaceLow,
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                  ),
                  child: const Icon(
                    LucideIcons.keyRound,
                    color: ErpColors.amber,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Secure Your Device',
                  style: TextStyle(
                    color: ErpColors.charcoal,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Create a 6-digit PIN for quick access to your app.',
                  style: TextStyle(color: ErpColors.slate, fontSize: 14),
                ),
                if (state.errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ErpColors.errorSurface,
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                      border: Border.all(
                        color: ErpColors.error.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      state.errorMessage!,
                      style: const TextStyle(
                        color: ErpColors.error,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 26),
                _PinEntry(
                  label: 'Create PIN',
                  value: state.createPin,
                  controller: createController,
                  focusNode: createFocus,
                  nextFocus: confirmFocus,
                  onChanged: ref.read(pinSetupProvider.notifier).setCreatePin,
                ),
                const SizedBox(height: 22),
                _PinEntry(
                  label: 'Confirm PIN',
                  value: state.confirmPin,
                  controller: confirmController,
                  focusNode: confirmFocus,
                  onChanged: ref.read(pinSetupProvider.notifier).setConfirmPin,
                ),
                const SizedBox(height: 18),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.info, color: ErpColors.slate, size: 16),
                    SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        'This PIN is used to unlock this device.',
                        style: TextStyle(color: ErpColors.slate, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: state.isSaving ? null : onSave,
                    child: Text(state.isSaving ? 'Saving PIN...' : 'Save PIN'),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.arrowLeft, size: 16),
                  label: const Text('Back to Sign In'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PinEntry extends StatelessWidget {
  const _PinEntry({
    required this.label,
    required this.value,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    this.nextFocus,
  });

  final String label;
  final String value;
  final TextEditingController controller;
  final FocusNode focusNode;
  final FocusNode? nextFocus;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          color: ErpColors.charcoal,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      ListenableBuilder(
        listenable: focusNode,
        builder: (context, _) => InkWell(
          onTap: () => focusNode.requestFocus(),
          borderRadius: BorderRadius.circular(ErpRadii.small),
          child: SizedBox(
            height: 56,
            child: Stack(
              children: [
                Row(
                  children: List.generate(6, (index) {
                    final active = index == value.length && focusNode.hasFocus;
                    return Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: index == 5 ? 0 : 8),
                        decoration: BoxDecoration(
                          color: index < value.length
                              ? ErpColors.surfaceLow
                              : ErpColors.canvas,
                          borderRadius: BorderRadius.circular(ErpRadii.small),
                          border: Border.all(
                            color: active
                                ? ErpColors.amber
                                : ErpColors.borderStrong,
                            width: active ? 2 : 1,
                          ),
                        ),
                        child: Center(
                          child: index < value.length
                              ? const Text(
                                  '•',
                                  style: TextStyle(
                                    color: ErpColors.charcoal,
                                    fontSize: 28,
                                    height: .8,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    );
                  }),
                ),
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.0,
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      showCursor: false,
                      autofocus: label == 'Create PIN',
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (val) {
                        onChanged(val);
                        if (val.length == 6 && nextFocus != null) {
                          nextFocus!.requestFocus();
                        }
                      },
                      decoration: const InputDecoration(
                        filled: false,
                        fillColor: Colors.transparent,
                        counterText: '',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
