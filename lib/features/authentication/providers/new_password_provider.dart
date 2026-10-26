import 'package:flutter_riverpod/flutter_riverpod.dart';

class NewPasswordState {
  const NewPasswordState({this.password = '', this.confirmPassword = '', this.isSubmitting = false});

  final String password;
  final String confirmPassword;
  final bool isSubmitting;

  bool get isValid => password.length >= 8 && password == confirmPassword;

  NewPasswordState copyWith({String? password, String? confirmPassword, bool? isSubmitting}) => NewPasswordState(
        password: password ?? this.password,
        confirmPassword: confirmPassword ?? this.confirmPassword,
        isSubmitting: isSubmitting ?? this.isSubmitting,
      );
}

class NewPasswordNotifier extends Notifier<NewPasswordState> {
  @override
  NewPasswordState build() => const NewPasswordState();

  void setPassword(String value) => state = state.copyWith(password: value);

  void setConfirmPassword(String value) => state = state.copyWith(confirmPassword: value);

  Future<bool> submit() async {
    if (!state.isValid) return false;
    state = state.copyWith(isSubmitting: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    state = state.copyWith(isSubmitting: false);
    return true;
  }
}

final newPasswordProvider = NotifierProvider<NewPasswordNotifier, NewPasswordState>(NewPasswordNotifier.new);
final newPasswordObscuredProvider = StateProvider<bool>((ref) => true);
final confirmPasswordObscuredProvider = StateProvider<bool>((ref) => true);
