import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/validators.dart';

class ForgotPasswordState {
  const ForgotPasswordState({this.email = '', this.isSubmitting = false});

  final String email;
  final bool isSubmitting;

  bool get isValid => Validators.isValidEmail(email);

  ForgotPasswordState copyWith({String? email, bool? isSubmitting}) => ForgotPasswordState(
        email: email ?? this.email,
        isSubmitting: isSubmitting ?? this.isSubmitting,
      );
}

class ForgotPasswordNotifier extends Notifier<ForgotPasswordState> {
  @override
  ForgotPasswordState build() => const ForgotPasswordState();

  void setEmail(String value) => state = state.copyWith(email: value);

  Future<bool> submit() async {
    if (!state.isValid) return false;
    state = state.copyWith(isSubmitting: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    state = state.copyWith(isSubmitting: false);
    return true;
  }
}

final forgotPasswordProvider = NotifierProvider<ForgotPasswordNotifier, ForgotPasswordState>(ForgotPasswordNotifier.new);
