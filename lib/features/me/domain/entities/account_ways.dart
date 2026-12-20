import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:equatable/equatable.dart';

/// The ways the account signs in, as the server has them now (`GET
/// /app/me`'s `authMethods`): «وسائل الدخول» lists them, and a change to the
/// account is confirmed with one of them (N-13). A [guest] has none and
/// confirms nothing.
final class AccountWays extends Equatable {
  const AccountWays({this.guest = false, this.methods = const {}, this.email});

  final bool guest;
  final Set<SignInMethod> methods;

  /// Where a code to confirm goes; an account made with Telegram has none.
  final String? email;

  bool get password => methods.contains(SignInMethod.password);

  bool get google => methods.contains(SignInMethod.google);

  bool get apple => methods.contains(SignInMethod.apple);

  bool get telegram => methods.contains(SignInMethod.telegram);

  bool get emailCode => methods.contains(SignInMethod.emailCode);

  /// The only way left can't be taken away (`422
  /// account.last_sign_in_method`). A code to the email counts as a way in,
  /// as `authMethods` lists it (docs/api/me.md).
  bool isLast(SignInMethod method) =>
      methods.length == 1 && methods.contains(method);

  @override
  List<Object?> get props => [guest, methods, email];
}
