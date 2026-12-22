import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';

/// The account's ways in, read from a `UserDto` (`GET /api/v1/app/me`, and
/// the answer of each change to them).
abstract final class AccountWaysModel {
  /// A guest by `accountType`; `authMethods` holds `password`, `google`,
  /// `apple`, `telegram` and `email_code`, any other left out.
  static AccountWays fromUser(Map<String, Object?> user) {
    if (user.readString('accountType') == 'guest') {
      return const AccountWays(guest: true);
    }
    final methods = {
      for (final method in user.readList('authMethods') ?? const <Object?>[])
        ?switch ('$method'.toLowerCase()) {
          'password' => SignInMethod.password,
          'google' => SignInMethod.google,
          'apple' => SignInMethod.apple,
          'telegram' => SignInMethod.telegram,
          'email_code' => SignInMethod.emailCode,
          _ => null,
        },
    };
    final email = user.readString('email')?.trim();
    return AccountWays(
      methods: methods,
      email: email == null || email.isEmpty ? null : email,
    );
  }

  /// The path's name of a way that is linked and unlinked
  /// (`/app/me/sign-in-methods/{provider}`).
  static String provider(SignInMethod method) => switch (method) {
    SignInMethod.google => 'google',
    SignInMethod.apple => 'apple',
    SignInMethod.telegram => 'telegram',
    SignInMethod.password || SignInMethod.emailCode => throw ArgumentError(
      'A $method is not linked nor unlinked',
    ),
  };
}

/// `ConfirmRequest`, the same body as `DeleteAccountRequest`'s: one way, or
/// none for a guest. Two at once are refused.
abstract final class AccountProofModel {
  static Map<String, Object?> toJson(AccountProof proof) => switch (proof) {
    PasswordProof(:final password) => {'password': password},
    GoogleProof(:final idToken) => {
      'google': {'idToken': idToken},
    },
    EmailCodeProof(:final code) => {'emailCode': code},
    TelegramProof(:final secret) => {'telegramSecret': secret},
    NoProof() => const {},
  };
}
