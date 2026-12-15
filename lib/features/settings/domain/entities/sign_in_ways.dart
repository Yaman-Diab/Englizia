import 'package:equatable/equatable.dart';

/// The ways into an account the control panel has on (`system/config`'s
/// `signIn`, N-33). A way that is off is not offered.
final class SignInWays extends Equatable {
  const SignInWays({
    this.password = true,
    this.emailCode = false,
    this.google = true,
    this.apple = true,
    this.telegram = false,
    this.guest = true,
  });

  /// Until the server says: the ways there were before the panel could turn
  /// them off.
  static const fallback = SignInWays();

  /// An email and its password.
  final bool password;

  /// A six-digit code sent by email, in the password's place.
  final bool emailCode;
  final bool google;

  /// Also offered on iOS only (requirements §27).
  final bool apple;

  /// Telegram's bot, which confirms the phone's number.
  final bool telegram;

  /// «لاحقًا» on "save progress": this phone's guest account (ADR 10).
  final bool guest;

  /// An email is asked for by one way or the other.
  bool get email => password || emailCode;

  @override
  List<Object?> get props => [
    password,
    emailCode,
    google,
    apple,
    telegram,
    guest,
  ];
}
