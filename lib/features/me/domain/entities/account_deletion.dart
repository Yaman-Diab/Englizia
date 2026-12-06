import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:equatable/equatable.dart';

/// How the account can show it is its owner's before it is deleted (the
/// backend's note B-38): any one of the ways it signs in. A [guest] has none
/// and shows nothing.
final class DeletionWays extends Equatable {
  const DeletionWays({this.guest = false, this.methods = const {}});

  final bool guest;
  final Set<SignInMethod> methods;

  bool get password => methods.contains(SignInMethod.email);

  bool get google => methods.contains(SignInMethod.google);

  bool get apple => methods.contains(SignInMethod.apple);

  @override
  List<Object?> get props => [guest, methods];
}

/// What goes with the deletion to confirm it: one way only.
sealed class DeletionProof {
  const DeletionProof();
}

final class PasswordProof extends DeletionProof {
  const PasswordProof(this.password);

  final String password;
}

/// A Google ID token made just now, by signing in to Google again: the
/// server refuses one older than a few minutes.
final class GoogleProof extends DeletionProof {
  const GoogleProof(this.idToken);

  final String idToken;
}

/// A guest's: there is nothing to confirm with.
final class NoProof extends DeletionProof {
  const NoProof();
}

/// The server's answer. The account waits to be deleted until [deletesAt],
/// and signing in before then cancels it; with none (a guest's) it is gone
/// already. Either way every session of the account's is over.
final class AccountDeletion extends Equatable {
  const AccountDeletion({this.deletesAt});

  final DateTime? deletesAt;

  @override
  List<Object?> get props => [deletesAt];
}
