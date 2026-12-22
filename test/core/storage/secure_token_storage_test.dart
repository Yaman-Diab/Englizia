import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/secure_token_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// A keystore in memory that can fail, as a locked one does.
class _Keystore extends Fake implements FlutterSecureStorage {
  final values = <String, String>{};
  bool failing = false;

  /// Writes refused before the keystore works again.
  int writesRefused = 0;

  void _check() {
    if (failing) throw StateError('keystore unavailable');
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _check();
    return values[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _check();
    if (writesRefused > 0) {
      writesRefused--;
      throw StateError('keystore busy');
    }
    values[key] = value!;
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _check();
    values.remove(key);
  }
}

void main() {
  final tokens = AuthTokens(
    accessToken: 'a',
    refreshToken: 'r',
    kind: AccountKind.guest,
    accessExpiresAt: DateTime.utc(2026, 11),
    refreshExpiresAt: DateTime.utc(2026, 12),
    userId: 'user-1',
  );

  late _Keystore keystore;
  setUp(() => keystore = _Keystore());

  test('what is written is read back after the app reopens', () async {
    expect(await SecureTokenStorage(keystore).write(tokens), isTrue);
    expect(await SecureTokenStorage(keystore).read(), tokens);
  });

  test('a failed write says so, and keeps the session for this run', () async {
    keystore.failing = true;
    final storage = SecureTokenStorage(keystore);
    expect(await storage.write(tokens), isFalse);
    expect(await storage.read(), tokens);
  });

  test('a failed read is tried again on the next one', () async {
    await SecureTokenStorage(keystore).write(tokens);
    final reopened = SecureTokenStorage(keystore);

    keystore.failing = true;
    expect(await reopened.read(), isNull);

    keystore.failing = false;
    expect(await reopened.read(), tokens);
  });

  test('a successful read is not repeated', () async {
    await SecureTokenStorage(keystore).write(tokens);
    final reopened = SecureTokenStorage(keystore);
    await reopened.read();

    keystore.failing = true;
    expect(await reopened.read(), tokens);
  });

  test('clearing forgets everything', () async {
    final storage = SecureTokenStorage(keystore);
    await storage.write(tokens);
    await storage.clear();
    expect(await storage.read(), isNull);
    expect(keystore.values, isEmpty);
  });

  test("a trial account's tokens are read back as a trial's", () async {
    const trial = AuthTokens(
      accessToken: 'a',
      refreshToken: 'r',
      kind: AccountKind.trial,
    );
    await SecureTokenStorage(keystore).write(trial);
    expect(
      (await SecureTokenStorage(keystore).read())?.kind,
      AccountKind.trial,
    );
  });

  test('the tokens are kept as one record, written at once', () async {
    await SecureTokenStorage(keystore).write(tokens);
    expect(keystore.values.keys, ['auth.tokens']);
  });

  test('a write refused once is tried again', () async {
    keystore.writesRefused = 1;
    expect(await SecureTokenStorage(keystore).write(tokens), isTrue);
    expect(await SecureTokenStorage(keystore).read(), tokens);
  });

  test('tokens kept under the old separate keys are still read', () async {
    keystore.values.addAll({
      'auth.access_token': 'a',
      'auth.refresh_token': 'r',
      'auth.account_kind': 'guest',
      'auth.access_expires_at': '2026-11-01T00:00:00.000Z',
      'auth.refresh_expires_at': '2026-12-01T00:00:00.000Z',
      'auth.user_id': 'user-1',
    });
    expect(await SecureTokenStorage(keystore).read(), tokens);
  });

  test('the next write replaces the old separate keys', () async {
    keystore.values.addAll({
      'auth.access_token': 'old',
      'auth.refresh_token': 'old',
    });
    await SecureTokenStorage(keystore).write(tokens);
    expect(keystore.values.keys, ['auth.tokens']);
    expect(await SecureTokenStorage(keystore).read(), tokens);
  });

  test('a record that cannot be read is no session', () async {
    keystore.values['auth.tokens'] = '{not json';
    expect(await SecureTokenStorage(keystore).read(), isNull);
  });
}
