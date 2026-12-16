import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/auth_interceptor.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/fakes.dart';
import '../../helpers/memory_etag_cache.dart';

/// The `If-None-Match` a request carried, whatever its case.
String? _asked(Map<String, Object?> headers) => [
  for (final MapEntry(:key, :value) in headers.entries)
    if (key.toLowerCase() == 'if-none-match') '$value',
].firstOrNull;

Map<String, Object?> _envelope(Object? data) => {
  'statusCode': 200,
  'message': 'OK',
  'data': data,
  'error': null,
  'traceId': 't',
};

/// A server whose answer is [data] under [etag]: a 304 to that `ETag`, the
/// whole answer otherwise. Its statuses are in [statuses].
final class _Server {
  String? etag = 'W/"1"';
  Object? data = const {'units': 1};
  final statuses = <int>[];

  late final adapter = FakeHttpAdapter((options) {
    final status = etag != null && _asked(options.headers) == etag ? 304 : 200;
    statuses.add(status);
    return FakeResponse(
      status,
      body: status == 304 ? null : _envelope(data),
      headers: {
        if (etag case final etag?) 'etag': [etag],
      },
    );
  });

  List<String?> get asked => [
    for (final request in adapter.requests) _asked(request.headers),
  ];
}

void main() {
  late MemoryEtagCache cache;
  late _Server server;
  String? owner;

  setUp(() {
    cache = MemoryEtagCache();
    server = _Server();
    owner = 'u1';
  });

  ApiClient client([HttpClientAdapter? adapter]) => ApiClient(
    Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter ?? server.adapter,
    etags: cache,
    owner: () => owner,
  );

  test('a whole answer with an ETag is kept, and a 304 is answered with '
      'it', () async {
    final api = client();

    expect(await api.get('/map', conditional: true), {'units': 1});
    // The server's body is no longer sent: what comes is the one kept.
    server.data = {'units': 'not sent'};
    expect(await api.get('/map', conditional: true), {'units': 1});

    expect(server.asked, [null, 'W/"1"']);
    expect(server.statuses, [200, 304]);
  });

  test('a changed answer takes the place of the one kept', () async {
    final api = client();
    await api.get('/map', conditional: true);

    server
      ..etag = 'W/"2"'
      ..data = {'units': 2};
    expect(await api.get('/map', conditional: true), {'units': 2});
    expect(await api.get('/map', conditional: true), {'units': 2});

    expect(server.asked, [null, 'W/"1"', 'W/"2"']);
    expect(server.statuses, [200, 200, 304]);
  });

  test('another account is never answered with the first one’s', () async {
    final api = client();
    await api.get('/map', conditional: true);

    owner = 'u2';
    await api.get('/map', conditional: true);

    expect(server.asked, [null, null]);
    expect(cache.kept, hasLength(2));
  });

  test('with no account, nothing is kept or asked again', () async {
    owner = null;
    final api = client();

    await api.get('/map', conditional: true);
    await api.get('/map', conditional: true);

    expect(server.asked, [null, null]);
    expect(cache.kept, isEmpty);
  });

  test('a GET not marked conditional neither asks nor keeps', () async {
    final api = client();

    await api.get('/map');
    await api.get('/map', conditional: true);
    await api.get('/map');

    expect(server.asked, [null, null, null]);
    expect(cache.kept, hasLength(1));
  });

  test('the query is part of what is kept', () async {
    final api = client();

    await api.get('/word-bank', conditional: true);
    await api.get('/word-bank', query: {'kids': true}, conditional: true);
    await api.get('/word-bank', query: {'kids': true}, conditional: true);

    expect(server.asked, [null, null, 'W/"1"']);
  });

  test('a request with a token of its own keeps nothing', () async {
    final api = client();

    await api.get(
      '/map',
      options: ApiClient.asAccount('another'),
      conditional: true,
    );
    await api.get('/map', options: ApiClient.publicOptions, conditional: true);

    expect(server.asked, [null, null]);
    expect(cache.kept, isEmpty);
  });

  test('an answer that comes after the account changed isn’t '
      'kept', () async {
    final api = client(
      FakeHttpAdapter((_) {
        owner = 'u2';
        return FakeResponse(
          200,
          body: _envelope(1),
          headers: {
            'etag': ['W/"1"'],
          },
        );
      }),
    );

    expect(await api.get('/map', conditional: true), 1);
    expect(cache.kept, isEmpty);
  });

  test('a whole answer with no ETag keeps nothing', () async {
    server.etag = null;
    final api = client();

    await api.get('/map', conditional: true);
    await api.get('/map', conditional: true);

    expect(server.asked, [null, null]);
    expect(cache.kept, isEmpty);
  });

  test('a 304 to nothing asked is an error of the server’s', () async {
    final api = client(FakeHttpAdapter((_) => const FakeResponse(304)));

    expect(
      () => api.get('/map', conditional: true),
      throwsA(isA<ApiException>()),
    );
  });

  test('a token renewed on the way still asks again, and is answered with '
      'what is kept', () async {
    const first = AuthTokens(accessToken: 'a1', refreshToken: 'r1');
    const second = AuthTokens(accessToken: 'a2', refreshToken: 'r2');
    final tokens = FakeTokenStorage(first);
    var accepted = 'Bearer a1';
    final adapter = FakeHttpAdapter((options) {
      if (options.headers['Authorization'] != accepted) {
        return const FakeResponse(401);
      }
      return server.adapter.handler(options);
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        tokens: tokens,
        refresher: FakeTokenRefresher((_) async => second),
        retry: dio.fetch<Object?>,
        onSessionExpired: () async {},
      ),
    );
    final api = ApiClient(dio, etags: cache, owner: () => owner);
    await api.get('/map', conditional: true);

    // The first token has expired.
    accepted = 'Bearer a2';
    expect(await api.get('/map', conditional: true), {'units': 1});

    expect(
      [for (final request in adapter.requests) _asked(request.headers)],
      [null, 'W/"1"', 'W/"1"'],
    );
    expect(server.statuses, [200, 304]);
  });
}
