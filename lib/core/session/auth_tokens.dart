import 'package:equatable/equatable.dart';

/// Whose tokens these are (ADR 10): an anonymous [guest] account tied to
/// this phone, a full [member] account that can sign in anywhere, or a
/// [trial] account a teacher's code made (N-4a): bound to this phone, for
/// 14 days, never upgraded.
enum AccountKind { guest, member, trial }

final class AuthTokens extends Equatable {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    this.kind = AccountKind.member,
    this.accessExpiresAt,
    this.refreshExpiresAt,
    this.deviceId,
    this.userId,
    this.deletionCancelled = false,
  });

  final String accessToken;
  final String refreshToken;
  final AccountKind kind;

  /// When the access token stops working (UTC); null when unknown. The app
  /// refreshes shortly before, instead of waiting for a 401.
  final DateTime? accessExpiresAt;

  /// When the refresh token stops working (UTC); null when unknown.
  final DateTime? refreshExpiresAt;

  /// The id the server gave this phone, when the response had one. It outlives
  /// these tokens, so it is kept in settings, not with them.
  final String? deviceId;

  /// The account's id on the server (`user.id`); null for tokens kept before
  /// it was. What the phone keeps for an account is kept under it.
  final String? userId;

  /// The sign-in that gave these tokens cancelled the account's deletion
  /// (`deletionCancelled`). Said once and never kept: tokens read back or
  /// renewed have it false.
  final bool deletionCancelled;

  /// Whether the access token expires within [margin] of [now].
  bool expiresSoon(DateTime now, {required Duration margin}) =>
      switch (accessExpiresAt) {
        final at? => !now.add(margin).isBefore(at),
        null => false,
      };

  /// A refreshed pair for the same account; a field the refresh did not
  /// return keeps its current value.
  AuthTokens renewed({
    required String accessToken,
    String? refreshToken,
    DateTime? accessExpiresAt,
    DateTime? refreshExpiresAt,
    String? userId,
  }) => AuthTokens(
    accessToken: accessToken,
    refreshToken: refreshToken ?? this.refreshToken,
    kind: kind,
    accessExpiresAt: accessExpiresAt,
    refreshExpiresAt: refreshExpiresAt ?? this.refreshExpiresAt,
    deviceId: deviceId,
    userId: this.userId ?? userId,
  );

  /// The same session, now a member's: a guest's account upgraded keeps its
  /// tokens.
  AuthTokens asMember() => AuthTokens(
    accessToken: accessToken,
    refreshToken: refreshToken,
    accessExpiresAt: accessExpiresAt,
    refreshExpiresAt: refreshExpiresAt,
    deviceId: deviceId,
    userId: userId,
  );

  @override
  List<Object?> get props => [
    accessToken,
    refreshToken,
    kind,
    accessExpiresAt,
    refreshExpiresAt,
    deviceId,
    userId,
    deletionCancelled,
  ];

  // Tokens must never reach logs through string interpolation.
  @override
  String toString() => 'AuthTokens(${kind.name}, ***)';
}
