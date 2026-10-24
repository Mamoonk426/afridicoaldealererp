import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/login_provider.dart';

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
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in service will be connected next.')));
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(loginFormProvider);
    return Scaffold(
      backgroundColor: const Color(0xfff8f9ff),
      body: SafeArea(
        child: Column(
          children: [
            _WindowBar(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 980;
                  return Row(
                    children: [
                      if (!compact) const Expanded(flex: 42, child: _BrandPanel()),
                      Expanded(flex: compact ? 1 : 58, child: _LoginPanel(form: form, formKey: _formKey, emailController: _emailController, passwordController: _passwordController, onSubmit: _submit)),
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

class _WindowBar extends StatelessWidget {
  const _WindowBar();

  @override
  Widget build(BuildContext context) => Container(
        height: 32,
        color: const Color(0xff141b2b),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            const Icon(Icons.terminal, color: Color(0xfffea619), size: 16),
            const SizedBox(width: 8),
            const Text('COAL TRADING ERP', style: TextStyle(color: Color(0xffd5e3fd), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
            const Spacer(),
            IconButton(onPressed: () {}, icon: const Icon(Icons.remove, size: 14), color: const Color(0xffd5e3fd), padding: EdgeInsets.zero, constraints: const BoxConstraints.tightFor(width: 34, height: 32)),
            IconButton(onPressed: () {}, icon: const Icon(Icons.check_box_outline_blank, size: 12), color: const Color(0xffd5e3fd), padding: EdgeInsets.zero, constraints: const BoxConstraints.tightFor(width: 34, height: 32)),
            IconButton(onPressed: () {}, icon: const Icon(Icons.close, size: 14), color: const Color(0xffd5e3fd), padding: EdgeInsets.zero, constraints: const BoxConstraints.tightFor(width: 34, height: 32)),
          ],
        ),
      );
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xff141b2b),
        padding: const EdgeInsets.fromLTRB(48, 40, 48, 34),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(width: 48, height: 48, decoration: BoxDecoration(color: const Color(0xff1c2438), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.change_history, color: Color(0xfffea619), size: 29)),
              const SizedBox(width: 12),
              const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(TextSpan(children: [TextSpan(text: 'Coal Trading ', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)), TextSpan(text: 'ERP', style: TextStyle(color: Color(0xfffea619), fontSize: 18, fontWeight: FontWeight.w600))])),
                SizedBox(height: 3),
                Text('BUSINESS MANAGEMENT SYSTEM', style: TextStyle(color: Color(0xff7d8497), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.5)),
              ]),
            ]),
            const Spacer(),
            const Text.rich(TextSpan(children: [TextSpan(text: 'Every Trade. Every Transaction.\n', style: TextStyle(color: Colors.white, fontSize: 31, height: 1.2, fontWeight: FontWeight.w700)), TextSpan(text: 'Under ', style: TextStyle(color: Colors.white, fontSize: 31, height: 1.2, fontWeight: FontWeight.w700)), TextSpan(text: 'Control.', style: TextStyle(color: Color(0xfffea619), fontSize: 31, height: 1.2, fontWeight: FontWeight.w700))])),
            const SizedBox(height: 14),
            const Text('One powerful workspace for coal purchases, sales, dispatches, and financial management.', style: TextStyle(color: Color(0xff7d8497), fontSize: 14, height: 1.5)),
            const SizedBox(height: 34),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: const Color(0xff182033), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: const [
                _FlowStep(icon: Icons.terrain_outlined, label: 'MINE'),
                _FlowConnector(),
                _FlowStep(icon: Icons.local_shipping_outlined, label: 'LOGISTICS'),
                _FlowConnector(),
                _FlowStep(icon: Icons.account_balance_outlined, label: 'TERMINAL'),
              ]),
            ),
            const Spacer(),
            const Text('v1.0.0  •  SECURE DESKTOP EDITION', style: TextStyle(color: Color(0xff7d8497), fontSize: 10, letterSpacing: 1.1)),
          ],
        ),
      );
}

class _FlowStep extends StatelessWidget {
  const _FlowStep({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Column(children: [Icon(icon, color: const Color(0xfffea619), size: 25), const SizedBox(height: 8), Text(label, style: const TextStyle(color: Color(0xffd5e3fd), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1))]);
}

class _FlowConnector extends StatelessWidget {
  const _FlowConnector();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 38, child: Divider(color: Color(0xff334155), thickness: 1));
}

class _LoginPanel extends StatelessWidget {
  const _LoginPanel({required this.form, required this.formKey, required this.emailController, required this.passwordController, required this.onSubmit});
  final LoginFormState form;
  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xfff8f9ff),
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
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xffe2e8f0))),
                  child: Padding(
                    padding: const EdgeInsets.all(52),
                    child: Form(
                  key: formKey,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Container(width: 60, height: 60, decoration: BoxDecoration(color: const Color(0xffe6eeff), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.lock_outline, color: Color(0xfffea619), size: 32)), const SizedBox(width: 20), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Welcome Back', style: TextStyle(color: Color(0xff111827), fontSize: 32, fontWeight: FontWeight.w700)), SizedBox(height: 5), Text('Sign in to access your business workspace.', style: TextStyle(color: Color(0xff45464c), fontSize: 15))]))]),
                    const SizedBox(height: 38),
                    _fieldLabel('Email Address'),
                    const SizedBox(height: 8),
                    TextFormField(controller: emailController, keyboardType: TextInputType.emailAddress, onChanged: (value) => _updateEmail(context, value), decoration: _inputDecoration(Icons.mail_outline, 'Enter your email address'), validator: (value) => value == null || value.trim().isEmpty ? 'Enter your email address' : null),
                    const SizedBox(height: 22),
                    _fieldLabel('Password'),
                    const SizedBox(height: 8),
                    TextFormField(controller: passwordController, obscureText: form.passwordObscured, onChanged: (value) => _updatePassword(context, value), decoration: _inputDecoration(Icons.lock_outline, 'Enter your password').copyWith(suffixIcon: IconButton(onPressed: () => context.findAncestorStateOfType<_LoginScreenState>()?.ref.read(loginFormProvider.notifier).togglePasswordVisibility(), icon: Icon(form.passwordObscured ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: const Color(0xff45464c)))), validator: (value) => value == null || value.isEmpty ? 'Enter your password' : null),
                    const SizedBox(height: 14),
                    Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 4, children: [Row(mainAxisSize: MainAxisSize.min, children: [Checkbox(value: form.rememberDevice, activeColor: const Color(0xfffea619), onChanged: (value) => context.findAncestorStateOfType<_LoginScreenState>()?.ref.read(loginFormProvider.notifier).setRememberDevice(value ?? false)), const Text('Remember this device', style: TextStyle(color: Color(0xff0d1c2f), fontSize: 14))]), TextButton(onPressed: () {}, child: const Text('Forgot Password?', style: TextStyle(color: Color(0xff855300), fontWeight: FontWeight.w600, fontSize: 14)))]),
                    const SizedBox(height: 18),
                    SizedBox(width: double.infinity, height: 56, child: ElevatedButton.icon(onPressed: form.isSubmitting ? null : onSubmit, icon: form.isSubmitting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xff111827))) : const Icon(Icons.arrow_forward, size: 21), label: Text(form.isSubmitting ? 'Signing In...' : 'Sign In'), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xfffea619), foregroundColor: const Color(0xff111827), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)))),
                    const SizedBox(height: 18),
                    const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.verified_user, color: Color(0xff069669), size: 19), SizedBox(width: 8), Flexible(child: Text('Secure access to your business records', style: TextStyle(color: Color(0xff45464c), fontSize: 13)))]),
                  ]),
                ),
                  ),
                ),
                const SizedBox(height: 14),
                TextButton.icon(onPressed: () {}, icon: const Icon(Icons.dialpad_outlined, size: 20), label: const Text('Unlock with PIN'), style: TextButton.styleFrom(foregroundColor: const Color(0xff45464c), textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
              ],
            ),
          ),
        ),
      );

  static TextStyle get _labelStyle => const TextStyle(color: Color(0xff0d1c2f), fontSize: 14, fontWeight: FontWeight.w600);
  static Widget _fieldLabel(String label) => Text(label, style: _LoginPanel._labelStyle);
  static InputDecoration _inputDecoration(IconData icon, String hint) => InputDecoration(prefixIcon: Icon(icon, color: const Color(0xff45464c)), hintText: hint, hintStyle: const TextStyle(color: Color(0xff76777d), fontSize: 14), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xffc6c6cd))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xffc6c6cd))), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xfffea619), width: 2)), contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14));

  void _updateEmail(BuildContext context, String value) => context.findAncestorStateOfType<_LoginScreenState>()?.ref.read(loginFormProvider.notifier).setEmail(value);
  void _updatePassword(BuildContext context, String value) => context.findAncestorStateOfType<_LoginScreenState>()?.ref.read(loginFormProvider.notifier).setPassword(value);
}
