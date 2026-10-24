import 'package:flutter_riverpod/flutter_riverpod.dart';

class LoginFormState {
  const LoginFormState({
    this.email = '',
    this.password = '',
    this.rememberDevice = true,
    this.passwordObscured = true,
    this.isSubmitting = false,
  });

  final String email;
  final String password;
  final bool rememberDevice;
  final bool passwordObscured;
  final bool isSubmitting;

  bool get isValid => email.trim().isNotEmpty && password.isNotEmpty;

  LoginFormState copyWith({
    String? email,
    String? password,
    bool? rememberDevice,
    bool? passwordObscured,
    bool? isSubmitting,
  }) {
    return LoginFormState(
      email: email ?? this.email,
      password: password ?? this.password,
      rememberDevice: rememberDevice ?? this.rememberDevice,
      passwordObscured: passwordObscured ?? this.passwordObscured,
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }
}

class LoginFormNotifier extends Notifier<LoginFormState> {
  @override
  LoginFormState build() => const LoginFormState();

  void setEmail(String value) => state = state.copyWith(email: value);

  void setPassword(String value) => state = state.copyWith(password: value);

  void setRememberDevice(bool value) => state = state.copyWith(rememberDevice: value);

  void togglePasswordVisibility() => state = state.copyWith(passwordObscured: !state.passwordObscured);

  Future<bool> submit() async {
    if (!state.isValid) return false;
    state = state.copyWith(isSubmitting: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    state = state.copyWith(isSubmitting: false);
    return true;
  }
}

final loginFormProvider = NotifierProvider<LoginFormNotifier, LoginFormState>(LoginFormNotifier.new);
