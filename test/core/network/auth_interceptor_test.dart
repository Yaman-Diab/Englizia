import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/auth_interceptor.dart';
import 'package:englizia/core/session/account_suspension.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/fakes.dart';

void main() {
  const oldTokens = AuthTokens(accessToken: 'old', refreshToken: 'r1');
  const newTokens = AuthTokens(accessToken: 'new', refreshToken: 'r2');

  late FakeTokenStorage storage;
  late int expiredCalls;

  setUp(() {
    storage = FakeTokenStorage(oldTokens);
    expiredCalls = 0;
  });

  final clock = DateTime.utc(2026, 10, 28, 12);

  Dio buildDio(
    FakeHttpAdapter adapter,
    FakeTokenRefresher refresher, {
    AccountSuspension? suspension,
  }) {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        tokens: storage,
        refresher: refresher,
        retry: dio.fetch<Object?>,
        onSessionExpired: () async => expiredCalls++,
        suspension: suspension,
        now: () => clock,
      ),
    );
    return dio;
  }

  /// Accepts only the new token, like a server after the old one expired.
  FakeHttpAdapter acceptsOnlyNewToken() => FakeHttpAdapter(
    (options) => options.headers['Authorization'] == 'Bearer new'
        ? const FakeResponse(200, body: {'ok': true})
        : const FakeResponse(401),
  );

  test('attaches the bearer token, except for skipAuth requests', () async {
    final adapter = FakeHttpAdapter((_) => const FakeResponse(200));
    final dio = buildDio(adapter, FakeTokenRefresher((_) async => newTokens));

    await dio.get<Object?>('/me');
    await dio.post<Object?>(
      '/login',
      options: Options(extra: {AuthInterceptor.skipAuthKey: true}),
    );

    expect(adapter.requests[0].headers['Authorization'], 'Bearer old');
    expect(adapter.requests[1].headers.containsKey('Authorization'), isFalse);
  });

  test('on 401 refreshes once, stores the new pair and retries', () async {
    final adapter = acceptsOnlyNewToken();
    final refresher = FakeTokenRefresher((_) async => newTokens);
    final dio = buildDio(adapter, refresher);

    final response = await dio.get<Object?>('/lessons');

    expect(response.statusCode, 200);
    expect(refresher.calls, 1);
    expect(storage.tokens, newTokens);
    expect(adapter.requests.map((r) => r.headers['Authorization']), [
      'Bearer old',
      'Bearer new',
    ]);
    expect(expiredCalls, 0);
  });

  test('concurrent 401s share a single refresh', () async {
    final refresher = FakeTokenRefresher((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return newTokens;
    });
    final dio = buildDio(acceptsOnlyNewToken(), refresher);

    final responses = await Future.wait([
      dio.get<Object?>('/a'),
      dio.get<Object?>('/b'),
      dio.get<Object?>('/c'),
    ]);

    expect(responses.map((r) => r.statusCode), [200, 200, 200]);
    expect(refresher.calls, 1);
  });

  FakeTokenRefresher refresherFailingWith(int status) => FakeTokenRefresher(
    (_) => Future.error(
      DioException(
        requestOptions: RequestOptions(path: '/refresh'),
        response: Response<Object?>(
          requestOptions: RequestOptions(path: '/refresh'),
          statusCode: status,
        ),
        type: DioExceptionType.badResponse,
      ),
    ),
  );

  for (final status in [400, 401, 403]) {
    test('a $status from the refresh endpoint expires the session', () async {
      final dio = buildDio(
        FakeHttpAdapter((_) => const FakeResponse(401)),
        refresherFailingWith(status),
      );

      await expectLater(
        dio.get<Object?>('/lessons'),
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'status',
            401,
          ),
        ),
      );
      expect(expiredCalls, 1);
    });
  }

  for (final status in [429, 500, 502, 503]) {
    test('a $status from the refresh endpoint keeps the session', () async {
      final dio = buildDio(
        FakeHttpAdapter((_) => const FakeResponse(401)),
        refresherFailingWith(status),
      );

      await expectLater(
        dio.get<Object?>('/lessons'),
        throwsA(isA<DioException>()),
      );
      expect(expiredCalls, 0);
      expect(storage.tokens, oldTokens);
    });
  }

  group('an account deleted while its token still works', () {
    /// `404` in the server's envelope.
    FakeResponse notFound(String code) => FakeResponse(
      404,
      body: {
        'statusCode': 404,
        'message': 'Not found',
        'data': null,
        'error': {'code': code, 'details': null},
      },
    );

    test('`user.not_found`, as the dev server answers a deleted guest, ends '
        'the session with no refresh', () async {
      final refresher = FakeTokenRefresher((_) async => newTokens);
      final dio = buildDio(
        FakeHttpAdapter(
          (_) => FakeResponse(404, body: apiFixture('app_me_user_not_found')),
        ),
        refresher,
      );

      await expectLater(
        dio.get<Object?>('/me'),
        throwsA(
          isA<DioException>().having(
            (e) => e.response?.statusCode,
            'status',
            404,
          ),
        ),
      );
      expect(expiredCalls, 1);
      expect(refresher.calls, 0);
    });

    test('any other 404 keeps it', () async {
      final dio = buildDio(
        FakeHttpAdapter((_) => notFound(ApiErrorCodes.routeNotFound)),
        FakeTokenRefresher((_) async => newTokens),
      );

      await expectLater(dio.get<Object?>('/x'), throwsA(isA<DioException>()));
      expect(expiredCalls, 0);
    });

    test('one from a call that carries no account keeps it', () async {
      final dio = buildDio(
        FakeHttpAdapter((_) => notFound(ApiErrorCodes.userNotFound)),
        FakeTokenRefresher((_) async => newTokens),
      );

      await expectLater(
        dio.post<Object?>(
          '/login',
          options: Options(extra: {AuthInterceptor.skipAuthKey: true}),
        ),
        throwsA(isA<DioException>()),
      );
      expect(expiredCalls, 0);
    });
  });

  group('a guest suspended from the panel', () {
    const guest = AuthTokens(
      accessToken: 'old',
      refreshToken: 'r1',
      kind: AccountKind.guest,
      userId: 'guest-1',
    );
    const renewed = AuthTokens(
      accessToken: 'new',
      refreshToken: 'r2',
      kind: AccountKind.guest,
      userId: 'guest-1',
    );

    late AccountSuspension suspension;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({'app.has_launched': true});
      storage = FakeTokenStorage(guest);
      final session = AppSessionController(
        tokens: storage,
        settings: SettingsStorageService(await SharedPreferences.getInstance()),
      );
      await session.bootstrap();
      suspension = AccountSuspension(session);
      addTearDown(suspension.dispose);
    });

    /// The refresh endpoint's `403`, with the server's envelope.
    DioException refused(String code) => DioException(
      requestOptions: RequestOptions(path: '/refresh'),
      response: Response<Object?>(
        requestOptions: RequestOptions(path: '/refresh'),
        statusCode: 403,
        data: {
          'statusCode': 403,
          'message': 'Refused',
          'data': null,
          'error': {'code': code, 'details': null},
        },
      ),
      type: DioExceptionType.badResponse,
    );

    Matcher saysSuspended() => isA<DioException>()
        .having((e) => e.requestOptions.path, 'its own request', '/lessons')
        .having(
          (e) => ApiClient.convertDioException(e),
          'as the app reads it',
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 403)
              .having((e) => e.code, 'code', ApiErrorCodes.accountDisabled),
        );

    test('keeps its tokens, and its request reads the suspension', () async {
      final refresher = FakeTokenRefresher(
        (_) => Future.error(refused(ApiErrorCodes.accountDisabled)),
      );
      final dio = buildDio(
        FakeHttpAdapter((_) => const FakeResponse(401)),
        refresher,
        suspension: suspension,
      );

      await expectLater(dio.get<Object?>('/lessons'), throwsA(saysSuspended()));

      expect(expiredCalls, 0);
      expect(storage.tokens, guest);
      expect(storage.clearCount, 0);
      expect(suspension.raised, isTrue);
    });

    test('meanwhile nothing of the account reaches the server', () async {
      final refresher = FakeTokenRefresher(
        (_) => Future.error(refused(ApiErrorCodes.accountDisabled)),
      );
      final adapter = FakeHttpAdapter(
        (options) => options.headers.containsKey('Authorization')
            ? const FakeResponse(401)
            : const FakeResponse(200),
      );
      final dio = buildDio(adapter, refresher, suspension: suspension);
      await expectLater(dio.get<Object?>('/lessons'), throwsA(anything));

      await expectLater(dio.get<Object?>('/lessons'), throwsA(saysSuspended()));
      expect(refresher.calls, 1);
      expect(adapter.requests, hasLength(1));

      // What needs no account still goes: support's contacts are read so.
      final open = await dio.get<Object?>(
        '/system/config',
        options: Options(extra: {AuthInterceptor.skipAuthKey: true}),
      );
      expect(open.statusCode, 200);
    });

    test('refused before the token runs out too', () async {
      storage.tokens = AuthTokens(
        accessToken: 'old',
        refreshToken: 'r1',
        kind: AccountKind.guest,
        accessExpiresAt: clock,
      );
      final adapter = FakeHttpAdapter((_) => const FakeResponse(200));
      final dio = buildDio(
        adapter,
        FakeTokenRefresher(
          (_) => Future.error(refused(ApiErrorCodes.accountDisabled)),
        ),
        suspension: suspension,
      );

      await expectLater(dio.get<Object?>('/lessons'), throwsA(saysSuspended()));
      expect(adapter.requests, isEmpty);
      expect(expiredCalls, 0);
      expect(suspension.raised, isTrue);
    });

    test('asked again: still refused, or back with new tokens', () async {
      var restored = false;
      final refresher = FakeTokenRefresher(
        (_) => restored
            ? Future.value(renewed)
            : Future.error(refused(ApiErrorCodes.accountDisabled)),
      );
      final dio = buildDio(
        FakeHttpAdapter(
          (options) => options.headers['Authorization'] == 'Bearer new'
              ? const FakeResponse(200)
              : const FakeResponse(401),
        ),
        refresher,
        suspension: suspension,
      );
      await expectLater(dio.get<Object?>('/lessons'), throwsA(anything));

      Future<bool> ask() async {
        try {
          await dio.get<Object?>('/me');
          return true;
        } on DioException {
          return false;
        }
      }

      expect(await suspension.askAgain(ask), SuspensionCheck.suspended);
      expect(refresher.calls, 2);
      expect(storage.tokens, guest);

      restored = true;
      expect(await suspension.askAgain(ask), SuspensionCheck.lifted);
      expect(storage.tokens, renewed);
      expect((await dio.get<Object?>('/lessons')).statusCode, 200);
    });

    test('any other refusal of its refresh ends the session', () async {
      final dio = buildDio(
        FakeHttpAdapter((_) => const FakeResponse(401)),
        FakeTokenRefresher(
          (_) => Future.error(refused('auth.origin_not_allowed')),
        ),
        suspension: suspension,
      );

      await expectLater(dio.get<Object?>('/lessons'), throwsA(anything));
      expect(expiredCalls, 1);
      expect(suspension.raised, isFalse);
    });

    test('a member refused the same way signs in again', () async {
      storage.tokens = oldTokens;
      final dio = buildDio(
        FakeHttpAdapter((_) => const FakeResponse(401)),
        FakeTokenRefresher(
          (_) => Future.error(refused(ApiErrorCodes.accountDisabled)),
        ),
        suspension: suspension,
      );

      await expectLater(dio.get<Object?>('/lessons'), throwsA(anything));
      expect(expiredCalls, 1);
      expect(suspension.raised, isFalse);
    });
  });

  test('a malformed refresh response keeps the session', () async {
    final refresher = FakeTokenRefresher(
      (_) => Future.error(const FormatException('no access token')),
    );
    final dio = buildDio(
      FakeHttpAdapter((_) => const FakeResponse(401)),
      refresher,
    );

    await expectLater(
      dio.get<Object?>('/lessons'),
      throwsA(isA<DioException>()),
    );
    expect(expiredCalls, 0);
    expect(storage.tokens, oldTokens);
  });

  test('an unreachable refresh endpoint keeps the session', () async {
    final refresher = FakeTokenRefresher(
      (_) => Future.error(
        DioException.connectionError(
          requestOptions: RequestOptions(path: '/refresh'),
          reason: 'offline',
        ),
      ),
    );
    final dio = buildDio(
      FakeHttpAdapter((_) => const FakeResponse(401)),
      refresher,
    );

    await expectLater(
      dio.get<Object?>('/lessons'),
      throwsA(isA<DioException>()),
    );
    expect(expiredCalls, 0);
    expect(storage.tokens, oldTokens);
  });

  test('a retried request that fails again is not refreshed again', () async {
    final refresher = FakeTokenRefresher((_) async => newTokens);
    final dio = buildDio(
      FakeHttpAdapter((_) => const FakeResponse(401)),
      refresher,
    );

    await expectLater(
      dio.get<Object?>('/lessons'),
      throwsA(isA<DioException>()),
    );
    expect(refresher.calls, 1);
  });

  group('before the access token expires', () {
    AuthTokens expiringIn(Duration left) => AuthTokens(
      accessToken: 'old',
      refreshToken: 'r1',
      accessExpiresAt: clock.add(left),
    );

    test('refreshes first, then sends the new token', () async {
      storage = FakeTokenStorage(expiringIn(const Duration(seconds: 10)));
      final adapter = FakeHttpAdapter((_) => const FakeResponse(200));
      final refresher = FakeTokenRefresher((_) async => newTokens);

      await buildDio(adapter, refresher).get<Object?>('/me');

      expect(refresher.calls, 1);
      expect(storage.tokens, newTokens);
      expect(adapter.requests.single.headers['Authorization'], 'Bearer new');
    });

    test('a token with time left is sent as it is', () async {
      storage = FakeTokenStorage(expiringIn(const Duration(minutes: 5)));
      final adapter = FakeHttpAdapter((_) => const FakeResponse(200));
      final refresher = FakeTokenRefresher((_) async => newTokens);

      await buildDio(adapter, refresher).get<Object?>('/me');

      expect(refresher.calls, 0);
      expect(adapter.requests.single.headers['Authorization'], 'Bearer old');
    });

    test('concurrent requests share one early refresh', () async {
      storage = FakeTokenStorage(expiringIn(Duration.zero));
      final adapter = FakeHttpAdapter((_) => const FakeResponse(200));
      final refresher = FakeTokenRefresher((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return newTokens;
      });
      final dio = buildDio(adapter, refresher);

      await Future.wait([
        dio.get<Object?>('/a'),
        dio.get<Object?>('/b'),
        dio.get<Object?>('/c'),
      ]);

      expect(refresher.calls, 1);
      expect(adapter.requests.map((r) => r.headers['Authorization']).toSet(), {
        'Bearer new',
      });
    });

    test('a rejected refresh ends the session', () async {
      storage = FakeTokenStorage(expiringIn(Duration.zero));
      final adapter = FakeHttpAdapter((_) => const FakeResponse(200));
      final refresher = FakeTokenRefresher(
        (_) async => throw DioException(
          requestOptions: RequestOptions(path: '/api/v1/auth/refresh'),
          response: Response(
            requestOptions: RequestOptions(path: '/api/v1/auth/refresh'),
            statusCode: 401,
          ),
          type: DioExceptionType.badResponse,
        ),
      );

      await buildDio(adapter, refresher).get<Object?>('/me');

      expect(expiredCalls, 1);
      expect(
        adapter.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
    });

    test('an unreachable refresh still sends the current token', () async {
      storage = FakeTokenStorage(expiringIn(Duration.zero));
      final adapter = FakeHttpAdapter((_) => const FakeResponse(200));
      final refresher = FakeTokenRefresher(
        (_) async => throw DioException(
          requestOptions: RequestOptions(path: '/api/v1/auth/refresh'),
          type: DioExceptionType.connectionError,
        ),
      );

      await buildDio(adapter, refresher).get<Object?>('/me');

      expect(expiredCalls, 0);
      expect(adapter.requests.single.headers['Authorization'], 'Bearer old');
    });
  });
}
