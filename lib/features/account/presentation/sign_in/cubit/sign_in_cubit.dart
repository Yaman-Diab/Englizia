import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/state/wait_countdown.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/entities/new_account.dart';
import 'package:englizia/features/account/domain/entities/social_provider.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_sender.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class SignInState extends Equatable {
  const SignInState({
    required this.now,
    this.ways = SignInWays.fallback,
    this.byCode = false,
    this.email = '',
    this.password = '',
    this.sending = false,
    this.signingInWith,
    this.wrongTries = 0,
    this.wrongCredentials = false,
    this.lockedUntil,
    this.wait,
    this.lockedOut = false,
    this.failure,
    this.session,
    this.signedInWith,
    this.keptGuest = false,
    this.codeSent,
    this.codeOpens = 0,
    this.emailProblem,
  });

  /// The ways the panel has on (`system/config`'s `signIn`).
  final SignInWays ways;

  /// The email signs in with a code sent to it, not its password (N-33).
  final bool byCode;

  final String email;
  final String password;

  /// Signing in with the email and password.
  final bool sending;

  /// The provider signing in, whose button waits; null otherwise. It stays
  /// once signed in, until the screen is left.
  final SocialProvider? signingInWith;

  /// Counts refused sign-ins; a change shakes the password field.
  final int wrongTries;

  /// The last try was refused: one message whether or not the email has an
  /// account, so the screen never tells which emails are registered.
  final bool wrongCredentials;

  /// Too many tries: signing in waits until then (the server's wait).
  final DateTime? lockedUntil;

  /// The server's wait, as it said it when the tries ran out.
  final Duration? wait;

  /// The wait is the account's, locked after its wrong passwords; otherwise
  /// this phone's address asked too often.
  final bool lockedOut;

  /// The clock, ticking each second while locked.
  final DateTime now;

  /// Why the last try failed otherwise (connection, server), with a retry.
  final Failure? failure;

  /// The signed-in session, handed to the router. Null until then.
  final AuthTokens? session;

  /// The provider [session] came from; null for the email's.
  final SocialProvider? signedInWith;

  /// [session] is this phone's guest account, upgraded: its progress stays.
  final bool keptGuest;

  /// The code just sent to [email], for «أدخل الرمز», opened each time
  /// [codeOpens] grows.
  final EmailCodeSent? codeSent;
  final int codeOpens;

  /// Why the email can't take a code; null once edited.
  final EmailRefusal? emailProblem;

  /// The email may sign in by its password, or by a code: whichever the
  /// panel has on, and both when it has both.
  bool get canUsePassword => ways.password;
  bool get canUseCode => ways.emailCode;

  bool get filled => email.trim().isNotEmpty && (byCode || password.isNotEmpty);

  /// A sign-in is on its way, by any way.
  bool get busy => sending || signingInWith != null;

  /// What is left of the wait; zero when not locked.
  Duration get waitLeft => switch (lockedUntil) {
    final until? when until.isAfter(now) => until.difference(now),
    _ => Duration.zero,
  };

  /// The password's lock; a code is the server's to refuse.
  bool get locked => !byCode && waitLeft > Duration.zero;

  bool get canSubmit => filled && !busy && !locked && ways.email;

  SignInState copyWith({
    SignInWays? ways,
    bool? byCode,
    String? email,
    String? password,
    bool? sending,
    SocialProvider? Function()? signingInWith,
    int? wrongTries,
    bool? wrongCredentials,
    DateTime? Function()? lockedUntil,
    Duration? wait,
    bool? lockedOut,
    DateTime? now,
    Failure? Function()? failure,
    AuthTokens? session,
    SocialProvider? signedInWith,
    bool? keptGuest,
    EmailCodeSent? codeSent,
    int? codeOpens,
    EmailRefusal? Function()? emailProblem,
  }) => SignInState(
    ways: ways ?? this.ways,
    byCode: byCode ?? this.byCode,
    email: email ?? this.email,
    password: password ?? this.password,
    sending: sending ?? this.sending,
    signingInWith: signingInWith != null ? signingInWith() : this.signingInWith,
    wrongTries: wrongTries ?? this.wrongTries,
    wrongCredentials: wrongCredentials ?? this.wrongCredentials,
    lockedUntil: lockedUntil != null ? lockedUntil() : this.lockedUntil,
    wait: wait ?? this.wait,
    lockedOut: lockedOut ?? this.lockedOut,
    now: now ?? this.now,
    failure: failure != null ? failure() : this.failure,
    session: session ?? this.session,
    signedInWith: signedInWith ?? this.signedInWith,
    keptGuest: keptGuest ?? this.keptGuest,
    codeSent: codeSent ?? this.codeSent,
    codeOpens: codeOpens ?? this.codeOpens,
    emailProblem: emailProblem != null ? emailProblem() : this.emailProblem,
  );

  @override
  List<Object?> get props => [
    ways,
    byCode,
    email,
    password,
    sending,
    signingInWith,
    wrongTries,
    wrongCredentials,
    lockedUntil,
    wait,
    lockedOut,
    now,
    failure,
    session,
    signedInWith,
    keptGuest,
    codeSent,
    codeOpens,
    emailProblem,
  ];
}

/// Sign-in with email or Google (requirements v3.0 §5.1, design "Login v2").
/// Wrong credentials keep the email and clear the password; too many tries
/// wait the server's time, counted down here; a failed connection keeps both
/// for a retry, which repeats the way that failed. Google signs in, or makes
/// the account on its first time. The session is handed on
/// (`SignInState.session`).
///
/// Where the panel has the code by email on, the email takes a code first
/// (N-33, design batch 6): «أرسل الرمز» opens «أدخل الرمز», and the password
/// is a link away while it is on too. [preferPassword] starts with the
/// password, just set.
class SignInCubit extends Cubit<SignInState> {
  SignInCubit(
    this._accounts,
    this._settings, {
    String email = '',
    this.preferPassword = false,
    DateTime Function()? now,
  }) : _countdown = WaitCountdown(now: now),
       _codes = EmailCodeSender(_accounts, now: now),
       super(SignInState(email: email, now: (now ?? DateTime.now)()));

  final AccountRepository _accounts;
  final SettingsRepository _settings;
  final WaitCountdown _countdown;
  final bool preferPassword;
  final EmailCodeSender _codes;

  /// The provider of the last try; null for the email's.
  SocialProvider? _lastTried;

  /// A 429 with no `Retry-After`, which the server always sends (the
  /// backend, 2026-12-16): the lock's five minutes.
  static const defaultWait = Duration(minutes: 5);

  /// Reads the ways the panel has on; until then, and when they can't be
  /// read, the ways the app always had.
  Future<void> start() => _loadWays();

  Future<void> _loadWays({bool fresh = false}) async {
    final result = await _settings.getSignInWays(fresh: fresh);
    if (isClosed) return;
    final ways = switch (result) {
      Ok(:final value) => value,
      Err() => SignInWays.fallback,
    };
    emit(
      state.copyWith(
        ways: ways,
        byCode: ways.emailCode && (!ways.password || !preferPassword),
      ),
    );
  }

  /// Swaps the password for a code, or back, when the panel has both on.
  void useCode(bool value) {
    if (state.busy || value == state.byCode) return;
    if (value ? !state.canUseCode : !state.canUsePassword) return;
    emit(
      state.copyWith(
        byCode: value,
        password: '',
        wrongCredentials: false,
        emailProblem: () => null,
        failure: () => null,
      ),
    );
  }

  void emailChanged(String value) {
    if (!state.busy) {
      emit(state.copyWith(email: value, emailProblem: () => null));
    }
  }

  void passwordChanged(String value) {
    if (!state.busy) emit(state.copyWith(password: value));
  }

  /// Repeats the try that failed, by the same way.
  Future<void> retry() => switch (_lastTried) {
    SocialProvider.google => signInWithGoogle(),
    _ => submit(),
  };

  /// A failure naming a way the panel turned off reads the ways again.
  void _failed(Failure failure, SignInState next) {
    emit(next.copyWith(failure: () => failure));
    if (failure.code == ApiErrorCodes.signInMethodOff) {
      _loadWays(fresh: true);
    }
  }

  /// Opens Google's sheet; closing it changes nothing. The server's lock
  /// on the password doesn't stop it.
  Future<void> signInWithGoogle() async {
    if (state.busy) return;
    _lastTried = SocialProvider.google;
    emit(
      state.copyWith(
        signingInWith: () => SocialProvider.google,
        wrongCredentials: false,
        failure: () => null,
      ),
    );
    final result = await _accounts.signInWithGoogle();
    if (isClosed) return;
    switch (result) {
      case Ok(:final value?):
        emit(
          state.copyWith(
            session: value.tokens,
            signedInWith: SocialProvider.google,
            keptGuest: value.keptGuest,
          ),
        );
      case Ok():
        emit(state.copyWith(signingInWith: () => null));
      case Err(:final failure):
        _failed(failure, state.copyWith(signingInWith: () => null));
    }
  }

  Future<void> submit() async {
    if (!state.canSubmit) return;
    _lastTried = null;
    if (state.byCode) return _sendCode();
    emit(
      state.copyWith(
        sending: true,
        wrongCredentials: false,
        failure: () => null,
      ),
    );
    final result = await _accounts.signIn(
      email: state.email,
      password: state.password,
    );
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(sending: false, session: value));
      case Err(failure: UnauthorizedFailure()):
        emit(
          state.copyWith(
            sending: false,
            password: '',
            wrongCredentials: true,
            wrongTries: state.wrongTries + 1,
          ),
        );
      case Err(failure: RateLimitFailure(:final retryAfter, :final code)):
        final now = _countdown.now();
        final wait = retryAfter ?? defaultWait;
        final until = now.add(wait);
        emit(
          state.copyWith(
            sending: false,
            password: '',
            now: now,
            lockedUntil: () => until,
            wait: wait,
            lockedOut: code == ApiErrorCodes.lockedOut,
          ),
        );
        _countdown.start(
          until,
          onTick: (now) => emit(state.copyWith(now: now)),
          onEnd: (now) =>
              emit(state.copyWith(now: now, lockedUntil: () => null)),
        );
      case Err(:final failure):
        _failed(failure, state.copyWith(sending: false));
    }
  }

  /// Sends a code to the email and opens «أدخل الرمز» with it.
  Future<void> _sendCode() async {
    final email = state.email.trim();
    if (!AccountRules.isEmail(email)) {
      emit(state.copyWith(emailProblem: () => EmailRefusal.invalid));
      return;
    }
    emit(
      state.copyWith(
        sending: true,
        emailProblem: () => null,
        failure: () => null,
      ),
    );
    final result = await _codes.send(email);
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(
          state.copyWith(
            sending: false,
            codeSent: value,
            codeOpens: state.codeOpens + 1,
          ),
        );
      case Err(:final failure) when EmailRefusal.of(failure) != null:
        emit(
          state.copyWith(
            sending: false,
            emailProblem: () => EmailRefusal.of(failure),
          ),
        );
      case Err(:final failure):
        _failed(failure, state.copyWith(sending: false));
    }
  }

  @override
  Future<void> close() {
    _countdown.cancel();
    return super.close();
  }
}
