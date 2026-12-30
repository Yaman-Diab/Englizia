import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Lets a request of the main client become a WebSocket. It goes through the
/// same interceptors as any other, so it has the app's headers, the sign-in
/// and its refresh, and a refusal is the server's usual answer. Every other
/// request goes to the client's own adapter.
final class UpgradeAdapter implements HttpClientAdapter {
  UpgradeAdapter(this._inner);

  /// `extra[upgradeKey] = true` asks for the socket, which comes back in the
  /// answer's `extra[socketKey]` with the status 101.
  static const upgradeKey = 'socket.upgrade';
  static const socketKey = 'socket';

  final HttpClientAdapter _inner;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => options.extra[upgradeKey] == true
      ? _upgrade(options)
      : _inner.fetch(options, requestStream, cancelFuture);

  Future<ResponseBody> _upgrade(RequestOptions options) async {
    // HTTP/1.1, as an upgrade needs; the socket outlives this client.
    final client = HttpClient()..connectionTimeout = options.connectTimeout;
    var gaveUp = false;
    try {
      return await _ask(client, options)
          .then((body) {
            // Too late: nobody waits for this socket any more.
            if (gaveUp) {
              unawaited((body.extra[socketKey] as WebSocket?)?.close());
            }
            return body;
          })
          .timeout(
            options.receiveTimeout ?? const Duration(seconds: 10),
            onTimeout: () {
              gaveUp = true;
              throw DioException.receiveTimeout(
                timeout: options.receiveTimeout ?? Duration.zero,
                requestOptions: options,
              );
            },
          );
    } on IOException catch (error) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: '$error',
        error: error,
      );
    } finally {
      client.close();
    }
  }

  static Future<ResponseBody> _ask(
    HttpClient client,
    RequestOptions options,
  ) async {
    final request = await client.openUrl(options.method, options.uri);
    options.headers.forEach((name, value) {
      if (value != null) request.headers.set(name, '$value');
    });
    final random = Random.secure();
    request.headers
      ..set(HttpHeaders.connectionHeader, 'Upgrade')
      ..set(HttpHeaders.upgradeHeader, 'websocket')
      ..set('Sec-WebSocket-Version', '13')
      ..set(
        'Sec-WebSocket-Key',
        base64.encode([for (var i = 0; i < 16; i++) random.nextInt(256)]),
      );
    final response = await request.close();
    final headers = <String, List<String>>{};
    response.headers.forEach((name, values) => headers[name] = values);
    if (response.statusCode != HttpStatus.switchingProtocols) {
      return ResponseBody.fromBytes(
        [await for (final part in response) ...part],
        response.statusCode,
        headers: headers,
      );
    }
    // The caller's to close.
    // ignore: close_sinks
    final socket = WebSocket.fromUpgradedSocket(
      await response.detachSocket(),
      serverSide: false,
    );
    return ResponseBody.fromBytes(
      const [],
      HttpStatus.switchingProtocols,
      headers: headers,
    )..extra[socketKey] = socket;
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}
