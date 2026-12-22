import 'dart:convert';

import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/api_status_codes.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/data/models/email_code_model.dart';
import 'package:englizia/features/account/data/models/google_sign_in_model.dart';
import 'package:englizia/features/account/data/models/guest_account_model.dart';
import 'package:englizia/features/account/data/models/register_model.dart';
import 'package:englizia/features/account/data/models/reset_password_model.dart';
import 'package:englizia/features/account/data/models/sign_in_model.dart';
import 'package:englizia/features/account/data/models/social_session_model.dart';
import 'package:englizia/features/account/data/models/telegram_model.dart';
import 'package:englizia/features/account/data/models/trial_sign_in_model.dart';
import 'package:englizia/features/account/domain/entities/account_email.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:flutter/services.dart';

abstract interface class AccountRemoteDataSource {
  /// [request] is [GuestAccountModel.request]. Sent without a session.
  Future<AuthTokens> createGuestAccount(Map<String, Object?> request);

  /// [request] is [OnboardingModel.request], for the new account whose
  /// [accessToken] it is.
  Future<void> submitOnboarding(
    Map<String, Object?> request, {
    required String accessToken,
  });

  /// [request] is [RegisterModel.request].
  Future<AuthTokens> createAccount(Map<String, Object?> request);

  /// [request] is [SignInModel.request].
  Future<AuthTokens> signIn(Map<String, Object?> request);

  /// [request] is [TrialSignInModel.request]. Sent without a session.
  Future<AuthTokens> signInWithTrialCode(Map<String, Object?> request);

  /// [request] is [GoogleSignInModel.request]. Signs in, or makes the
  /// account on its first time.
  Future<SocialSession> signInWithGoogle(Map<String, Object?> request);

  /// [request] is [EmailCodeModel.sendRequest]. A guest's upgrade is asked
  /// [withSession], the guest's; a sign-in without one.
  Future<EmailCodeSent> sendEmailCode(
    Map<String, Object?> request, {
    required bool withSession,
  });

  /// [request] is [EmailCodeModel.verifyRequest]. Signs in, or makes the
  /// account on its first time.
  Future<SocialSession> verifyEmailCode(Map<String, Object?> request);

  /// [request] is [EmailCodeModel.upgradeRequest], with the guest's session.
  Future<void> upgradeGuestWithEmailCode(Map<String, Object?> request);

  /// [request] is [TelegramModel.startRequest], [withSession] as
  /// [sendEmailCode]'s.
  Future<TelegramStarted> startTelegram(
    Map<String, Object?> request, {
    required bool withSession,
  });

  /// [request] is [TelegramModel.checkRequest]. Sent without a session: the
  /// secret is the request's own.
  Future<TelegramCheck> checkTelegram(Map<String, Object?> request);

  /// With the guest's session, once the number was shared.
  Future<void> upgradeGuestWithTelegram(String secret);

  Future<void> requestPasswordReset(String email);

  /// The least length of the new password (`minPasswordLength`), when the
  /// server says it.
  Future<int?> verifyPasswordLink(String token);

  /// [request] is [ResetPasswordModel.request].
  Future<AuthTokens?> resetPassword(Map<String, Object?> request);

  /// Sent with the guest's own session, which carries on as the member's:
  /// `{email, password, displayName}`.
  Future<void> upgradeGuestWithEmail(Map<String, Object?> request);

  /// As [upgradeGuestWithEmail], with Google's ID token.
  Future<void> upgradeGuestWithGoogle(String idToken);

  Future<void> logOut(String refreshToken);

  Future<AccountEmail> getEmail();

  Future<void> resendEmailLink();

  Future<void> changeEmail(String email);

  Future<void> verifyEmail(String token);
}

final class AccountRemoteDataSourceImpl implements AccountRemoteDataSource {
  const AccountRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<AuthTokens> createGuestAccount(Map<String, Object?> request) async =>
      GuestAccountModel.tokens(
        await _client.post(
          ApiEndpoints.guestAccount,
          data: request,
          options: ApiClient.publicOptions,
        ),
        now: DateTime.now(),
      );

  @override
  Future<AuthTokens> signInWithTrialCode(Map<String, Object?> request) async =>
      TrialSignInModel.tokens(
        await _client.post(
          ApiEndpoints.trialSignIn,
          data: request,
          options: ApiClient.publicOptions,
        ),
        now: DateTime.now(),
      );

  @override
  Future<void> submitOnboarding(
    Map<String, Object?> request, {
    required String accessToken,
  }) => _client.post(
    ApiEndpoints.onboarding,
    data: request,
    options: ApiClient.asAccount(accessToken),
  );

  @override
  Future<AuthTokens> createAccount(Map<String, Object?> request) async =>
      RegisterModel.tokens(
        await _client.post(
          ApiEndpoints.register,
          data: request,
          options: ApiClient.publicOptions,
        ),
        now: DateTime.now(),
      );

  @override
  Future<AuthTokens> signIn(Map<String, Object?> request) async =>
      SignInModel.tokens(
        await _client.post(
          ApiEndpoints.login,
          data: request,
          options: ApiClient.publicOptions,
        ),
        now: DateTime.now(),
      );

  @override
  Future<SocialSession> signInWithGoogle(Map<String, Object?> request) async =>
      GoogleSignInModel.session(
        await _client.post(
          ApiEndpoints.googleSignIn,
          data: request,
          options: ApiClient.publicOptions,
        ),
        now: DateTime.now(),
      );

  @override
  Future<EmailCodeSent> sendEmailCode(
    Map<String, Object?> request, {
    required bool withSession,
  }) async => EmailCodeModel.sent(
    await _client.post(
      ApiEndpoints.emailCodeSend,
      data: request,
      options: withSession ? null : ApiClient.publicOptions,
    ),
    now: DateTime.now(),
  );

  @override
  Future<SocialSession> verifyEmailCode(Map<String, Object?> request) async =>
      SocialSessionModel.fromJson(
        await _client.post(
          ApiEndpoints.emailCodeVerify,
          data: request,
          options: ApiClient.publicOptions,
        ),
        now: DateTime.now(),
      );

  @override
  Future<void> upgradeGuestWithEmailCode(Map<String, Object?> request) =>
      _client.post(ApiEndpoints.upgradeGuestWithEmailCode, data: request);

  @override
  Future<TelegramStarted> startTelegram(
    Map<String, Object?> request, {
    required bool withSession,
  }) async => TelegramModel.started(
    await _client.post(
      ApiEndpoints.telegramStart,
      data: request,
      options: withSession ? null : ApiClient.publicOptions,
    ),
  );

  @override
  Future<TelegramCheck> checkTelegram(Map<String, Object?> request) async =>
      TelegramModel.checked(
        await _client.post(
          ApiEndpoints.telegramCheck,
          data: request,
          options: ApiClient.publicOptions,
        ),
        now: DateTime.now(),
      );

  @override
  Future<void> upgradeGuestWithTelegram(String secret) => _client.post(
    ApiEndpoints.upgradeGuestWithTelegram,
    data: {'secret': secret},
  );

  @override
  Future<void> requestPasswordReset(String email) => _client.post(
    ApiEndpoints.forgotPassword,
    data: {'email': email},
    options: ApiClient.publicOptions,
  );

  @override
  Future<int?> verifyPasswordLink(String token) async {
    final link = await _client.post(
      ApiEndpoints.verifyPasswordLink,
      data: {'token': token},
      options: ApiClient.publicOptions,
    );
    return link is Map
        ? link.cast<String, Object?>().readInt('minPasswordLength')
        : null;
  }

  @override
  Future<AuthTokens?> resetPassword(Map<String, Object?> request) async =>
      ResetPasswordModel.tokens(
        await _client.post(
          ApiEndpoints.resetPassword,
          data: request,
          options: ApiClient.publicOptions,
        ),
        now: DateTime.now(),
      );

  @override
  Future<void> upgradeGuestWithEmail(Map<String, Object?> request) =>
      _client.post(ApiEndpoints.upgradeGuestWithEmail, data: request);

  @override
  Future<void> upgradeGuestWithGoogle(String idToken) => _client.post(
    ApiEndpoints.upgradeGuestWithGoogle,
    data: {'idToken': idToken},
  );

  @override
  Future<void> logOut(String refreshToken) => _client.post(
    ApiEndpoints.logout,
    data: {'refreshToken': refreshToken},
    options: ApiClient.publicOptions,
  );

  @override
  Future<AccountEmail> getEmail() async =>
      _email(asJsonMap(await _client.get(ApiEndpoints.me)));

  @override
  Future<void> resendEmailLink() => _client.post(ApiEndpoints.emailResend);

  @override
  Future<void> changeEmail(String email) =>
      _client.put(ApiEndpoints.emailChange, data: {'newEmail': email});

  @override
  Future<void> verifyEmail(String token) => _client.post(
    ApiEndpoints.emailVerify,
    data: {'token': token},
    options: ApiClient.publicOptions,
  );
}

/// `UserDto` (docs/api/openapi.json), for what confirming the email needs.
AccountEmail _email(Map<String, Object?> user) => AccountEmail(
  email: user.readString('email'),
  verified: user.readBool('emailVerified') ?? false,
);

/// The dev server's answer to a recovery link expired, used or unknown: 400
/// with `auth.reset_token_invalid` (`test/fixtures/api/auth_link_invalid.json`).
const _linkInvalid = ApiException(
  statusCode: ApiStatusCodes.badRequest,
  code: ApiErrorCodes.linkInvalid,
);

/// The same for the link that confirms an email
/// (`test/fixtures/api/auth_email_verify_link_invalid.json`).
const _emailLinkInvalid = ApiException(
  statusCode: ApiStatusCodes.badRequest,
  code: ApiErrorCodes.emailLinkInvalid,
);

/// The dev server's answer to a wrong or ended email code
/// (`test/fixtures/api/auth_email_code_invalid.json`).
const _emailCodeInvalid = ApiException(
  statusCode: ApiStatusCodes.badRequest,
  code: ApiErrorCodes.emailCodeInvalid,
);

/// The same for an unknown or ended Telegram request
/// (`test/fixtures/api/auth_telegram_secret_invalid.json`).
const _telegramSecretInvalid = ApiException(
  statusCode: ApiStatusCodes.badRequest,
  code: ApiErrorCodes.telegramSecretInvalid,
);

/// Mock mode (`env/mock.json`): the contract's examples from bundled assets
/// the tests also use. Deleted once each endpoint is connected.
final class AccountFakeDataSource implements AccountRemoteDataSource {
  AccountFakeDataSource(
    this._bundle, {
    this.latency = const Duration(milliseconds: 900),
  });

  static const asset = 'assets/mock/account/guest.json';
  static const registerAsset = 'assets/mock/account/register.json';
  static const trialAsset = 'assets/mock/account/trial.json';

  /// A trial code: [trialCode] signs in, [usedTrialCode] is another phone's,
  /// [expiredTrialCode] is over, anything else is no code.
  static const trialCode = 'PT-UYRK';
  static const usedTrialCode = 'PT-USED';
  static const expiredTrialCode = 'PT-OVER';

  /// Signing up with this email shows "this email already has an account".
  static const takenEmail = 'taken@example.com';

  /// Signing in: this pair works, [lockedEmail] is told to wait, anything
  /// else is wrong.
  static const signInEmail = 'user@example.com';
  static const signInPassword = 'password1';
  static const lockedEmail = 'locked@example.com';
  static const lockedFor = Duration(minutes: 5);

  /// A recovery link with this token is out of date; with
  /// [unreachableResetToken] it opens, and saving finds no connection; with
  /// [noSessionResetToken] the password changes but no session starts.
  static const expiredResetToken = 'expired';
  static const unreachableResetToken = 'offline';

  /// `/app/me`. Correcting the email to [takenEmail] says it has an account,
  /// and to [unreachableEmail] finds no connection; a confirming link with
  /// [expiredResetToken] is out of date.
  static const meAsset = 'assets/mock/account/me.json';
  static const unreachableEmail = 'offline@example.com';
  static const noSessionResetToken = 'no-session';

  /// The email code that works; codes asked for [codeLimitEmail] are
  /// over for the day.
  static const emailCode = '123456';
  static const codeLimitEmail = 'limit@example.com';

  /// Telegram: the number is shared after a few checks, except that
  /// [mismatchPhone] shares another one.
  static const mismatchPhone = '+963900000001';
  static const _telegramSecret = 'mock-secret';

  final AssetBundle _bundle;
  final Duration latency;
  String? _changedEmail;
  var _verified = false;
  var _checks = 0;
  String? _telegramPhone;

  @override
  Future<AuthTokens> createGuestAccount(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    final body = jsonDecode(await _bundle.loadString(asset));
    return GuestAccountModel.tokens(body, now: DateTime.now());
  }

  @override
  Future<AuthTokens> createAccount(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    if (request['email'] == takenEmail) {
      throw const ApiException(statusCode: ApiStatusCodes.conflict);
    }
    final body = jsonDecode(await _bundle.loadString(registerAsset));
    return RegisterModel.tokens(body, now: DateTime.now());
  }

  @override
  Future<AuthTokens> signIn(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    if (request['email'] == lockedEmail) {
      throw const ApiException(
        statusCode: ApiStatusCodes.tooManyRequests,
        retryAfter: lockedFor,
      );
    }
    if (request['email'] != signInEmail ||
        request['password'] != signInPassword) {
      throw const ApiException(statusCode: ApiStatusCodes.unauthorized);
    }
    final body = jsonDecode(await _bundle.loadString(registerAsset));
    return SignInModel.tokens(body, now: DateTime.now());
  }

  @override
  Future<AuthTokens> signInWithTrialCode(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    switch (request['code']) {
      case trialCode:
        final body = jsonDecode(await _bundle.loadString(trialAsset));
        return TrialSignInModel.tokens(body, now: DateTime.now());
      case usedTrialCode:
        throw const ApiException(
          statusCode: ApiStatusCodes.conflict,
          code: ApiErrorCodes.trialCodeInUse,
        );
      case expiredTrialCode:
        throw const ApiException(
          statusCode: ApiStatusCodes.unprocessableEntity,
          code: ApiErrorCodes.trialCodeExpired,
        );
      default:
        throw const ApiException(
          statusCode: ApiStatusCodes.badRequest,
          code: ApiErrorCodes.trialCodeInvalid,
        );
    }
  }

  /// Any Google account is a new learner's.
  @override
  Future<SocialSession> signInWithGoogle(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    final body = jsonDecode(await _bundle.loadString(registerAsset));
    return GoogleSignInModel.session(body, now: DateTime.now());
  }

  @override
  Future<EmailCodeSent> sendEmailCode(
    Map<String, Object?> request, {
    required bool withSession,
  }) async {
    await Future<void>.delayed(latency);
    if (request['email'] == codeLimitEmail) {
      throw const ApiException(
        statusCode: ApiStatusCodes.tooManyRequests,
        code: ApiErrorCodes.codeDailyLimit,
      );
    }
    final now = DateTime.now();
    return EmailCodeSent(
      resendAt: now.add(const Duration(seconds: 60)),
      expiresAt: now.add(const Duration(minutes: 15)),
    );
  }

  @override
  Future<SocialSession> verifyEmailCode(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    if (request['code'] != emailCode) throw _emailCodeInvalid;
    final body = jsonDecode(await _bundle.loadString(registerAsset));
    return SocialSessionModel.fromJson(body, now: DateTime.now());
  }

  @override
  Future<void> upgradeGuestWithEmailCode(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    if (request['code'] != emailCode) throw _emailCodeInvalid;
    if (request['email'] == takenEmail) {
      throw const ApiException(
        statusCode: ApiStatusCodes.conflict,
        code: ApiErrorCodes.emailTaken,
      );
    }
  }

  @override
  Future<TelegramStarted> startTelegram(
    Map<String, Object?> request, {
    required bool withSession,
  }) async {
    await Future<void>.delayed(latency);
    _checks = 0;
    _telegramPhone = request['phone'] as String?;
    return (
      secret: _telegramSecret,
      request: TelegramRequest(
        code: 'EZ-7KQ4MX',
        link: Uri.parse('https://example.com/telegram'),
        expiresAt: DateTime.now().add(const Duration(minutes: 10)),
        checkEvery: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Future<TelegramCheck> checkTelegram(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    if (request['secret'] != _telegramSecret) throw _telegramSecretInvalid;
    if (++_checks < 3) return const TelegramCheck(TelegramStatus.waiting);
    if (_telegramPhone == mismatchPhone) {
      return const TelegramCheck(TelegramStatus.mismatch);
    }
    final body = jsonDecode(await _bundle.loadString(registerAsset));
    return TelegramCheck(
      TelegramStatus.verified,
      session: SocialSessionModel.fromJson(body, now: DateTime.now()),
    );
  }

  @override
  Future<void> upgradeGuestWithTelegram(String secret) async {
    await Future<void>.delayed(latency);
    if (secret != _telegramSecret) throw _telegramSecretInvalid;
  }

  /// Always sent, as the server answers for any email.
  @override
  Future<void> requestPasswordReset(String email) =>
      Future<void>.delayed(latency);

  @override
  Future<int?> verifyPasswordLink(String token) async {
    await Future<void>.delayed(latency);
    if (token == expiredResetToken) {
      throw _linkInvalid;
    }
    return null;
  }

  @override
  Future<AuthTokens?> resetPassword(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    if (request['token'] == unreachableResetToken) {
      throw const NetworkException('connectionError');
    }
    if (request['token'] == noSessionResetToken) return null;
    final body = jsonDecode(await _bundle.loadString(registerAsset));
    return ResetPasswordModel.tokens(body, now: DateTime.now());
  }

  @override
  Future<AccountEmail> getEmail() async {
    await Future<void>.delayed(latency);
    final body = jsonDecode(await _bundle.loadString(meAsset));
    final saved = _email(asJsonMap(ApiClient.unwrap(body)));
    return AccountEmail(
      email: _changedEmail ?? saved.email,
      verified: _verified || saved.verified,
    );
  }

  @override
  Future<void> resendEmailLink() => Future<void>.delayed(latency);

  @override
  Future<void> changeEmail(String email) async {
    await Future<void>.delayed(latency);
    if (email == takenEmail) {
      throw const ApiException(statusCode: ApiStatusCodes.conflict);
    }
    if (email == unreachableEmail) {
      throw const NetworkException('connectionError');
    }
    _changedEmail = email;
  }

  @override
  Future<void> verifyEmail(String token) async {
    await Future<void>.delayed(latency);
    if (token == expiredResetToken) {
      throw _emailLinkInvalid;
    }
    _verified = true;
  }

  /// The answers are kept, as the server would.
  final onboardings = <Map<String, Object?>>[];

  @override
  Future<void> submitOnboarding(
    Map<String, Object?> request, {
    required String accessToken,
  }) async {
    await Future<void>.delayed(latency);
    onboardings.add(request);
  }

  /// The taken email answers as the server does.
  @override
  Future<void> upgradeGuestWithEmail(Map<String, Object?> request) async {
    await Future<void>.delayed(latency);
    if (request['email'] == takenEmail) {
      throw const ApiException(
        statusCode: ApiStatusCodes.conflict,
        code: ApiErrorCodes.emailTaken,
      );
    }
  }

  @override
  Future<void> upgradeGuestWithGoogle(String idToken) =>
      Future<void>.delayed(latency);

  @override
  Future<void> logOut(String refreshToken) => Future<void>.delayed(latency);
}
