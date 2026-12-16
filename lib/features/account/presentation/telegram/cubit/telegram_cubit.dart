import 'dart:async';

import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/wait_countdown.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/account/presentation/telegram/cubit/telegram_state.dart';
import 'package:englizia/features/account/presentation/telegram/telegram_args.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

export 'telegram_state.dart';

/// Signing in with Telegram's bot (N-33, design batch 6, row 3): the number
/// begins a request and opens the bot (`opens`), where the learner shares
/// it; the server is asked every `checkEvery`, and when the app comes back
/// to the front, until it answers. A new account takes onboarding's
/// answers. The session is handed on (`session`); a request to link or
/// confirm ends shared (`proved`).
class TelegramCubit extends Cubit<TelegramState> {
  TelegramCubit(this._accounts, this.args, {DateTime Function()? now})
    : _clock = WaitCountdown(now: now),
      super(TelegramState(now: (now ?? DateTime.now)()));

  final AccountRepository _accounts;
  final TelegramArgs args;

  /// Ticks until the request ends, for the time left.
  final WaitCountdown _clock;
  Timer? _poll;

  /// A check is on its way; another asked meanwhile is skipped.
  var _checking = false;

  /// Requests begin to sign in, not for a guest's upgrade: the number has
  /// an account.
  var _forSignIn = false;

  void countryCodeChanged(String value) {
    if (state.busy || state.step != TelegramStep.phone) return;
    emit(state.copyWith(countryCode: value, phoneProblem: () => null));
  }

  void numberChanged(String value) {
    if (state.busy || state.step != TelegramStep.phone) return;
    emit(state.copyWith(number: value, phoneProblem: () => null));
  }

  /// Begins a request for the number and opens the bot.
  Future<void> start() async {
    if (!state.canStart) return;
    if (!state.phoneValid) {
      emit(state.copyWith(phoneProblem: () => TelegramPhoneProblem.invalid));
      return;
    }
    emit(
      state.copyWith(
        starting: true,
        phoneProblem: () => null,
        failure: () => null,
      ),
    );
    final result = await _accounts.startTelegram(
      state.phone,
      forSignIn: _forSignIn,
      aim: args.aim,
    );
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(
          state.copyWith(
            starting: false,
            step: TelegramStep.waiting,
            request: () => value,
            now: _clock.now(),
            opens: state.opens + 1,
          ),
        );
        _watch(value);
      case Err(
        failure: RateLimitFailure(code: ApiErrorCodes.telegramDailyLimit),
      ):
        emit(
          state.copyWith(
            starting: false,
            phoneProblem: () => TelegramPhoneProblem.dailyLimit,
          ),
        );
      case Err(
            failure: ValidationFailure(:final fieldCodes, :final fieldErrors),
          )
          when fieldCodes.containsKey('phone') ||
              fieldErrors.containsKey('phone'):
        emit(
          state.copyWith(
            starting: false,
            phoneProblem: () => TelegramPhoneProblem.invalid,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(starting: false, failure: () => failure));
    }
  }

  /// Asks whether the number was shared. A failure while asking is left for
  /// the next ask: the request's end stops them.
  Future<void> check() async {
    if (state.step != TelegramStep.waiting || state.busy || _checking) return;
    _checking = true;
    final result = await _accounts.checkTelegram(answers: args.answers);
    _checking = false;
    if (isClosed || state.step != TelegramStep.waiting) return;
    switch (result) {
      case Ok(value: TelegramCheck(:final session?)):
        _stop();
        emit(state.copyWith(session: session));
      case Ok(value: TelegramCheck(status: TelegramStatus.verified))
          when args.aim != TelegramAim.account:
        _stop();
        emit(state.copyWith(proved: true));
      case Ok(value: TelegramCheck(status: TelegramStatus.mismatch)):
        _stop();
        emit(state.copyWith(step: TelegramStep.mismatch));
      case Ok(value: TelegramCheck(status: TelegramStatus.expired)) ||
          Err(
            failure: ValidationFailure(
              code: ApiErrorCodes.telegramSecretInvalid,
            ),
          ):
        _stop();
        emit(state.copyWith(step: TelegramStep.expired));
      case Err(failure: ConflictFailure()):
        _stop();
        emit(
          state.copyWith(
            step: TelegramStep.phone,
            request: () => null,
            hasAccount: true,
          ),
        );
      case Ok() || Err():
        break;
    }
  }

  /// Back to the number, kept for editing.
  void startOver() {
    if (state.busy) return;
    _stop();
    emit(
      state.copyWith(
        step: TelegramStep.phone,
        request: () => null,
        failure: () => null,
      ),
    );
  }

  /// A new request for the same number, after the last one ended.
  Future<void> tryAgain() async {
    startOver();
    await start();
  }

  /// The guest's account can't take the number: a request to sign in to the
  /// number's own account instead, leaving the guest.
  Future<void> signInInstead() async {
    if (state.busy || !state.hasAccount) return;
    _forSignIn = true;
    emit(state.copyWith(hasAccount: false));
    await start();
  }

  void _watch(TelegramRequest request) {
    _poll?.cancel();
    _poll = Timer.periodic(request.checkEvery, (_) => check());
    _clock.start(
      request.expiresAt,
      onTick: (now) => emit(state.copyWith(now: now)),
      onEnd: (now) {
        _stop();
        if (state.step == TelegramStep.waiting && !state.busy) {
          emit(state.copyWith(now: now, step: TelegramStep.expired));
        }
      },
    );
  }

  void _stop() {
    _poll?.cancel();
    _clock.cancel();
  }

  @override
  Future<void> close() {
    _stop();
    return super.close();
  }
}
