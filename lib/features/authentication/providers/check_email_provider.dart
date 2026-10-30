import 'package:flutter_riverpod/flutter_riverpod.dart';

class CheckEmailState {
  const CheckEmailState({this.isResending = false, this.resendCount = 0});

  final bool isResending;
  final int resendCount;

  CheckEmailState copyWith({bool? isResending, int? resendCount}) =>
      CheckEmailState(
        isResending: isResending ?? this.isResending,
        resendCount: resendCount ?? this.resendCount,
      );
}

class CheckEmailNotifier extends Notifier<CheckEmailState> {
  @override
  CheckEmailState build() => const CheckEmailState();

  Future<void> resend() async {
    if (state.isResending) return;
    state = state.copyWith(isResending: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    state = state.copyWith(
      isResending: false,
      resendCount: state.resendCount + 1,
    );
  }
}

final checkEmailProvider =
    NotifierProvider<CheckEmailNotifier, CheckEmailState>(
      CheckEmailNotifier.new,
    );
