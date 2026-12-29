import 'dart:async';

import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/domain/entities/account_email.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/entities/new_account.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';

const guestTokens = AuthTokens(
  accessToken: 'g',
  refreshToken: 'r',
  kind: AccountKind.guest,
);

const memberTokens = AuthTokens(accessToken: 'm', refreshToken: 'r');

const trialTokens = AuthTokens(
  accessToken: 't',
  refreshToken: 'r',
  kind: AccountKind.trial,
);

/// Google signing in to an account that existed, and making a new one.
const googleSession = SocialSession(tokens: memberTokens, isNewAccount: false);
const newGoogleSession = SocialSession(
  tokens: memberTokens,
  isNewAccount: true,
);

/// Records what was sent and answers from a script: the nth call gets the
/// nth result, the last one repeating. While [gate] is set, calls wait for
/// it, so a test can look at the sending state.
class FakeAccountRepository implements AccountRepository {
  FakeAccountRepository({
    this.guestResults = const [Ok(guestTokens)],
    this.accountResults = const [Ok(memberTokens)],
    this.signInResults = const [Ok(memberTokens)],
    this.googleResults = const [Ok(googleSession)],
    this.resetResults = const [Ok(null)],
    this.linkResults = const [Ok(AccountRules.passwordMinLength)],
    this.newPasswordResults = const [Ok(memberTokens)],
    this.emailResults = const [
      Ok(AccountEmail(email: 'user@example.com', verified: false)),
    ],
    this.emailActionResults = const [Ok(null)],
    this.verifyResults = const [Ok(null)],
  });

  final List<Result<AuthTokens>> guestResults;
  final List<Result<AuthTokens>> accountResults;
  final List<Result<AuthTokens>> signInResults;
  final signIns = <(String, String)>[];

  /// What Google's sign-in answers; `Ok(null)` is its sheet closed.
  final List<Result<SocialSession?>> googleResults;
  var googleSignIns = 0;
  final List<Result<void>> resetResults;
  final resetRequests = <String>[];
  final List<Result<int>> linkResults;
  final linkChecks = <String>[];
  final List<Result<AuthTokens?>> newPasswordResults;
  final newPasswords = <(String, String)>[];
  final List<Result<AccountEmail>> emailResults;

  /// What resending and correcting answer, one after another.
  final List<Result<void>> emailActionResults;
  final List<Result<void>> verifyResults;
  var emailReads = 0;
  var linkResends = 0;
  final changedEmails = <String>[];
  final verifiedTokens = <String>[];
  final guestAnswers = <OnboardingPath>[];
  final accounts = <NewAccount>[];
  final upgrades = <NewAccount>[];
  var logOuts = 0;
  Completer<void>? gate;

  @override
  Future<Result<AuthTokens>> createGuestAccount({
    required OnboardingPath answers,
  }) async {
    guestAnswers.add(answers);
    await gate?.future;
    return _nth(guestResults, guestAnswers.length);
  }

  /// The answers each new email account came with.
  final accountAnswers = <OnboardingPath?>[];

  @override
  Future<Result<AuthTokens>> createAccount(
    NewAccount account, {
    OnboardingPath? answers,
  }) async {
    accounts.add(account);
    accountAnswers.add(answers);
    await gate?.future;
    return _nth(accountResults, accounts.length);
  }

  @override
  Future<Result<AuthTokens>> signIn({
    required String email,
    required String password,
  }) async {
    signIns.add((email, password));
    await gate?.future;
    return _nth(signInResults, signIns.length);
  }

  /// What trial codes answer, in turn, and the codes and names sent.
  List<Result<AuthTokens>> trialResults = const [Ok(trialTokens)];
  final trialSignIns = <(String, String)>[];

  @override
  Future<Result<AuthTokens>> signInWithTrialCode({
    required String code,
    required String name,
  }) async {
    trialSignIns.add((code, name));
    await gate?.future;
    return _nth(trialResults, trialSignIns.length);
  }

  /// What signing in to Google again answers, in turn; `Ok(null)` is its
  /// sheet closed.
  List<Result<String?>> freshTokenResults = const [Ok('fresh-id-token')];
  var freshTokens = 0;

  @override
  Future<Result<String?>> freshGoogleToken() async {
    freshTokens++;
    await gate?.future;
    return freshTokenResults[(freshTokens - 1).clamp(
      0,
      freshTokenResults.length - 1,
    )];
  }

  /// The answers each Google sign-in came with.
  final googleAnswers = <OnboardingPath?>[];

  /// What giving an account its answers answers, in turn.
  List<Result<void>> answersResults = const [Ok(null)];
  final answersGiven = <OnboardingPath>[];

  @override
  Future<Result<void>> giveOnboardingAnswers(OnboardingPath answers) async {
    answersGiven.add(answers);
    await gate?.future;
    return answersResults[(answersGiven.length - 1).clamp(
      0,
      answersResults.length - 1,
    )];
  }

  @override
  Future<Result<SocialSession?>> signInWithGoogle({
    OnboardingPath? answers,
  }) async {
    googleSignIns++;
    googleAnswers.add(answers);
    await gate?.future;
    return googleResults[(googleSignIns - 1).clamp(
      0,
      googleResults.length - 1,
    )];
  }

  @override
  Future<Result<void>> requestPasswordReset(String email) async {
    resetRequests.add(email);
    await gate?.future;
    return resetResults[(resetRequests.length - 1).clamp(
      0,
      resetResults.length - 1,
    )];
  }

  @override
  Future<Result<int>> verifyPasswordLink(String token) async {
    linkChecks.add(token);
    await gate?.future;
    return linkResults[(linkChecks.length - 1).clamp(
      0,
      linkResults.length - 1,
    )];
  }

  @override
  Future<Result<AuthTokens?>> resetPassword({
    required String token,
    required String password,
  }) async {
    newPasswords.add((token, password));
    await gate?.future;
    return newPasswordResults[(newPasswords.length - 1).clamp(
      0,
      newPasswordResults.length - 1,
    )];
  }

  @override
  Future<Result<AccountEmail>> getEmail() async =>
      emailResults[(emailReads++).clamp(0, emailResults.length - 1)];

  Result<void> _emailAction() =>
      emailActionResults[(linkResends + changedEmails.length - 1).clamp(
        0,
        emailActionResults.length - 1,
      )];

  @override
  Future<Result<void>> resendEmailLink() async {
    linkResends++;
    await gate?.future;
    return _emailAction();
  }

  @override
  Future<Result<void>> changeEmail(String email) async {
    changedEmails.add(email);
    await gate?.future;
    return _emailAction();
  }

  @override
  Future<Result<void>> verifyEmail(String token) async {
    verifiedTokens.add(token);
    return verifyResults[(verifiedTokens.length - 1).clamp(
      0,
      verifyResults.length - 1,
    )];
  }

  /// What sending an email code answers, in turn, and what was sent:
  /// the address and whether it was for signing in.
  List<Result<EmailCodeSent>> codeSendResults = [
    Ok(
      EmailCodeSent(
        resendAt: DateTime.utc(2026, 12, 15, 10, 1),
        expiresAt: DateTime.utc(2026, 12, 15, 10, 15),
      ),
    ),
  ];
  final codeSends = <(String, bool)>[];

  @override
  Future<Result<EmailCodeSent>> sendEmailCode(
    String email, {
    bool forSignIn = false,
  }) async {
    codeSends.add((email, forSignIn));
    await gate?.future;
    return codeSendResults[(codeSends.length - 1).clamp(
      0,
      codeSendResults.length - 1,
    )];
  }

  /// Codes sent to confirm, answered from [codeSendResults] in turn.
  final confirmCodes = <String>[];

  @override
  Future<Result<EmailCodeSent>> sendConfirmCode(String email) async {
    confirmCodes.add(email);
    await gate?.future;
    return codeSendResults[(confirmCodes.length - 1).clamp(
      0,
      codeSendResults.length - 1,
    )];
  }

  /// What a code signs in with, in turn, and the email, code, name and
  /// answers sent.
  List<Result<SocialSession>> codeResults = const [Ok(googleSession)];
  final codeSignIns = <(String, String, String?, OnboardingPath?)>[];

  @override
  Future<Result<SocialSession>> signInWithEmailCode({
    required String email,
    required String code,
    String? name,
    OnboardingPath? answers,
  }) async {
    codeSignIns.add((email, code, name, answers));
    await gate?.future;
    return codeResults[(codeSignIns.length - 1).clamp(
      0,
      codeResults.length - 1,
    )];
  }

  /// What beginning a Telegram sign-in answers, in turn, and the numbers
  /// and whether each was for signing in.
  List<Result<TelegramRequest>> telegramStartResults = [
    Ok(
      TelegramRequest(
        code: 'EZ-7KQ4MX',
        link: Uri.parse('https://t.me/example_bot?start=EZ-7KQ4MX'),
        expiresAt: DateTime.utc(2026, 12, 15, 10, 10),
        checkEvery: const Duration(seconds: 3),
      ),
    ),
  ];
  final telegramStarts = <(String, bool)>[];
  final telegramAims = <TelegramAim>[];

  @override
  Future<Result<TelegramRequest>> startTelegram(
    String phone, {
    bool forSignIn = false,
    TelegramAim aim = TelegramAim.account,
  }) async {
    telegramStarts.add((phone, forSignIn));
    telegramAims.add(aim);
    await gate?.future;
    return telegramStartResults[(telegramStarts.length - 1).clamp(
      0,
      telegramStartResults.length - 1,
    )];
  }

  /// What asking after the request answers, in turn, and the answers each
  /// ask came with.
  List<Result<TelegramCheck>> telegramCheckResults = const [
    Ok(TelegramCheck(TelegramStatus.waiting)),
  ];
  final telegramChecks = <OnboardingPath?>[];

  @override
  Future<Result<TelegramCheck>> checkTelegram({OnboardingPath? answers}) async {
    telegramChecks.add(answers);
    await gate?.future;
    return telegramCheckResults[(telegramChecks.length - 1).clamp(
      0,
      telegramCheckResults.length - 1,
    )];
  }

  /// The secret of a request to link or confirm, once shared: given once.
  TelegramProof? telegramProof;

  @override
  TelegramProof? takeTelegramProof() {
    final proof = telegramProof;
    telegramProof = null;
    return proof;
  }

  /// Answers from [accountResults], like [createAccount].
  @override
  Future<Result<AuthTokens>> upgradeGuest(NewAccount account) async {
    upgrades.add(account);
    await gate?.future;
    return _nth(accountResults, upgrades.length);
  }

  @override
  Future<Result<void>> endSession(String refreshToken) async {
    endedSessions.add(refreshToken);
    return const Ok(null);
  }

  /// The sessions [endSession] ended, by their refresh token.
  final endedSessions = <String>[];

  @override
  Future<Result<void>> logOut() async {
    logOuts++;
    await gate?.future;
    return const Ok(null);
  }

  static Result<AuthTokens> _nth(List<Result<AuthTokens>> results, int n) =>
      results[(n - 1).clamp(0, results.length - 1)];
}
