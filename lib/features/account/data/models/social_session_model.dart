import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/token_response.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';

/// A `TokenResponse` from a way that signs in and signs up in one step
/// (Google, an email code, Telegram; docs/api/openapi.json).
abstract final class SocialSessionModel {
  static SocialSession fromJson(Object? body, {required DateTime now}) {
    final json = asJsonMap(ApiClient.unwrap(body));
    final user = json.readMap('user');
    return SocialSession(
      tokens: TokenResponse.parse(json, now: now),
      isNewAccount: json.readBool('isNewUser') ?? false,
      // An answer that doesn't say is taken as an account with its plan.
      hasPlan:
          user == null ||
          !user.containsKey('onboardedAt') ||
          user['onboardedAt'] != null,
    );
  }
}
