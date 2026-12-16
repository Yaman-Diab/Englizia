import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:equatable/equatable.dart';

/// A sign-in through Telegram's bot, begun (N-33): the learner opens [link]
/// and shares their number there, while the app asks every [checkEvery]
/// whether they did. Its secret stays with the repository, never here.
final class TelegramRequest extends Equatable {
  const TelegramRequest({
    required this.code,
    required this.link,
    required this.expiresAt,
    required this.checkEvery,
  });

  /// What the bot shows, so the learner sees it is this request.
  final String code;

  /// Opens the bot in Telegram.
  final Uri link;

  /// The request ends then, shared or not.
  final DateTime expiresAt;
  final Duration checkEvery;

  @override
  List<Object?> get props => [code, link, expiresAt, checkEvery];
}

/// What a Telegram request is begun for (N-33).
enum TelegramAim {
  /// Into an account: signing in, making one, or a guest's upgrade.
  account,

  /// The number as a way into the account signed in («وسائل الدخول»).
  link,

  /// Showing the account is its owner's, before a change to it.
  confirm,
}

enum TelegramStatus {
  /// Not shared yet: asked again until the request ends.
  waiting,

  /// Shared: [TelegramCheck.session] is the account's; a request to link
  /// or confirm has none.
  verified,

  /// The number shared isn't the one typed.
  mismatch,

  /// The request is over, or was used already.
  expired,
}

final class TelegramCheck extends Equatable {
  const TelegramCheck(this.status, {this.session});

  final TelegramStatus status;

  /// Only when [status] is [TelegramStatus.verified].
  final SocialSession? session;

  @override
  List<Object?> get props => [status, session];
}
