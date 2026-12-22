import 'package:englizia/features/account/data/models/social_session_model.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';

/// `GoogleSignInRequest` and its `TokenResponse` (docs/api/openapi.json).
abstract final class GoogleSignInModel {
  /// [idToken] is Google's, made for the server's client. [platform] as in
  /// `RegisterModel.request`.
  static Map<String, Object?> request({
    required String idToken,
    required String? platform,
    String? deviceId,
  }) => {'idToken': idToken, 'deviceId': deviceId, 'platform': platform};

  static SocialSession session(Object? body, {required DateTime now}) =>
      SocialSessionModel.fromJson(body, now: now);
}
