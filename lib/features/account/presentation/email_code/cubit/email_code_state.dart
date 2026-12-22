import 'package:englizia/core/error/failure.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:equatable/equatable.dart';

/// Why the code can't be used as typed; each has its line under the boxes.
enum EmailCodeProblem {
  /// The server refused the code; another try is allowed.
  wrong,

  /// Its time passed, or the tries ran out: only a new code helps.
  expired,

  /// Today's codes for the address are used.
  dailyLimit,

  /// A guest's account can't take the email, which has an account: a new
  /// code signs in to it.
  hasAccount,
}

final class EmailCodeState extends Equatable {
  const EmailCodeState({
    required this.sent,
    required this.now,
    this.code = '',
    this.checking = false,
    this.resending = false,
    this.shakes = 0,
    this.problem,
    this.failure,
    this.session,
  });

  /// The code in use: when another may be asked for, and when it ends.
  final EmailCodeSent sent;

  /// The clock, ticking each second while the resend waits.
  final DateTime now;

  /// The digits typed so far.
  final String code;
  final bool checking;
  final bool resending;

  /// Counts refused codes; a change shakes the boxes.
  final int shakes;
  final EmailCodeProblem? problem;

  /// Why the last try failed otherwise (connection, server), with a retry.
  final Failure? failure;

  /// Signed in: handed to the router, which starts it.
  final SocialSession? session;

  bool get busy => checking || resending || session != null;

  bool get expired =>
      problem == EmailCodeProblem.expired || !now.isBefore(sent.expiresAt);

  /// What is left before another code may be asked for; zero when it may.
  Duration get resendLeft => sent.resendAt.isAfter(now)
      ? sent.resendAt.difference(now)
      : Duration.zero;

  bool get canResend =>
      !busy &&
      resendLeft == Duration.zero &&
      problem != EmailCodeProblem.dailyLimit;

  bool canCheck(int length) =>
      code.length == length &&
      !busy &&
      !expired &&
      problem != EmailCodeProblem.hasAccount;

  EmailCodeState copyWith({
    EmailCodeSent? sent,
    DateTime? now,
    String? code,
    bool? checking,
    bool? resending,
    int? shakes,
    EmailCodeProblem? Function()? problem,
    Failure? Function()? failure,
    SocialSession? session,
  }) => EmailCodeState(
    sent: sent ?? this.sent,
    now: now ?? this.now,
    code: code ?? this.code,
    checking: checking ?? this.checking,
    resending: resending ?? this.resending,
    shakes: shakes ?? this.shakes,
    problem: problem != null ? problem() : this.problem,
    failure: failure != null ? failure() : this.failure,
    session: session ?? this.session,
  );

  @override
  List<Object?> get props => [
    sent,
    now,
    code,
    checking,
    resending,
    shakes,
    problem,
    failure,
    session,
  ];
}
