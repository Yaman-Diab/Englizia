import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/wait_countdown.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_sender.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// A proof the server refused, said under its field.
enum OwnerProofProblem { password, code }

final class OwnerProofState extends Equatable {
  const OwnerProofState({
    required this.now,
    this.ways = const AccountWays(),
    this.signInWays = SignInWays.fallback,
    this.googling = false,
    this.sending = false,
    this.mailDown = false,
    this.codeSent,
    this.proved,
  });

  /// The account's own ways, which it confirms with.
  final AccountWays ways;

  /// The ways the panel has on: Telegram only while it is.
  final SignInWays signInWays;

  /// Google's sheet is open.
  final bool googling;

  /// A code is on its way to the email.
  final bool sending;

  /// The server can't send mail now (`auth.sign_in_method_off` to a code to
  /// confirm): the code isn't offered again here, but one already sent
  /// still stands.
  final bool mailDown;

  /// The code sent last: its boxes show, and «أعد الإرسال» waits for it.
  final EmailCodeSent? codeSent;

  /// The clock, ticking each second until a new code may be asked for.
  final DateTime now;

  /// Google or Telegram was proved: its proof waits for the change.
  final SignInMethod? proved;

  bool get password => ways.password;

  bool get google => ways.google;

  // The server sends a code to confirm to any account with an email,
  // whatever the panel's switch, as long as it can send mail; it says when
  // it can't (docs/api/me.md, question 4).
  bool get emailCode => ways.email != null && (!mailDown || codeSent != null);

  bool get telegram => ways.telegram && signInWays.telegram;

  /// The account has a way the app can confirm with: not an account that
  /// signs in with Apple alone, until Apple's sign-in is built.
  bool get any => password || google || emailCode || telegram;

  bool get busy => googling || sending;

  bool get canResend => switch (codeSent) {
    final sent? => !busy && !now.isBefore(sent.resendAt),
    null => false,
  };

  Duration get resendLeft => switch (codeSent) {
    final sent? when sent.resendAt.isAfter(now) => sent.resendAt.difference(
      now,
    ),
    _ => Duration.zero,
  };

  OwnerProofState copyWith({
    AccountWays? ways,
    SignInWays? signInWays,
    bool? googling,
    bool? sending,
    bool? mailDown,
    EmailCodeSent? Function()? codeSent,
    DateTime? now,
    SignInMethod? Function()? proved,
  }) => OwnerProofState(
    ways: ways ?? this.ways,
    signInWays: signInWays ?? this.signInWays,
    googling: googling ?? this.googling,
    sending: sending ?? this.sending,
    mailDown: mailDown ?? this.mailDown,
    codeSent: codeSent != null ? codeSent() : this.codeSent,
    now: now ?? this.now,
    proved: proved != null ? proved() : this.proved,
  );

  @override
  List<Object?> get props => [
    ways,
    signInWays,
    googling,
    sending,
    mailDown,
    codeSent,
    now,
    proved,
  ];
}

/// «أكّد أنك صاحب الحساب» (the backend's notes N-13, B-38 and N-33): one of
/// the account's ways shows it is its owner's before a change to it, its
/// deletion included. The password and the code are typed on the page;
/// Google is signed in to again; Telegram's number is shared again in its
/// bot. Each step answers its failure, for the page to say where it
/// belongs. A proof is kept here, never in the state: a state may be logged.
class OwnerProofCubit extends Cubit<OwnerProofState> {
  OwnerProofCubit(
    this._accounts,
    this._settings, {
    AccountWays ways = const AccountWays(),
    DateTime Function()? now,
  }) : _codes = EmailCodeSender(_accounts, now: now, toConfirm: true),
       _clock = WaitCountdown(now: now),
       super(OwnerProofState(ways: ways, now: (now ?? DateTime.now)()));

  final AccountRepository _accounts;
  final SettingsRepository _settings;
  final EmailCodeSender _codes;
  final WaitCountdown _clock;

  /// Google's or Telegram's, once proved.
  AccountProof? _proof;

  /// Reads which ways the panel has on; with none read, the app's own.
  Future<void> start() async {
    final result = await _settings.getSignInWays();
    if (isClosed) return;
    if (result case Ok(:final value)) emit(state.copyWith(signInWays: value));
  }

  /// The ways as read since (deletion reads them itself).
  void use(AccountWays ways) {
    if (ways == state.ways) return;
    _forget();
    emit(state.copyWith(ways: ways));
  }

  /// Signs in to Google again. Closing its sheet is no failure, and proves
  /// nothing.
  Future<Failure?> proveWithGoogle() async {
    if (state.busy || state.proved != null) return null;
    emit(state.copyWith(googling: true));
    final result = await _accounts.freshGoogleToken();
    if (isClosed) return null;
    switch (result) {
      case Ok(value: final token?):
        _proof = GoogleProof(token);
        emit(
          state.copyWith(googling: false, proved: () => SignInMethod.google),
        );
        return null;
      case Ok():
        emit(state.copyWith(googling: false));
        return null;
      case Err(:final failure):
        emit(state.copyWith(googling: false));
        return failure;
    }
  }

  /// Sends a code to the account's email, or a new one once the wait is
  /// over.
  Future<Failure?> sendCode() async {
    final email = state.ways.email;
    if (email == null || state.busy || state.proved != null) return null;
    if (state.codeSent != null && !state.canResend) return null;
    emit(state.copyWith(sending: true));
    final result = await _codes.send(email);
    if (isClosed) return null;
    switch (result) {
      case Ok(:final value):
        emit(
          state.copyWith(
            sending: false,
            codeSent: () => value,
            now: _clock.now(),
          ),
        );
        _clock.start(
          value.resendAt,
          onTick: (now) => emit(state.copyWith(now: now)),
          onEnd: (now) => emit(state.copyWith(now: now)),
        );
        return null;
      case Err(:final failure):
        emit(
          state.copyWith(
            sending: false,
            mailDown: failure.code == ApiErrorCodes.signInMethodOff,
          ),
        );
        return failure;
    }
  }

  /// Telegram's screens came back with the number shared.
  void telegramShared() {
    final proof = _accounts.takeTelegramProof();
    if (proof == null || isClosed) return;
    _proof = proof;
    emit(state.copyWith(proved: () => SignInMethod.telegram));
  }

  /// The proof to send: Google's or Telegram's once proved, else the [code]'s
  /// six digits, else the [password]. None while nothing confirms.
  AccountProof? proof({String password = '', String code = ''}) {
    if (_proof case final proof?) return proof;
    if (state.codeSent != null && code.length == codeLength) {
      return EmailCodeProof(code);
    }
    if (state.password && password.isNotEmpty) return PasswordProof(password);
    return null;
  }

  static const codeLength = 6;

  /// Where the refusal of [proof] belongs: under its field, or none (said
  /// in the band).
  static OwnerProofProblem? problemOf(Failure failure, AccountProof proof) =>
      switch ((proof, failure.code)) {
        (PasswordProof(), ApiErrorCodes.currentPasswordInvalid) =>
          OwnerProofProblem.password,
        // A wrong or ended code to confirm is `account.reauth_invalid`;
        // `auth.email_code_invalid` is the sign-in's (docs/api/me.md).
        (
          EmailCodeProof(),
          ApiErrorCodes.emailCodeInvalid || ApiErrorCodes.reauthInvalid,
        ) =>
          OwnerProofProblem.code,
        _ => null,
      };

  /// The server refused the proof sent: Google's token or Telegram's secret
  /// is of no more use.
  void refused(Failure failure) {
    const spent = {
      ApiErrorCodes.reauthInvalid,
      ApiErrorCodes.reauthRequired,
      ApiErrorCodes.telegramSecretInvalid,
    };
    if (spent.contains(failure.code)) _forget();
  }

  /// Before another change: nothing proved, and no code in sight.
  void reset() {
    _proof = null;
    _clock.cancel();
    if (isClosed || (state.proved == null && state.codeSent == null)) return;
    emit(state.copyWith(proved: () => null, codeSent: () => null));
  }

  void _forget() {
    if (_proof == null || isClosed) return;
    _proof = null;
    emit(state.copyWith(proved: () => null));
  }

  @override
  Future<void> close() {
    _clock.cancel();
    return super.close();
  }
}
