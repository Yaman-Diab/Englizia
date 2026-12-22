import 'package:dio/dio.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/account/data/datasources/account_remote_data_source.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/me/data/datasources/profile_remote_data_source.dart';
import 'package:englizia/features/me/data/models/account_ways_model.dart';
import 'package:englizia/features/me/data/repositories/profile_repository_impl.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/fakes.dart';

/// A member's `UserDto`, the real guest's (`app_me_guest`) with an account's
/// type, email and ways: the dev server has no member to read.
Map<String, Object?> _user(List<String> methods) {
  final body = Map<String, Object?>.of(apiFixture('app_me_guest'));
  body['data'] = {
    ...(body['data']! as Map<String, Object?>),
    'accountType': 'standard',
    'email': 'user@example.com',
    'emailVerified': true,
    'authMethods': methods,
  };
  return body;
}

Map<String, Object?> _refusal(int status, String code) => {
  'statusCode': status,
  'message': '',
  'data': null,
  'error': {'code': code, 'details': null},
  'traceId': '0',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the contract', () {
    test('every way in is read from authMethods, any other left out', () {
      final ways = AccountWaysModel.fromUser(const {
        'accountType': 'standard',
        'email': ' user@example.com ',
        'authMethods': [
          'password',
          'Google',
          'apple',
          'telegram',
          'email_code',
          'facebook',
        ],
      });

      expect(ways.methods, {
        SignInMethod.password,
        SignInMethod.google,
        SignInMethod.apple,
        SignInMethod.telegram,
        SignInMethod.emailCode,
      });
      expect(ways.email, 'user@example.com');
      expect(ways.guest, isFalse);
    });

    test('an account made with Telegram has no email', () {
      final ways = AccountWaysModel.fromUser(const {
        'accountType': 'standard',
        'email': '',
        'authMethods': ['telegram'],
      });

      expect(ways, const AccountWays(methods: {SignInMethod.telegram}));
      expect(ways.isLast(SignInMethod.telegram), isTrue);
    });

    test('the last way in is the only one', () {
      const two = AccountWays(
        methods: {SignInMethod.google, SignInMethod.emailCode},
      );
      expect(two.isLast(SignInMethod.google), isFalse);
      expect(
        const AccountWays(
          methods: {SignInMethod.google},
        ).isLast(SignInMethod.google),
        isTrue,
      );
    });

    test('the confirm holds one way; a guest’s is empty', () {
      expect(AccountProofModel.toJson(const PasswordProof('pass')), {
        'password': 'pass',
      });
      expect(AccountProofModel.toJson(const GoogleProof('token')), {
        'google': {'idToken': 'token'},
      });
      expect(AccountProofModel.toJson(const EmailCodeProof('123456')), {
        'emailCode': '123456',
      });
      expect(AccountProofModel.toJson(const TelegramProof('the-secret')), {
        'telegramSecret': 'the-secret',
      });
      expect(AccountProofModel.toJson(const NoProof()), isEmpty);
    });

    test('only a linked way has a provider’s name', () {
      expect(AccountWaysModel.provider(SignInMethod.google), 'google');
      expect(AccountWaysModel.provider(SignInMethod.apple), 'apple');
      expect(AccountWaysModel.provider(SignInMethod.telegram), 'telegram');
      expect(
        () => AccountWaysModel.provider(SignInMethod.password),
        throwsArgumentError,
      );
    });
  });

  group('the ways’ changes', () {
    late FakeHttpAdapter adapter;
    late ProfileRepositoryImpl repository;

    Future<void> answer(FakeResponse Function() response) async {
      SharedPreferences.setMockInitialValues({});
      adapter = FakeHttpAdapter((_) => response());
      repository = ProfileRepositoryImpl(
        ProfileRemoteDataSourceImpl(
          ApiClient(
            Dio(BaseOptions(baseUrl: 'https://api.test'))
              ..httpClientAdapter = adapter,
          ),
        ),
        settings: SettingsStorageService(await SharedPreferences.getInstance()),
        tokens: FakeTokenStorage(),
        devicePlatform: 'android',
      );
    }

    test('Google is linked with its token and a password, and the ways '
        'come back', () async {
      await answer(
        () => FakeResponse(200, body: _user(['password', 'google'])),
      );

      final result = await repository.linkGoogle(
        'token',
        const PasswordProof('pass'),
      );

      final request = adapter.requests.single;
      expect(request.path, '/api/v1/app/me/sign-in-methods/google');
      expect(request.data, {
        'idToken': 'token',
        'confirm': {'password': 'pass'},
      });
      expect(
        result,
        const Ok(
          AccountWays(
            methods: {SignInMethod.password, SignInMethod.google},
            email: 'user@example.com',
          ),
        ),
      );
    });

    test('Telegram is linked with its secret, confirmed by a code', () async {
      await answer(
        () => FakeResponse(200, body: _user(['email_code', 'telegram'])),
      );

      final result = await repository.linkTelegram(
        const TelegramProof('the-secret'),
        const EmailCodeProof('123456'),
      );

      final request = adapter.requests.single;
      expect(request.path, '/api/v1/app/me/sign-in-methods/telegram');
      expect(request.data, {
        'secret': 'the-secret',
        'confirm': {'emailCode': '123456'},
      });
      expect((result as Ok<AccountWays>).value.telegram, isTrue);
    });

    test('a way is unlinked by its own path, confirmed by Telegram', () async {
      await answer(() => FakeResponse(200, body: _user(['telegram'])));

      final result = await repository.unlink(
        SignInMethod.google,
        const TelegramProof('the-secret'),
      );

      final request = adapter.requests.single;
      expect(request.path, '/api/v1/app/me/sign-in-methods/google/unlink');
      expect(request.data, {
        'confirm': {'telegramSecret': 'the-secret'},
      });
      expect((result as Ok<AccountWays>).value.google, isFalse);
    });

    test('a password is added, confirmed by Google', () async {
      await answer(
        () => FakeResponse(200, body: _user(['google', 'password'])),
      );

      final result = await repository.addPassword(
        'new-pass',
        const GoogleProof('token'),
      );

      final request = adapter.requests.single;
      expect(request.path, '/api/v1/app/me/password');
      expect(request.data, {
        'newPassword': 'new-pass',
        'confirm': {
          'google': {'idToken': 'token'},
        },
      });
      expect((result as Ok<AccountWays>).value.password, isTrue);
    });

    test(
      'the preferences and the ways asked at once read /app/me once',
      () async {
        await answer(
          () => FakeResponse(200, body: _user(['password', 'google'])),
        );
        final (_, ways) = await (
          repository.getPreferences(),
          repository.getAccountWays(),
        ).wait;

        expect(adapter.requests.single.path, '/api/v1/app/me');
        expect((ways as Ok<AccountWays>).value.google, isTrue);

        await repository.getAccountWays();
        expect(
          adapter.requests,
          hasLength(2),
          reason: 'a later ask reads again',
        );
      },
    );

    test('a guest is refused each change (real answers)', () async {
      for (final (fixture, change) in [
        (
          'app_me_password_not_allowed',
          () => repository.addPassword('new-pass', const NoProof()),
        ),
        (
          'app_me_sign_in_methods_unlink_not_allowed',
          () => repository.unlink(SignInMethod.google, const NoProof()),
        ),
      ]) {
        await answer(() => FakeResponse(403, body: apiFixture(fixture)));
        final result = await change();

        expect(
          (result as Err).failure,
          isA<ForbiddenFailure>().having(
            (failure) => failure.code,
            'code',
            ApiErrorCodes.accountNotAllowed,
          ),
        );
      }
    });

    test('the document’s refusals keep their codes', () async {
      for (final (status, code, type) in [
        (422, ApiErrorCodes.lastSignInMethod, ValidationFailure),
        (409, ApiErrorCodes.passwordExists, ConflictFailure),
        (409, ApiErrorCodes.externalLoginConflict, ConflictFailure),
        (400, ApiErrorCodes.currentPasswordInvalid, ValidationFailure),
        (400, ApiErrorCodes.reauthInvalid, ValidationFailure),
      ]) {
        await answer(() => FakeResponse(status, body: _refusal(status, code)));
        final result = await repository.unlink(
          SignInMethod.google,
          const PasswordProof('pass'),
        );

        final failure = (result as Err).failure;
        expect(failure.runtimeType, type, reason: code);
        expect(failure.code, code);
      }
    });
  });

  group('mock mode', () {
    ProfileFakeDataSource source() =>
        ProfileFakeDataSource(rootBundle, latency: Duration.zero);

    test('the mock’s account has a password, Google and the code, and an '
        'email', () async {
      final ways = AccountWaysModel.fromUser(await source().getPreferences());

      expect(ways.methods, {
        SignInMethod.password,
        SignInMethod.google,
        SignInMethod.emailCode,
      });
      expect(ways.email, 'user@example.com');
    });

    test('Telegram is linked, and the ways follow', () async {
      final mock = source();
      final user = await mock.linkSignInMethod('telegram', const {
        'secret': 'the-secret',
        'confirm': {'emailCode': AccountFakeDataSource.emailCode},
      });

      expect(AccountWaysModel.fromUser(user).telegram, isTrue);
      expect(
        AccountWaysModel.fromUser(await mock.getPreferences()).telegram,
        isTrue,
      );
    });

    test('a wrong password or code is refused as the server would', () async {
      for (final (confirm, code) in [
        (const {'password': 'no'}, ApiErrorCodes.currentPasswordInvalid),
        (const {'emailCode': '000000'}, ApiErrorCodes.emailCodeInvalid),
        (const <String, Object?>{}, ApiErrorCodes.reauthRequired),
      ]) {
        await expectLater(
          source().unlinkSignInMethod('google', {'confirm': confirm}),
          throwsA(
            isA<ApiException>().having((error) => error.code, 'code', code),
          ),
        );
      }
    });

    test('the last way in stays, and a second password is refused', () async {
      final mock = source();
      const confirm = {
        'confirm': {'password': ProfileFakeDataSource.mockPassword},
      };
      await mock.unlinkSignInMethod('google', confirm);
      await mock.unlinkSignInMethod('email_code', confirm);

      await expectLater(
        mock.unlinkSignInMethod('password', confirm),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            ApiErrorCodes.lastSignInMethod,
          ),
        ),
      );
      await expectLater(
        mock.addPassword({'newPassword': 'new-pass', ...confirm}),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            ApiErrorCodes.passwordExists,
          ),
        ),
      );
    });
  });
}
