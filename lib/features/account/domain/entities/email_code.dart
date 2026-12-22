import 'package:equatable/equatable.dart';

/// A six-digit code sent by email to sign in with (N-33): it signs in, or
/// makes the account on its first time.
final class EmailCodeSent extends Equatable {
  const EmailCodeSent({required this.resendAt, required this.expiresAt});

  /// When another code may be asked for. Asking again within the server's
  /// window sends the same code.
  final DateTime resendAt;

  /// When this code stops working; so does the server's last wrong try.
  final DateTime expiresAt;

  @override
  List<Object?> get props => [resendAt, expiresAt];
}
