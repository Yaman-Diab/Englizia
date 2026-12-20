import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/account/data/models/social_session_model.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';

/// Why a Telegram request is begun (`TelegramPurpose`,
/// docs/api/openapi.json).
enum TelegramPurpose {
  signIn('sign_in'),
  guestUpgrade('guest_upgrade'),
  link('link'),
  confirm('confirm');

  const TelegramPurpose(this.value);
  final String value;
}

/// A request begun, with the secret that asks after it. The secret never
/// leaves the data layer, and is never logged.
typedef TelegramStarted = ({String secret, TelegramRequest request});

/// `POST /api/v1/auth/telegram/start` and `…/check`, and a guest's
/// `POST /api/v1/auth/guest/upgrade/telegram` (N-33).
abstract final class TelegramModel {
  /// `StartTelegramRequest`: [phone] as `+` and its digits.
  static Map<String, Object?> startRequest(
    String phone,
    TelegramPurpose purpose,
  ) => {'phone': phone, 'purpose': purpose.value};

  /// `TelegramStartDto`.
  static TelegramStarted started(Object? body) {
    final json = asJsonMap(ApiClient.unwrap(body));
    final secret = json.readString('secret');
    final link = Uri.tryParse(json.readString('link') ?? '');
    final expiresAt = json.readDateTime('expiresAt');
    if (secret == null ||
        link == null ||
        !link.hasScheme ||
        expiresAt == null) {
      throw const FormatException('A Telegram request is incomplete');
    }
    return (
      secret: secret,
      request: TelegramRequest(
        code: json.readString('code') ?? '',
        link: link,
        expiresAt: expiresAt,
        // The server always names its pace, three seconds; the same when a
        // request names none.
        checkEvery: Duration(seconds: json.readInt('checkAfterSeconds') ?? 3),
      ),
    );
  }

  /// `CheckTelegramRequest`: the device as `RegisterModel.request`'s.
  static Map<String, Object?> checkRequest({
    required String secret,
    required String? platform,
    String? name,
    String? deviceId,
  }) => {
    'secret': secret,
    'displayName': name,
    'deviceId': deviceId,
    'platform': platform,
  };

  /// `TelegramCheckDto`: `used` is an ended request, as is a status the app
  /// doesn't know.
  static TelegramCheck checked(Object? body, {required DateTime now}) {
    final json = asJsonMap(ApiClient.unwrap(body));
    final session = json.readMap('session');
    return switch (json.readString('status')) {
      'waiting' => const TelegramCheck(TelegramStatus.waiting),
      'verified' => TelegramCheck(
        TelegramStatus.verified,
        session: session == null
            ? null
            : SocialSessionModel.fromJson(session, now: now),
      ),
      'mismatch' => const TelegramCheck(TelegramStatus.mismatch),
      _ => const TelegramCheck(TelegramStatus.expired),
    };
  }
}
