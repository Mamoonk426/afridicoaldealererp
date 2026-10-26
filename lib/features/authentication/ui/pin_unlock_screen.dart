import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../providers/pin_setup_provider.dart';
import '../providers/pin_unlock_provider.dart';
import 'auth_brand_panel.dart';
import 'auth_window_bar.dart';
import 'login_screen.dart';

class PinUnlockScreen extends ConsumerWidget {
  const PinUnlockScreen({super.key});

  void _unlock(BuildContext context, WidgetRef ref) {
    final entered = ref.read(pinUnlockProvider);
    final configured = ref.read(pinSetupProvider).createPin;
    if (entered.length != 6) return;
    if (configured.isNotEmpty && entered != configured) {
      ref.read(pinUnlockProvider.notifier).clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Incorrect PIN. Please try again.')));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unlock service will be connected next.')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pin = ref.watch(pinUnlockProvider);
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
                Expanded(flex: compact ? 1 : 58, child: _UnlockPanel(pin: pin, onDigit: ref.read(pinUnlockProvider.notifier).addDigit, onBackspace: ref.read(pinUnlockProvider.notifier).removeDigit, onUnlock: () => _unlock(context, ref))),
              ]);
            }),
          ),
        ]),
      ),
    );
  }
}

class _UnlockPanel extends StatelessWidget {
  const _UnlockPanel({required this.pin, required this.onDigit, required this.onBackspace, required this.onUnlock});
  final String pin;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onUnlock;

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
                    Container(width: 52, height: 52, decoration: BoxDecoration(color: ErpColors.surfaceLow, borderRadius: BorderRadius.circular(12)), child: const Icon(LucideIcons.lock, color: ErpColors.charcoal, size: 25)),
                    Positioned(right: 1, top: 1, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: ErpColors.amber, shape: BoxShape.circle))),
                  ]),
                  const SizedBox(height: 16),
                  const Text('Welcome Back', style: TextStyle(color: ErpColors.charcoal, fontSize: 20, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 5),
                  const Text('Enter your 6-digit PIN to unlock the application.', textAlign: TextAlign.center, style: TextStyle(color: ErpColors.slate, fontSize: 14)),
                  const SizedBox(height: 26),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(6, (index) => Container(width: 44, height: 48, margin: EdgeInsets.only(right: index == 5 ? 0 : 10), decoration: BoxDecoration(color: ErpColors.canvas, borderRadius: BorderRadius.circular(8), border: Border.all(color: index == pin.length ? ErpColors.amber : ErpColors.borderStrong, width: index == pin.length ? 2 : 1)), child: Center(child: index < pin.length ? const Icon(LucideIcons.circle, color: ErpColors.charcoal, size: 10) : null)))),
                  const SizedBox(height: 26),
                  _Keypad(onDigit: onDigit, onBackspace: onBackspace),
                  const SizedBox(height: 24),
                  SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: pin.length == 6 ? onUnlock : null, child: const Text('Unlock'))),
                  const SizedBox(height: 16),
                  TextButton.icon(onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen())), icon: const Icon(LucideIcons.pencil, size: 16), label: const Text('Sign In with Password')),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onDigit, required this.onBackspace});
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
        ...keys.map((key) => _KeyButton(label: key, onPressed: () => onDigit(key))),
        const SizedBox.shrink(),
        _KeyButton(label: '0', onPressed: () => onDigit('0')),
        _KeyButton(icon: LucideIcons.delete, onPressed: onBackspace),
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({this.label, this.icon, required this.onPressed});
  final String? label;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(onPressed: onPressed, style: OutlinedButton.styleFrom(backgroundColor: ErpColors.surface, side: const BorderSide(color: ErpColors.border), textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)), child: icon == null ? Text(label!) : Icon(icon, color: ErpColors.slate, size: 20));
}
