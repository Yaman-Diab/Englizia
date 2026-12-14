import 'dart:convert';

import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/api_status_codes.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/data/models/google_sign_in_model.dart';
import 'package:englizia/features/account/data/models/guest_account_model.dart';
import 'package:englizia/features/account/data/models/register_model.dart';
import 'package:englizia/features/account/data/models/reset_password_model.dart';
import 'package:englizia/features/account/data/models/sign_in_model.dart';
import 'package:englizia/features/account/data/models/trial_sign_in_model.dart';
import 'package:englizia/features/account/domain/entities/account_email.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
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

  final AssetBundle _bundle;
  final Duration latency;
  String? _changedEmail;
  var _verified = false;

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
