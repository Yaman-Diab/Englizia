import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/me/domain/entities/account_deletion.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';

abstract interface class ProfileRepository {
  /// The profile as last seen on this phone, to show at once.
  Profile? get keptProfile;

  Future<Result<Profile>> getProfile();

  Future<Result<void>> rename(String name);

  /// Makes another joined track the active one; each keeps its progress.
  Future<Result<void>> switchTrack(String trackId);

  /// Another level of the same track: an Emar learner's grade.
  Future<Result<void>> changeLevel(String trackId, String levelId);

  Future<Result<Preferences>> getPreferences();

  /// Saves on the server; the screen has already shown the change.
  Future<Result<void>> savePreferences(Preferences preferences);

  Future<Result<void>> changePassword({
    required String current,
    required String next,
  });

  /// The account's ways in, as the server has them now: listed in «وسائل
  /// الدخول», and the ways a change to the account is confirmed with.
  Future<Result<AccountWays>> getAccountWays();

  /// Each change to the ways in (N-13) is [confirm]ed by one of them, and
  /// answers with the ways as they are after it; the server emails the
  /// account. A wrong password fails with `ValidationFailure`
  /// (`auth.current_password_invalid`), a proof the server refuses with
  /// `account.reauth_invalid` or `account.reauth_required`, a guest or a
  /// trial account with `ForbiddenFailure` (`account.not_allowed`), too many
  /// tries with `RateLimitFailure`. None is an ended session.
  ///
  /// Google's account, signed in to just now: another learner's is a
  /// `ConflictFailure` (`auth.external_login_conflict`).
  Future<Result<AccountWays>> linkGoogle(String idToken, AccountProof confirm);

  /// The number of a Telegram request begun to link, once shared there.
  Future<Result<AccountWays>> linkTelegram(
    TelegramProof telegram,
    AccountProof confirm,
  );

  /// Google, Apple or Telegram. The last way in is refused
  /// (`account.last_sign_in_method`).
  Future<Result<AccountWays>> unlink(SignInMethod way, AccountProof confirm);

  /// A password for an account that has an email and none yet.
  Future<Result<AccountWays>> addPassword(
    String password,
    AccountProof confirm,
  );

  /// Asks for the account's deletion, confirmed by [proof]. Every session
  /// of the account's is over once it answers. A wrong password fails
  /// with `ValidationFailure` (`auth.current_password_invalid`), a proof
  /// the server refuses with `account.reauth_invalid` or
  /// `account.reauth_required`, too many tries with `RateLimitFailure`.
  Future<Result<AccountDeletion>> deleteAccount(AccountProof proof);

  /// True the first time «أنا» is seen on [day]: the band and the numbers
  /// move only then.
  bool firstViewOn(DateTime day);
}
