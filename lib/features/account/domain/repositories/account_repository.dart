import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/domain/entities/account_email.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/entities/new_account.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';

abstract interface class AccountRepository {
  /// Creates this phone's anonymous guest account, then gives it the
  /// onboarding [answers] (ADR 10). A retry after the answers failed sends
  /// only them.
  Future<Result<AuthTokens>> createGuestAccount({
    required OnboardingPath answers,
  });

  /// Creates a member account with email and password and returns its
  /// session. An email that already has an account fails with
  /// `ConflictFailure`; a value the server refuses, with `ValidationFailure`
  /// naming the field (`displayName`, `email`, `password`).
  /// With [answers] (a new learner's onboarding), they follow as for a
  /// guest's.
  Future<Result<AuthTokens>> createAccount(
    NewAccount account, {
    OnboardingPath? answers,
  });

  /// Signs in with email and password. Wrong credentials, whether or not
  /// the email has an account, fail with `UnauthorizedFailure`; too many
  /// tries with `RateLimitFailure`, whose wait comes from the server.
  Future<Result<AuthTokens>> signIn({
    required String email,
    required String password,
  });

  /// Onboarding's answers for the account already signed in, which has
  /// joined no track: one made by signing in, with no answers. Answers it
  /// had already are no failure.
  Future<Result<void>> giveOnboardingAnswers(OnboardingPath answers);

  /// Signs in with the Google account the learner picks, making the account
  /// on its first time (`SocialSession.isNewAccount`), which then takes
  /// [answers]; so does an account that existed with no plan
  /// (`SocialSession.tookAnswers`). A guest's own account takes it instead and stays
  /// (`SocialSession.keptGuest`), unless the Google account has one already.
  /// Null when they closed Google's sheet. Fails with `ProviderFailure` when
  /// Google's sign-in is missing or its token is refused, and with
  /// `ConflictFailure` when the email's account can't be joined to it.
  Future<Result<SocialSession?>> signInWithGoogle({OnboardingPath? answers});

  /// Sends a six-digit code to [email] to sign in with (N-33). This phone's
  /// guest account takes the email when it can (its upgrade, keeping its
  /// progress), unless [forSignIn]; the code signs in otherwise, making the
  /// account on its first time. Fails with `ValidationFailure`
  /// (`auth.email_domain_invalid`, `validation.failed` naming `email`, and
  /// `auth.sign_in_method_off` when the panel turned the way off), and with
  /// `RateLimitFailure` (`auth.resend_too_soon` with its wait,
  /// `auth.code_daily_limit`).
  Future<Result<EmailCodeSent>> sendEmailCode(
    String email, {
    bool forSignIn = false,
  });

  /// Signs in with the code last sent to [email], as [signInWithGoogle] does
  /// with [answers]; [name] names a new account. A wrong or ended code fails
  /// with `ValidationFailure` (`auth.email_code_invalid`); a guest's upgrade
  /// to an email that has an account, with `ConflictFailure`: a code sent
  /// [forSignIn] signs in to that one.
  Future<Result<SocialSession>> signInWithEmailCode({
    required String email,
    required String code,
    String? name,
    OnboardingPath? answers,
  });

  /// Sends a code to the account's own [email], for a change to the account
  /// to be confirmed with (`EmailCodeProof`). Fails as [sendEmailCode].
  Future<Result<EmailCodeSent>> sendConfirmCode(String email);

  /// Begins a request through Telegram's bot for [phone] (`+` and its
  /// digits): to sign in, the guest's upgrade as [sendEmailCode]'s; or, with
  /// the session, for the [aim] of linking the number or confirming with it.
  /// Fails with `ValidationFailure` (`validation.failed` naming `phone`,
  /// `auth.sign_in_method_off`) and `RateLimitFailure`
  /// (`auth.telegram_daily_limit`).
  Future<Result<TelegramRequest>> startTelegram(
    String phone, {
    bool forSignIn = false,
    TelegramAim aim = TelegramAim.account,
  });

  /// The request begun to link or confirm, once its number is shared: its
  /// secret, given once. Null before then.
  TelegramProof? takeTelegramProof();

  /// Asks whether the number was shared for the request begun last; once it
  /// is, signs in as [signInWithGoogle] does with [answers], or, to link or
  /// confirm, answers `verified` with no session. An unknown or
  /// ended request fails with `ValidationFailure`
  /// (`auth.telegram_secret_invalid`); a guest's upgrade to a number that has
  /// an account, with `ConflictFailure`, as [signInWithEmailCode].
  Future<Result<TelegramCheck>> checkTelegram({OnboardingPath? answers});

  /// A Google ID token made now, for the account's deletion to confirm
  /// with (the backend's note B-38): Google is signed out of first, so its
  /// sheet asks again and the token is a new one. Null when they closed
  /// the sheet. Fails with `ProviderFailure` when Google's sign-in is
  /// missing or fails.
  Future<Result<String?>> freshGoogleToken();

  /// Asks for a link to set a new password, sent to [email] if it has an
  /// account. The answer is the same either way, so no screen can tell
  /// which emails are registered.
  Future<Result<void>> requestPasswordReset(String email);

  /// Checks a recovery link before its form shows, and gives the least length
  /// its new password may have. One out of date or used already fails with
  /// `LinkExpiredFailure`.
  Future<Result<int>> verifyPasswordLink(String token);

  /// Sets the new password from a recovery link, which ends the account's
  /// other sessions. Returns the new session, or null when the password
  /// changed but the server started none. Fails with `LinkExpiredFailure`
  /// or, for a password it refuses, `ValidationFailure` naming `password`.
  Future<Result<AuthTokens?>> resetPassword({
    required String token,
    required String password,
  });

  /// The account's email and whether it is confirmed.
  Future<Result<AccountEmail>> getEmail();

  /// Sends the link that confirms the email again. Too many requests fail with
  /// `RateLimitFailure`.
  Future<Result<void>> resendEmailLink();

  /// Corrects the email, which sends a link to the new one. One that has an
  /// account fails with `ConflictFailure`, one the server refuses with
  /// `ValidationFailure`.
  Future<Result<void>> changeEmail(String email);

  /// Confirms the email from the link in the message. One out of date or used
  /// already fails with `LinkExpiredFailure`.
  Future<Result<void>> verifyEmail(String token);

  /// Signs in with a teacher's trial [code] (N-4a), as printed or typed in
  /// small letters; [name] is the learner's, or a default when they gave
  /// none. The code makes its account the first time, on this phone only.
  Future<Result<AuthTokens>> signInWithTrialCode({
    required String code,
    required String name,
  });

  /// Turns this phone's guest account into a member account with [account]'s
  /// email and password, keeping its progress and its session (ADR 10).
  /// Fails like [createAccount].
  Future<Result<AuthTokens>> upgradeGuest(NewAccount account);

  /// Ends this phone's session on the server. Signing out never waits on
  /// it: a failure only means the server forgets the session later.
  Future<Result<void>> logOut();

  /// Ends the session of [refreshToken] on the server, which may be another
  /// account's than the one in use: the guest a sign-in leaves, which the
  /// server then deletes at once, or an account signed in to and declined.
  Future<Result<void>> endSession(String refreshToken);
}
