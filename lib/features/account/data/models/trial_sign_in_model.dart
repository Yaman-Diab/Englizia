import 'package:englizia/core/network/token_response.dart';
import 'package:englizia/core/session/auth_tokens.dart';

/// `TrialSignInRequest` and its `TokenResponse` (docs/api/openapi.json): a
/// teacher's printed code (`PT-UYRK`) signs in to the trial account it made,
/// on this phone only (N-4a).
abstract final class TrialSignInModel {
  /// [deviceId] and [platform] as in `GuestAccountModel.request`; the code is
  /// bound to the phone, so the saved id is always sent.
  static Map<String, Object?> request({
    required String code,
    required String name,
    required String? deviceId,
    required String? platform,
  }) => {
    'code': normalized(code),
    'deviceId': deviceId,
    'platform': platform,
    'displayName': name.trim(),
  };

  /// The code as printed: small letters and spaces typed are taken (the
  /// designer's batch 3, row 9).
  // Sent as printed, capitals with no spaces; the server folds case,
  // spaces, dashes, a left-out `PT` and Arabic-Indic digits too
  // (docs/api/auth.md).
  static String normalized(String code) =>
      code.replaceAll(RegExp(r'\s'), '').toUpperCase();

  /// The account is a trial's whatever the response says, since this
  /// endpoint only signs in to those.
  static AuthTokens tokens(Object? body, {required DateTime now}) =>
      TokenResponse.parse(body, now: now, kind: AccountKind.trial);
}
