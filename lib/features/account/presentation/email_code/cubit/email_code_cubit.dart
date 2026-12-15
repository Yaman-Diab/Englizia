import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/wait_countdown.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/account/presentation/email_code/cubit/email_code_state.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_args.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_sender.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'email_code_state.dart';

/// «أدخل الرمز» (N-33, design batch 6): the code sent by email signs in, or
/// makes the account with its name and answers. The last digit checks it.
/// A refused code clears the boxes and shakes them; the fifth, or one past
/// its time, has ended, and only a new code helps, asked for once the
/// server's wait is over. The session is handed on (`session`).
class EmailCodeCubit extends Cubit<EmailCodeState> {
  EmailCodeCubit(this._accounts, this.args, {DateTime Function()? now})
    : _clock = WaitCountdown(now: now),
      super(EmailCodeState(sent: args.sent, now: (now ?? DateTime.now)())) {
    _tick();
  }

  final AccountRepository _accounts;
  final EmailCodeArgs args;

  /// Ticks until the code ends: the resend's wait and the end both count
  /// from the clock in the state.
  final WaitCountdown _clock;

  /// The code's digits (the note N-33).
  static const length = 6;

  /// Refused codes that end one.
  // ASSUMPTION(api): the note's fifth wrong code ends it, and the answer is
  // the same `auth.email_code_invalid` as a wrong one (docs/api/auth.md).
  static const tries = 5;

  /// Wrong codes since this one was sent.
  var _wrong = 0;

  /// Codes are asked for to sign in, not for a guest's upgrade: the email
  /// has an account.
  var _forSignIn = false;

  /// The last try was a new code, so a retry asks for one again.
  var _lastResent = false;

  void codeChanged(String value) {
    if (state.busy || value == state.code) return;
    emit(
      state.copyWith(
        code: value,
        problem: state.problem == EmailCodeProblem.wrong ? () => null : null,
        failure: () => null,
      ),
    );
    if (value.length == length) check();
  }

  Future<void> retry() => _lastResent ? _send() : check();

  Future<void> check() async {
    if (!state.canCheck(length)) return;
    _lastResent = false;
    emit(state.copyWith(checking: true, failure: () => null));
    final result = await _accounts.signInWithEmailCode(
      email: args.email,
      code: state.code,
      name: args.name,
      answers: args.answers,
    );
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        _clock.cancel();
        emit(state.copyWith(checking: false, session: value));
      case Err(
        failure: ValidationFailure(code: ApiErrorCodes.emailCodeInvalid),
      ):
        _wrong++;
        final now = _clock.now();
        final ended = _wrong >= tries || !now.isBefore(state.sent.expiresAt);
        emit(
          state.copyWith(
            checking: false,
            code: '',
            now: now,
            shakes: state.shakes + 1,
            problem: () =>
                ended ? EmailCodeProblem.expired : EmailCodeProblem.wrong,
          ),
        );
      case Err(failure: ConflictFailure()):
        emit(
          state.copyWith(
            checking: false,
            code: '',
            problem: () => EmailCodeProblem.hasAccount,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(checking: false, failure: () => failure));
    }
  }

  /// A new code, once the server's wait is over.
  Future<void> resend() async {
    if (state.canResend) await _send();
  }

  /// The guest's account can't take the email: a code to sign in to the
  /// email's own account instead, leaving the guest.
  Future<void> signInInstead() async {
    if (state.busy || state.problem != EmailCodeProblem.hasAccount) return;
    _forSignIn = true;
    await _send();
  }

  Future<void> _send() async {
    _lastResent = true;
    emit(state.copyWith(resending: true, failure: () => null));
    final result = await _accounts.sendEmailCode(
      args.email,
      forSignIn: _forSignIn,
    );
    if (isClosed) return;
    final now = _clock.now();
    switch (result) {
      case Ok(:final value):
        _wrong = 0;
        emit(
          state.copyWith(
            sent: value,
            now: now,
            code: '',
            resending: false,
            problem: () => null,
          ),
        );
        _tick();
      case Err(failure: RateLimitFailure(code: ApiErrorCodes.codeDailyLimit)):
        emit(
          state.copyWith(
            resending: false,
            now: now,
            problem: () => EmailCodeProblem.dailyLimit,
          ),
        );
      case Err(failure: RateLimitFailure(:final retryAfter)):
        emit(
          state.copyWith(
            resending: false,
            now: now,
            sent: EmailCodeSent(
              resendAt: now.add(retryAfter ?? EmailCodeSender.defaultWait),
              expiresAt: state.sent.expiresAt,
            ),
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(resending: false, failure: () => failure));
    }
  }

  void _tick() => _clock.start(
    state.sent.expiresAt,
    onTick: (now) => emit(state.copyWith(now: now)),
    onEnd: (now) => emit(state.copyWith(now: now)),
  );

  @override
  Future<void> close() {
    _clock.cancel();
    return super.close();
  }
}
