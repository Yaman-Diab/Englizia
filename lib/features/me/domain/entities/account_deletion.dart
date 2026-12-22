import 'package:equatable/equatable.dart';

/// The server's answer. The account waits to be deleted until [deletesAt],
/// and signing in before then cancels it; with none (a guest's) it is gone
/// already. Either way every session of the account's is over.
final class AccountDeletion extends Equatable {
  const AccountDeletion({this.deletesAt});

  final DateTime? deletesAt;

  @override
  List<Object?> get props => [deletesAt];
}
