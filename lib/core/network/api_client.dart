import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/auth_interceptor.dart';
import 'package:englizia/core/network/etag_cache.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/network/upgrade_adapter.dart';

/// The only HTTP entry point for datasources.
///
/// Returns the payload — `data` of the unified envelope, or the whole body
/// when a response is not enveloped — and converts Dio errors into
/// [ApiException] or [NetworkException]; datasources never catch
/// `DioException` themselves.
final class ApiClient {
  /// [owner] is the account whose answers [etags] keeps, null with none.
  ApiClient(
    this._dio, {
    EtagCache etags = const NoEtagCache(),
    String? Function()? owner,
  }) : _etags = etags,
       _owner = owner ?? _nobody;

  final Dio _dio;
  final EtagCache _etags;
  final String? Function() _owner;

  static String? _nobody() => null;

  /// For an endpoint called without a session (register, login): no
  /// `Authorization` header and no refresh on 401.
  static final publicOptions = Options(
    extra: {AuthInterceptor.skipAuthKey: true},
  );

  /// For an account whose session hasn't started yet (a new one): its own
  /// token, not the stored one, and no refresh on its behalf.
  static Options asAccount(String accessToken) => Options(
    extra: {AuthInterceptor.skipAuthKey: true},
    headers: {'Authorization': 'Bearer $accessToken'},
  );

  /// [conditional] for an answer that carries an `ETag`: asked for again
  /// with `If-None-Match`, a `304` is answered with the body kept, the
  /// account's own (docs/api/README.md).
  Future<Object?> get(
    String path, {
    Map<String, Object?>? query,
    Options? options,
    bool conditional = false,
  }) {
    final owner = conditional ? _owner() : null;
    // Another account's token, or none: nothing kept is for it.
    if (owner == null || options?.extra?[AuthInterceptor.skipAuthKey] == true) {
      return _send(
        () => _dio.get<Object?>(path, queryParameters: query, options: options),
      );
    }
    return _getTagged(path, query, options, owner);
  }

  Future<Object?> _getTagged(
    String path,
    Map<String, Object?>? query,
    Options? options,
    String owner,
  ) async {
    final key = _keyOf(owner, path, query);
    final kept = await _etags.read(key);
    final asked = (options ?? Options()).copyWith(
      headers: {
        ...?options?.headers,
        if (kept != null) HttpHeaders.ifNoneMatchHeader: kept.etag,
      },
      validateStatus: (status) =>
          _isSuccess(status) ||
          (kept != null && status == HttpStatus.notModified),
    );
    return _send(
      () => _dio.get<Object?>(path, queryParameters: query, options: asked),
      read: (response) async {
        if (kept != null && response.statusCode == HttpStatus.notModified) {
          return unwrap(kept.body);
        }
        final etag = response.headers.value(HttpHeaders.etagHeader);
        // An answer asked for by the account before isn't this one's.
        if (etag != null && _owner() == owner) {
          await _etags.write(key, (etag: etag, body: response.data));
        }
        return unwrap(response.data);
      },
    );
  }

  /// An answer is kept by its account, its path and its query.
  static String _keyOf(String owner, String path, Map<String, Object?>? query) {
    final asked = [
      for (final MapEntry(:key, :value) in (query ?? const {}).entries)
        if (value != null) '$key=$value',
    ]..sort();
    return '$owner $path?${asked.join('&')}';
  }

  static bool _isSuccess(int? status) =>
      status != null && status >= 200 && status < 300;

  Future<Object?> post(
    String path, {
    Object? data,
    Map<String, Object?>? query,
    Options? options,
    ProgressCallback? onSendProgress,
  }) => _send(
    () => _dio.post<Object?>(
      path,
      data: data,
      queryParameters: query,
      options: options,
      onSendProgress: onSendProgress,
    ),
  );

  Future<Object?> put(String path, {Object? data, Options? options}) =>
      _send(() => _dio.put<Object?>(path, data: data, options: options));

  Future<Object?> patch(String path, {Object? data, Options? options}) =>
      _send(() => _dio.patch<Object?>(path, data: data, options: options));

  Future<Object?> delete(String path, {Object? data, Options? options}) =>
      _send(() => _dio.delete<Object?>(path, data: data, options: options));

  /// A WebSocket at [path], opened as any other call is: signed in, and
  /// refused with an [ApiException].
  Future<WebSocket> openSocket(
    String path, {
    Map<String, Object?>? query,
    Duration? timeout,
  }) async {
    final socket = await _send(
      () => _dio.get<Object?>(
        path,
        queryParameters: query,
        options: Options(
          extra: {UpgradeAdapter.upgradeKey: true},
          receiveTimeout: timeout,
          validateStatus: (status) => status == HttpStatus.switchingProtocols,
        ),
      ),
      read: (response) => response.extra[UpgradeAdapter.socketKey],
    );
    return socket is WebSocket
        ? socket
        : throw const NetworkException('noSocket');
  }

  Future<Object?> _send(
    Future<Response<Object?>> Function() call, {
    FutureOr<Object?> Function(Response<Object?> response) read = _payload,
  }) async {
    try {
      return await read(await call());
    } on DioException catch (error, stackTrace) {
      Error.throwWithStackTrace(convertDioException(error), stackTrace);
    }
  }

  static Object? _payload(Response<Object?> response) => unwrap(response.data);

  /// `data` of the server's envelope (`{statusCode, message, data, error,
  /// traceId}`, docs/api/openapi.json); any other body as is.
  static Object? unwrap(Object? body) => switch (body) {
    final Map<Object?, Object?> map
        when map.containsKey('data') &&
            (map.containsKey('error') || map.containsKey('statusCode')) =>
      map['data'],
    _ => body,
  };

  /// Bad responses → [ApiException]; no response → [NetworkException];
  /// cancellations and unknown errors are returned unchanged.
  static Exception convertDioException(DioException error) {
    final response = error.response;
    if (error.type == DioExceptionType.badResponse && response != null) {
      return ApiException.fromResponse(
        statusCode: response.statusCode ?? 0,
        body: response.data,
        retryAfterHeader: response.headers.value('retry-after'),
      );
    }
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError ||
      DioExceptionType.badCertificate => NetworkException(error.type.name),
      _ => error,
    };
  }
}
