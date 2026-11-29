import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/token_response.dart';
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

  static SocialSession session(Object? body, {required DateTime now}) {
    final json = asJsonMap(ApiClient.unwrap(body));
    final user = json.readMap('user');
    return SocialSession(
      tokens: TokenResponse.parse(body, now: now),
      isNewAccount: json.readBool('isNewUser') ?? false,
      // An answer that doesn't say is taken as an account with its plan.
      hasPlan:
          user == null ||
          !user.containsKey('onboardedAt') ||
          user['onboardedAt'] != null,
    );
  }
}
