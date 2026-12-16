import 'package:englizia/core/error/failure.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:equatable/equatable.dart';

/// Telegram's four screens (design batch 6, row 3).
enum TelegramStep {
  /// «رقم هاتفك»: the number, then «افتح تلغرام».
  phone,

  /// «بانتظار تلغرام»: the bot is open, asked until the number is shared.
  waiting,

  /// «الرقم مختلف»: the number shared isn't the one typed.
  mismatch,

  /// «انتهت المدة»: the request ended before the number was shared.
  expired,
}

/// Why the number can't begin a request, said under it.
enum TelegramPhoneProblem {
  /// Not a number in the international form.
  invalid,

  /// The number's tries of the day are used.
  dailyLimit,
}

final class TelegramState extends Equatable {
  const TelegramState({
    required this.now,
    this.step = TelegramStep.phone,
    this.countryCode = TelegramState.defaultCountryCode,
    this.number = '',
    this.starting = false,
    this.request,
    this.opens = 0,
    this.phoneProblem,
    this.hasAccount = false,
    this.failure,
    this.session,
    this.proved = false,
  });

  // ASSUMPTION(design): Syria's code first, as the design's example; the
  // learner may write any other (STATUS D-154).
  static const defaultCountryCode = '+963';

  final TelegramStep step;

  /// The country's code as typed, with its `+`.
  final String countryCode;

  /// The number as typed, without the country's code.
  final String number;

  /// A request is being begun.
  final bool starting;

  /// The request under way: its code, the bot's link and its end. Its
  /// secret stays in the repository.
  final TelegramRequest? request;

  /// Grows each time a request begins: the page opens its bot.
  final int opens;

  /// The clock, ticking each second while waiting.
  final DateTime now;

  final TelegramPhoneProblem? phoneProblem;

  /// A guest's account can't take the number, which has an account: a new
  /// request signs in to it.
  final bool hasAccount;

  /// Why the last try failed otherwise (connection, server), with a retry.
  final Failure? failure;

  /// Signed in: handed to the router, which starts it.
  final SocialSession? session;

  /// A request to link or confirm was shared: its secret waits in the
  /// repository for the change it goes with.
  final bool proved;

  /// The number in the international form the server takes: `+`, the
  /// country's code, then the number without its leading zeros.
  String get phone {
    final local = number.replaceAll(RegExp('[^0-9]'), '');
    return '+$_code${local.replaceFirst(RegExp('^0+'), '')}';
  }

  String get _code => countryCode.replaceAll(RegExp('[^0-9]'), '');

  /// A country's code of one to three digits, then `+` and 8 to 15 digits in
  /// all (the server's rule, `phone_format`).
  bool get phoneValid =>
      RegExp(r'^[1-9][0-9]{0,2}$').hasMatch(_code) &&
      RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(phone);

  bool get busy => starting || session != null || proved;

  bool get canStart =>
      number.isNotEmpty && _code.isNotEmpty && !busy && !hasAccount;

  /// What is left of the request; zero once it ended.
  Duration get timeLeft => switch (request) {
    final request? when request.expiresAt.isAfter(now) =>
      request.expiresAt.difference(now),
    _ => Duration.zero,
  };

  TelegramState copyWith({
    TelegramStep? step,
    String? countryCode,
    String? number,
    bool? starting,
    TelegramRequest? Function()? request,
    int? opens,
    DateTime? now,
    TelegramPhoneProblem? Function()? phoneProblem,
    bool? hasAccount,
    Failure? Function()? failure,
    SocialSession? session,
    bool? proved,
  }) => TelegramState(
    step: step ?? this.step,
    countryCode: countryCode ?? this.countryCode,
    number: number ?? this.number,
    starting: starting ?? this.starting,
    request: request != null ? request() : this.request,
    opens: opens ?? this.opens,
    now: now ?? this.now,
    phoneProblem: phoneProblem != null ? phoneProblem() : this.phoneProblem,
    hasAccount: hasAccount ?? this.hasAccount,
    failure: failure != null ? failure() : this.failure,
    session: session ?? this.session,
    proved: proved ?? this.proved,
  );

  @override
  List<Object?> get props => [
    step,
    countryCode,
    number,
    starting,
    request,
    opens,
    now,
    phoneProblem,
    hasAccount,
    failure,
    session,
    proved,
  ];
}
