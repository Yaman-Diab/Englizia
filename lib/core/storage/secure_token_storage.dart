import 'dart:convert';

import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/token_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Tokens in the platform keystore, as one record written at once: a refresh
/// rotates both tokens, and a new access token kept beside the old refresh
/// token would end the session at the next start. Kept in memory after the
/// first read because the auth interceptor reads them on every request. A
/// failed read is tried again on the next one, since the keystore may just be
/// locked; a failed write is tried once more.
final class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _recordKey = 'auth.tokens';

  // Each field had its own key before the record: read once, then removed.
  static const _accessKey = 'auth.access_token';
  static const _refreshKey = 'auth.refresh_token';
  static const _kindKey = 'auth.account_kind';
  static const _accessExpiryKey = 'auth.access_expires_at';
  static const _refreshExpiryKey = 'auth.refresh_expires_at';
  static const _userKey = 'auth.user_id';

  final FlutterSecureStorage _storage;
  AuthTokens? _cache;
  bool _loaded = false;

  @override
  Future<AuthTokens?> read() async {
    if (_loaded) return _cache;
    try {
      final record = await _storage.read(key: _recordKey);
      _cache = record == null ? await _readSeparate() : _decode(record);
      _loaded = true;
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Secure storage read failed');
      _cache = null;
    }
    return _cache;
  }

  Future<AuthTokens?> _readSeparate() async {
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);
    final kind = await _storage.read(key: _kindKey);
    final accessExpiry = await _storage.read(key: _accessExpiryKey);
    final refreshExpiry = await _storage.read(key: _refreshExpiryKey);
    final user = await _storage.read(key: _userKey);
    return access == null || refresh == null
        ? null
        : AuthTokens(
            accessToken: access,
            refreshToken: refresh,
            // Tokens stored before guest accounts existed are members'.
            kind: AccountKind.values.asNameMap()[kind] ?? AccountKind.member,
            accessExpiresAt: DateTime.tryParse(accessExpiry ?? ''),
            refreshExpiresAt: DateTime.tryParse(refreshExpiry ?? ''),
            userId: user,
          );
  }

  /// A record that can't be read is no session: the learner signs in again.
  static AuthTokens? _decode(String record) {
    try {
      final json = jsonDecode(record) as Map<String, Object?>;
      return AuthTokens(
        accessToken: json['access']! as String,
        refreshToken: json['refresh']! as String,
        kind:
            AccountKind.values.asNameMap()[json['kind']] ?? AccountKind.member,
        accessExpiresAt: DateTime.tryParse(
          json['accessExpires'] as String? ?? '',
        ),
        refreshExpiresAt: DateTime.tryParse(
          json['refreshExpires'] as String? ?? '',
        ),
        userId: json['user'] as String?,
      );
    } on Object catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'The kept tokens could not be read');
      return null;
    }
  }

  static String _encode(AuthTokens tokens) => jsonEncode({
    'access': tokens.accessToken,
    'refresh': tokens.refreshToken,
    'kind': tokens.kind.name,
    'accessExpires': tokens.accessExpiresAt?.toUtc().toIso8601String(),
    'refreshExpires': tokens.refreshExpiresAt?.toUtc().toIso8601String(),
    'user': tokens.userId,
  });

  @override
  Future<bool> write(AuthTokens tokens) async {
    _cache = tokens;
    _loaded = true;
    final record = _encode(tokens);
    for (var tries = 2; tries > 0; tries--) {
      try {
        await _storage.write(key: _recordKey, value: record);
      } catch (error, stackTrace) {
        AppLogger.error(error, stackTrace, 'Secure storage write failed');
        continue;
      }
      // The record is read first, so old keys left behind are harmless.
      try {
        await _deleteSeparate();
      } catch (error, stackTrace) {
        AppLogger.error(error, stackTrace, 'Removing the old token keys');
      }
      return true;
    }
    return false;
  }

  @override
  Future<void> clear() async {
    _cache = null;
    _loaded = true;
    try {
      await _storage.delete(key: _recordKey);
      await _deleteSeparate();
    } catch (error, stackTrace) {
      AppLogger.error(error, stackTrace, 'Secure storage clear failed');
    }
  }

  Future<void> _deleteSeparate() async {
    for (final key in const [
      _accessKey,
      _refreshKey,
      _kindKey,
      _accessExpiryKey,
      _refreshExpiryKey,
      _userKey,
    ]) {
      await _storage.delete(key: key);
    }
  }
}
