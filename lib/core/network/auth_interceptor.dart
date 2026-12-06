import 'package:dio/dio.dart';
import 'package:englizia/core/logging/app_logger.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/api_status_codes.dart';
import 'package:englizia/core/network/token_refresh_service.dart';
import 'package:englizia/core/session/account_suspension.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/token_storage.dart';

typedef RequestRetrier = Future<Response<Object?>> Function(RequestOptions);

/// Attaches the bearer token and keeps it valid: refreshes it shortly before
/// it expires, and recovers from a 401 anyway — one shared refresh for all
/// concurrent requests, one retry per request, and a session expiry only
/// when the server rejects the refresh token, or answers a call of the
/// account's with `404 user.not_found` (deleted, or waiting to be). A
/// suspended guest keeps its tokens ([AccountSuspension]): its requests end
/// with the server's refusal.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required TokenStorage tokens,
    required TokenRefresher refresher,
    required RequestRetrier retry,
    required Future<void> Function() onSessionExpired,
    AccountSuspension? suspension,
    DateTime Function()? now,
  }) : _tokens = tokens,
       _refresher = refresher,
       _retry = retry,
       _onSessionExpired = onSessionExpired,
       _suspension = suspension,
       _now = now ?? DateTime.now;

  /// Set `extra[skipAuthKey] = true` for public endpoints (login, register).
  static const skipAuthKey = 'auth.skip';
  static const _retriedKey = 'auth.retried';

  /// How long before the access token expires it is refreshed.
  static const refreshMargin = Duration(seconds: 30);

  final TokenStorage _tokens;
  final TokenRefresher _refresher;
  final RequestRetrier _retry;
  final Future<void> Function() _onSessionExpired;
  final AccountSuspension? _suspension;
  final DateTime Function() _now;

  Future<_RefreshOutcome>? _inFlight;

  /// The server's answer to a suspended guest's refresh.
  DioException? _refusal;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipAuthKey] != true) {
      var tokens = await _tokens.read();
      if (tokens != null) {
        if (_refusedFor(tokens) case final refusal?) {
          handler.reject(_refusalOf(options, refusal));
          return;
        }
        if (tokens.expiresSoon(_now().toUtc(), margin: refreshMargin)) {
          switch (await _refreshShared(tokens)) {
            case _Refreshed(tokens: final fresh):
              tokens = fresh;
            case _Rejected():
              await _onSessionExpired();
              tokens = null;
            case _Suspended(:final refusal):
              handler.reject(_refusalOf(options, refusal));
              return;
            case _Unavailable():
              // Send the current token; a 401 takes the usual recovery
              // path.
              break;
          }
        }
      }
      if (tokens != null) {
        options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    // An account deleted, or waiting to be, while its access token still
    // works (the backend's note B-38): the session is over on this phone.
    if (err.response?.statusCode == ApiStatusCodes.notFound &&
        request.extra[skipAuthKey] != true &&
        request.headers['Authorization'] != null &&
        _codeOf(err) == ApiErrorCodes.userNotFound) {
      await _onSessionExpired();
      handler.next(err);
      return;
    }
    final isRecoverable =
        err.response?.statusCode == ApiStatusCodes.unauthorized &&
        request.extra[skipAuthKey] != true &&
        request.extra[_retriedKey] != true;
    if (!isRecoverable) {
      handler.next(err);
      return;
    }

    final outcome = await _refreshOnce(request.headers['Authorization']);
    switch (outcome) {
      case _Refreshed(:final tokens):
        request
          ..headers['Authorization'] = 'Bearer ${tokens.accessToken}'
          ..extra[_retriedKey] = true;
        try {
          handler.resolve(await _retry(request));
        } on DioException catch (retryError) {
          handler.next(retryError);
        }
      case _Rejected():
        await _onSessionExpired();
        handler.next(err);
      case _Suspended(:final refusal):
        handler.next(_refusalOf(request, refusal));
      case _Unavailable():
        handler.next(err);
    }
  }

  /// The refusal a suspended guest's request ends with, the server not
  /// asked again; null for any other account.
  DioException? _refusedFor(AuthTokens tokens) =>
      tokens.kind == AccountKind.guest && (_suspension?.refuses ?? false)
      ? _refusal
      : null;

  /// [refusal] as [request]'s own answer, so its caller reads the
  /// suspension, not a session that ended.
  static DioException _refusalOf(
    RequestOptions request,
    DioException refusal,
  ) => DioException(
    requestOptions: request,
    response: refusal.response,
    type: DioExceptionType.badResponse,
    error: refusal.error,
  );

  /// Joins an in-flight refresh, or reuses tokens another request already
  /// rotated since this one was sent.
  Future<_RefreshOutcome> _refreshOnce(Object? sentAuthorization) async {
    final current = await _tokens.read();
    if (current == null) return const _Rejected();
    if (_refusedFor(current) case final refusal?) return _Suspended(refusal);
    if (sentAuthorization != 'Bearer ${current.accessToken}') {
      return _Refreshed(current);
    }
    return _refreshShared(current);
  }

  Future<_RefreshOutcome> _refreshShared(AuthTokens current) =>
      _inFlight ??= _refresh(current).whenComplete(() => _inFlight = null);

  Future<_RefreshOutcome> _refresh(AuthTokens current) async {
    try {
      final next = await _refresher.refresh(current);
      await _tokens.write(next);
      _refusal = null;
      return _Refreshed(next);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      // A suspended guest's refresh token stays good on the server, and is
      // its only way back to the account once it is restored: the tokens
      // are kept, and the next open asks again (the backend's note B-37a).
      // A suspended member is answered 401, and signs in again.
      if (status == ApiStatusCodes.forbidden &&
          current.kind == AccountKind.guest &&
          _codeOf(error) == ApiErrorCodes.accountDisabled) {
        AppLogger.info('Refresh refused: the guest account is suspended');
        _refusal = error;
        _suspension?.raise();
        return _Suspended(error);
      }
      // Signing out is irreversible for the user, so only a definitive
      // rejection of the refresh token ends the session. A 5xx/429 or no
      // response says nothing about the token; the next refresh retries.
      // The server answers an invalid, expired or revoked refresh token with
      // 401 `auth.refresh_token_invalid`; 400 and 403 are its other refusals
      // (docs/api/openapi.json).
      if (status == ApiStatusCodes.badRequest ||
          status == ApiStatusCodes.unauthorized ||
          status == ApiStatusCodes.forbidden) {
        AppLogger.info('Refresh rejected: $status');
        return const _Rejected();
      }
      AppLogger.warning('Refresh unavailable', status ?? error.type.name);
      return const _Unavailable();
    } catch (error, stackTrace) {
      // A malformed refresh response is a server/contract bug, not proof
      // the token is revoked: keep the session, fail the request.
      AppLogger.error(error, stackTrace, 'Refresh failed');
      return const _Unavailable();
    }
  }
}

String? _codeOf(DioException error) => ApiException.fromResponse(
  statusCode: error.response?.statusCode ?? 0,
  body: error.response?.data,
).code;

sealed class _RefreshOutcome {
  const _RefreshOutcome();
}

final class _Refreshed extends _RefreshOutcome {
  const _Refreshed(this.tokens);

  final AuthTokens tokens;
}

/// The server refused the refresh token: the session is over.
final class _Rejected extends _RefreshOutcome {
  const _Rejected();
}

/// The server refused a suspended guest: the session stays, and the request
/// ends with [refusal].
final class _Suspended extends _RefreshOutcome {
  const _Suspended(this.refusal);

  final DioException refusal;
}

/// No usable answer (offline, timeout, 5xx, malformed response): keep the
/// session, surface the error; a later request refreshes again.
final class _Unavailable extends _RefreshOutcome {
  const _Unavailable();
}
