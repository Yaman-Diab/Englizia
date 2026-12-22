import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';

/// `SystemConfigDto.signIn` (`SignInMethodsValue`, docs/api/openapi.json).
abstract final class SignInWaysModel {
  /// A way the answer doesn't name keeps [SignInWays.fallback]'s value.
  static SignInWays fromJson(Map<String, Object?> config) {
    final ways = config.readMap('signIn') ?? const <String, Object?>{};
    const fallback = SignInWays.fallback;
    return SignInWays(
      password: ways.readBool('password') ?? fallback.password,
      emailCode: ways.readBool('emailCode') ?? fallback.emailCode,
      google: ways.readBool('google') ?? fallback.google,
      apple: ways.readBool('apple') ?? fallback.apple,
      telegram: ways.readBool('telegram') ?? fallback.telegram,
      guest: ways.readBool('guest') ?? fallback.guest,
    );
  }
}
