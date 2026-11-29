import 'package:englizia/core/session/auth_tokens.dart';
import 'package:equatable/equatable.dart';

/// A session from Google or Apple, which sign in and sign up in one step.
final class SocialSession extends Equatable {
  const SocialSession({
    required this.tokens,
    required this.isNewAccount,
    this.keptGuest = false,
    this.hasPlan = true,
    this.tookAnswers = false,
  });

  final AuthTokens tokens;

  /// The sign-in made the account, so it has no plan yet: onboarding's
  /// answers belong with it.
  final bool isNewAccount;

  /// This phone's guest account took the sign-in and became a member's: the
  /// same account, its progress and what the phone keeps for it stay.
  final bool keptGuest;

  /// The account has been through onboarding (`user.onboardedAt`). One that
  /// existed without it was made by a sign-in that gave no answers.
  final bool hasPlan;

  /// Onboarding's answers were given to it with this sign-in: it goes on as
  /// a new account does, not to a plan of its own.
  final bool tookAnswers;

  SocialSession copyWith({bool? tookAnswers}) => SocialSession(
    tokens: tokens,
    isNewAccount: isNewAccount,
    keptGuest: keptGuest,
    hasPlan: hasPlan,
    tookAnswers: tookAnswers ?? this.tookAnswers,
  );

  @override
  List<Object?> get props => [
    tokens,
    isNewAccount,
    keptGuest,
    hasPlan,
    tookAnswers,
  ];
}
