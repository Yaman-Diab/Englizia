import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/me/domain/entities/account_deletion.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';

/// `POST /api/v1/app/me/deletion` (docs/api/me.md): its request, its answer,
/// and the ways to confirm it, read from `GET /api/v1/app/me`.
abstract final class AccountDeletionModel {
  /// `UserDto`: a guest by `accountType`; `authMethods` holds `password`,
  /// `google` and `apple`.
  static DeletionWays ways(Map<String, Object?> me) {
    if (me.readString('accountType') == 'guest') {
      return const DeletionWays(guest: true);
    }
    final methods = [
      for (final method in me.readList('authMethods') ?? const <Object?>[])
        '$method'.toLowerCase(),
    ];
    return DeletionWays(
      methods: {
        if (methods.contains('password')) SignInMethod.email,
        if (methods.contains('google')) SignInMethod.google,
        if (methods.contains('apple')) SignInMethod.apple,
      },
    );
  }

  /// `DeleteAccountRequest`: one way, or an empty body for a guest. Two at
  /// once are refused.
  static Map<String, Object?> request(DeletionProof proof) => switch (proof) {
    PasswordProof(:final password) => {'password': password},
    GoogleProof(:final idToken) => {
      'google': {'idToken': idToken},
    },
    NoProof() => const {},
  };

  /// `AccountDeletionDto`: `deletesAt` is null for a guest, deleted at once.
  static AccountDeletion fromJson(Map<String, Object?> json) =>
      AccountDeletion(deletesAt: json.readDateTime('deletesAt'));
}
