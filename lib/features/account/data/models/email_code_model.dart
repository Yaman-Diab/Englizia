import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';

/// Why a code is sent (`SignInCodePurpose`, docs/api/openapi.json).
enum EmailCodePurpose {
  signIn('sign_in'),
  guestUpgrade('guest_upgrade'),
  confirm('confirm');

  const EmailCodePurpose(this.value);
  final String value;
}

/// `POST /api/v1/auth/email-code/send` and `…/verify`, and a guest's
/// `POST /api/v1/auth/guest/upgrade/email-code` (N-33).
abstract final class EmailCodeModel {
  /// `SendEmailCodeRequest`.
  static Map<String, Object?> sendRequest(
    String email,
    EmailCodePurpose purpose,
  ) => {'email': email, 'purpose': purpose.value};

  /// `EmailCodeSentDto`: `resendAfterSeconds` counted from [now], the
  /// moment the answer came.
  static EmailCodeSent sent(Object? body, {required DateTime now}) {
    final json = asJsonMap(ApiClient.unwrap(body));
    final expiresAt = json.readDateTime('expiresAt');
    if (expiresAt == null) {
      throw const FormatException('An email code has no expiresAt');
    }
    return EmailCodeSent(
      resendAt: now.add(
        Duration(seconds: json.readInt('resendAfterSeconds') ?? 0),
      ),
      expiresAt: expiresAt,
    );
  }

  /// `VerifyEmailCodeRequest`: [name] gives a new account its name; the
  /// device as `RegisterModel.request`'s.
  static Map<String, Object?> verifyRequest({
    required String email,
    required String code,
    required String? platform,
    String? name,
    String? deviceId,
  }) => {
    'email': email,
    'code': code,
    'displayName': name,
    'deviceId': deviceId,
    'platform': platform,
  };

  /// `UpgradeGuestWithEmailCodeRequest`.
  static Map<String, Object?> upgradeRequest({
    required String email,
    required String code,
    String? name,
  }) => {'email': email, 'code': code, 'displayName': name};
}
