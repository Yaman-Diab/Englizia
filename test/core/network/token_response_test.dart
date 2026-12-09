import 'package:englizia/core/network/token_response.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 10, 28, 12);

  /// The shape of docs/api/openapi.json `ApiResponseOfTokenResponse`.
  Map<String, Object?> enveloped(Map<String, Object?> data) => {
    'statusCode': 200,
    'message': 'OK',
    'data': data,
    'error': null,
    'traceId': 'abc',
  };

  test('a new session needs both tokens and counts expiresIn from now', () {
    final tokens = TokenResponse.parse(
      enveloped({
        'accessToken': 'a',
        'expiresIn': 900,
        'tokenType': 'Bearer',
        'refreshToken': 'r',
        'refreshTokenExpiresAt': '2026-11-27T12:00:00Z',
        'deviceId': 'device-1',
      }),
      now: now,
      kind: AccountKind.guest,
    );

    expect(tokens.kind, AccountKind.guest);
    expect(tokens.deviceId, 'device-1');
    expect(tokens.accessExpiresAt, now.add(const Duration(minutes: 15)));
    expect(tokens.refreshExpiresAt, DateTime.utc(2026, 11, 27, 12));
  });

  test('a sign-in that cancelled the account\u2019s deletion says so; a '
      'refresh never does', () {
    Map<String, Object?> body({required bool cancelled}) => enveloped({
      'accessToken': 'a',
      'expiresIn': 900,
      'refreshToken': 'r',
      'deletionCancelled': cancelled,
    });

    final back = TokenResponse.parse(body(cancelled: true), now: now);
    expect(back.deletionCancelled, isTrue);
    expect(
      TokenResponse.parse(body(cancelled: false), now: now).deletionCancelled,
      isFalse,
    );
    expect(
      TokenResponse.parse(
        enveloped({'accessToken': 'a', 'expiresIn': 900, 'refreshToken': 'r'}),
        now: now,
      ).deletionCancelled,
      isFalse,
      reason: 'an answer without the field',
    );
    expect(
      TokenResponse.parse(
        body(cancelled: true),
        now: now,
        current: back,
      ).deletionCancelled,
      isFalse,
    );
  });

  test('a new session without a refresh token is rejected', () {
    expect(
      () => TokenResponse.parse(enveloped({'accessToken': 'a'}), now: now),
      throwsFormatException,
    );
  });

  test('a refresh keeps what it did not return', () {
    final current = AuthTokens(
      accessToken: 'old',
      refreshToken: 'r1',
      kind: AccountKind.guest,
      refreshExpiresAt: DateTime.utc(2026, 11, 1),
      deviceId: 'device-1',
    );

    final tokens = TokenResponse.parse(
      enveloped({'accessToken': 'new'}),
      now: now,
      current: current,
    );

    expect(tokens.refreshToken, 'r1');
    expect(tokens.kind, AccountKind.guest);
    expect(tokens.refreshExpiresAt, DateTime.utc(2026, 11, 1));
    expect(tokens.deviceId, 'device-1');
    expect(tokens.accessExpiresAt, isNull);
  });

  test('the account\u2019s id comes with a new session', () {
    final tokens = TokenResponse.parse(
      enveloped({
        'accessToken': 'a',
        'refreshToken': 'r',
        'user': {'id': 'user-1', 'accountType': 'standard'},
      }),
      now: now,
    );

    expect(tokens.userId, 'user-1');
  });

  test('a refresh keeps the account\u2019s id, and gives one it lacked', () {
    const known = AuthTokens(accessToken: 'a', refreshToken: 'r', userId: 'u');
    const unknown = AuthTokens(accessToken: 'a', refreshToken: 'r');
    final answer = enveloped({
      'accessToken': 'new',
      'user': {'id': 'other'},
    });

    expect(TokenResponse.parse(answer, now: now, current: known).userId, 'u');
    expect(
      TokenResponse.parse(answer, now: now, current: unknown).userId,
      'other',
    );
  });

  test('expiresSoon looks ahead by the margin', () {
    final tokens = AuthTokens(
      accessToken: 'a',
      refreshToken: 'r',
      accessExpiresAt: now.add(const Duration(seconds: 20)),
    );
    expect(
      tokens.expiresSoon(now, margin: const Duration(seconds: 30)),
      isTrue,
    );
    expect(
      tokens.expiresSoon(now, margin: const Duration(seconds: 10)),
      isFalse,
    );
    expect(
      const AuthTokens(
        accessToken: 'a',
        refreshToken: 'r',
      ).expiresSoon(now, margin: const Duration(hours: 1)),
      isFalse,
    );
  });

  test('`accountType` names the kind: guest, trial, else member', () {
    AccountKind kindOf(String? type) => TokenResponse.parse({
      'accessToken': 'a',
      'refreshToken': 'r',
      'user': {'id': 'u', 'accountType': type},
    }, now: DateTime.utc(2026)).kind;

    expect(kindOf('guest'), AccountKind.guest);
    expect(kindOf('trial'), AccountKind.trial);
    expect(kindOf('standard'), AccountKind.member);
    expect(kindOf(null), AccountKind.member);
  });
}
