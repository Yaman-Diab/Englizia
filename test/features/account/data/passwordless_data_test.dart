import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/auth_interceptor.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/data/datasources/account_remote_data_source.dart';
import 'package:englizia/features/account/data/repositories/account_repository_impl.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/settings/data/datasources/settings_remote_data_source.dart';
import 'package:englizia/features/settings/data/models/sign_in_ways_model.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_http_adapter.dart';
import '../../../helpers/fakes.dart';

/// The mock's answer: a `TokenResponse` of a new account.
final _newAccountBody =
    jsonDecode(File(AccountFakeDataSource.registerAsset).readAsStringSync())
        as Map<String, Object?>;

/// The answers below follow the document's shapes (`EmailCodeSentDto`,
/// `TelegramStartDto`, `TelegramCheckDto`): the dev server has both ways
/// off (`auth.sign_in_method_off`), so none was seen yet.
Map<String, Object?> _envelope(int status, Object? data) => {
  'statusCode': status,
  'message': '',
  'data': data,
  'error': null,
  'traceId': '0',
};

final _sent = _envelope(202, {
  'resendAfterSeconds': 60,
  'expiresAt': '2026-12-15T10:15:00.000Z',
});

final _started = _envelope(201, {
  'code': 'EZ-7KQ4MX',
  'link': 'https://t.me/example_bot?start=EZ-7KQ4MX',
  'secret': 'the-secret',
  'expiresAt': '2026-12-15T10:10:00.000Z',
  'checkAfterSeconds': 3,
});

Map<String, Object?> _checked(String status, {Object? session}) =>
    _envelope(200, {'status': status, 'session': session});

Map<String, Object?> _conflict(String code) => {
  'statusCode': 409,
  'message': '',
  'data': null,
  'error': {'code': code, 'details': null},
  'traceId': '0',
};

const _guest = AuthTokens(
  accessToken: 'guest-access',
  refreshToken: 'guest-refresh',
  kind: AccountKind.guest,
);

const _answers = OnboardingPath(
  audience: TrackAudience.self,
  trackId: 'trk_general',
  dailyGoalMinutes: 10,
);

void main() {
  late FakeHttpAdapter adapter;
  String? savedDevice;

  setUp(() => savedDevice = null);

  AccountRepositoryImpl repository(
    FakeResponse Function(RequestOptions request) answer, {
    AuthTokens? session,
  }) {
    adapter = FakeHttpAdapter(answer);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    return AccountRepositoryImpl(
      AccountRemoteDataSourceImpl(ApiClient(dio)),
      tokens: FakeTokenStorage(session),
      savedDeviceId: () => savedDevice,
      saveDeviceId: (id) async => savedDevice = id,
      devicePlatform: 'android',
    );
  }

  List<String> paths() => [for (final r in adapter.requests) r.path];

  group('the ways the panel has on', () {
    test('the dev server’s: password, Google and the guest', () {
      final config =
          apiFixture('app_system_config_sign_in')['data']!
              as Map<String, Object?>;

      expect(SignInWaysModel.fromJson(config), const SignInWays(apple: false));
    });

    test('a config that names none keeps the ways there were', () {
      expect(SignInWaysModel.fromJson(const {}), SignInWays.fallback);
      expect(
        SignInWaysModel.fromJson(const {
          'signIn': {'telegram': true},
        }),
        const SignInWays(telegram: true),
      );
    });

    test('mock mode has every way on', () {
      final body =
          jsonDecode(
                File(SettingsFakeDataSource.configAsset).readAsStringSync(),
              )
              as Map<String, Object?>;

      expect(
        SignInWaysModel.fromJson(body['data']! as Map<String, Object?>),
        const SignInWays(emailCode: true, telegram: true),
      );
    });
  });

  group('a code sent by email', () {
    test(
      'POST /api/v1/auth/email-code/send to sign in, without a session',
      () async {
        final repo = repository((_) => FakeResponse(202, body: _sent));
        final before = DateTime.now();
        final result = await repo.sendEmailCode(' user@example.com ');

        final sent = (result as Ok<EmailCodeSent>).value;
        expect(sent.expiresAt, DateTime.utc(2026, 12, 15, 10, 15));
        expect(
          sent.resendAt.difference(before).inSeconds,
          inInclusiveRange(59, 61),
        );
        final request = adapter.requests.single;
        expect(request.path, '/api/v1/auth/email-code/send');
        expect(request.data, {
          'email': 'user@example.com',
          'purpose': 'sign_in',
        });
        expect(request.extra[AuthInterceptor.skipAuthKey], isTrue);
      },
    );

    test(
      'a way the panel turned off is refused as off (real answer)',
      () async {
        final result = await repository(
          (_) =>
              FakeResponse(422, body: apiFixture('auth_email_code_method_off')),
        ).sendEmailCode('user@example.com');

        expect(
          (result as Err).failure,
          isA<ValidationFailure>().having(
            (f) => f.code,
            'code',
            ApiErrorCodes.signInMethodOff,
          ),
        );
      },
    );

    test('an address that isn’t one names the email (real answer)', () async {
      final result = await repository(
        (_) => FakeResponse(
          400,
          body: apiFixture('auth_email_code_validation_failed'),
        ),
      ).sendEmailCode('not-an-email');

      expect(
        (result as Err).failure,
        isA<ValidationFailure>().having(
          (f) => f.fieldCodes.keys,
          'fields',
          contains('email'),
        ),
      );
    });

    test('the code signs in, keeps the device, and a new account takes the '
        'answers with its own token', () async {
      final repo = repository(
        (request) => switch (request.path) {
          '/api/v1/auth/email-code/send' => FakeResponse(202, body: _sent),
          '/api/v1/auth/email-code/verify' => FakeResponse(
            200,
            body: _newAccountBody,
          ),
          _ => const FakeResponse(200),
        },
      );
      await repo.sendEmailCode('user@example.com');
      final result = await repo.signInWithEmailCode(
        email: 'User@Example.com',
        code: '123456',
        name: ' Learner ',
        answers: _answers,
      );

      final session = (result as Ok<SocialSession>).value;
      expect(session.isNewAccount, isTrue);
      expect(session.keptGuest, isFalse);
      expect(paths(), [
        '/api/v1/auth/email-code/send',
        '/api/v1/auth/email-code/verify',
        '/api/v1/app/me/onboarding',
      ]);
      final verify = adapter.requests[1];
      expect(verify.data, {
        'email': 'User@Example.com',
        'code': '123456',
        'displayName': 'Learner',
        'deviceId': null,
        'platform': 'android',
      });
      expect(verify.extra[AuthInterceptor.skipAuthKey], isTrue);
      expect(savedDevice, isNotNull);
      expect(
        adapter.requests.last.headers['Authorization'],
        'Bearer ${session.tokens.accessToken}',
      );
    });

    test('a wrong or ended code is refused as such (real answer)', () async {
      final result = await repository(
        (_) => FakeResponse(400, body: apiFixture('auth_email_code_invalid')),
      ).signInWithEmailCode(email: 'user@example.com', code: '000000');

      expect(
        (result as Err).failure,
        isA<ValidationFailure>().having(
          (f) => f.code,
          'code',
          ApiErrorCodes.emailCodeInvalid,
        ),
      );
    });

    test('answers that didn’t arrive are sent again alone, the code not '
        'checked twice', () async {
      var onboarding = 0;
      final repo = repository(
        (request) => switch (request.path) {
          '/api/v1/auth/email-code/verify' => FakeResponse(
            200,
            body: _newAccountBody,
          ),
          '/api/v1/app/me/onboarding' when onboarding++ == 0 =>
            const FakeResponse(500),
          _ => const FakeResponse(200),
        },
      );
      final first = await repo.signInWithEmailCode(
        email: 'user@example.com',
        code: '123456',
        answers: _answers,
      );
      final again = await repo.signInWithEmailCode(
        email: 'user@example.com',
        code: '123456',
        answers: _answers,
      );

      expect(first, isA<Err<SocialSession>>());
      expect((again as Ok<SocialSession>).value.isNewAccount, isTrue);
      expect(paths(), [
        '/api/v1/auth/email-code/verify',
        '/api/v1/app/me/onboarding',
        '/api/v1/app/me/onboarding',
      ]);
    });

    test('a guest’s code is for its upgrade, with its session, and '
        'the guest becomes the member', () async {
      final repo = repository(
        (request) => switch (request.path) {
          '/api/v1/auth/email-code/send' => FakeResponse(202, body: _sent),
          _ => const FakeResponse(200),
        },
        session: _guest,
      );
      await repo.sendEmailCode('user@example.com');
      final result = await repo.signInWithEmailCode(
        email: 'user@example.com',
        code: '123456',
        name: 'Learner',
      );

      expect(
        result,
        Ok(
          SocialSession(
            tokens: _guest.asMember(),
            isNewAccount: false,
            keptGuest: true,
          ),
        ),
      );
      final send = adapter.requests.first;
      expect(send.data, {
        'email': 'user@example.com',
        'purpose': 'guest_upgrade',
      });
      expect(send.extra[AuthInterceptor.skipAuthKey], isNot(isTrue));
      final upgrade = adapter.requests.last;
      expect(upgrade.path, '/api/v1/auth/guest/upgrade/email-code');
      expect(upgrade.data, {
        'email': 'user@example.com',
        'code': '123456',
        'displayName': 'Learner',
      });
    });

    test(
      'a guest’s code for an email with an account signs in to it',
      () async {
        final repo = repository(
          (request) => switch ((request.data! as Map)['purpose']) {
            'guest_upgrade' => FakeResponse(
              409,
              body: _conflict(ApiErrorCodes.emailTaken),
            ),
            _ => FakeResponse(202, body: _sent),
          },
          session: _guest,
        );
        final result = await repo.sendEmailCode('user@example.com');

        expect(result, isA<Ok<EmailCodeSent>>());
        expect(
          [for (final r in adapter.requests) (r.data! as Map)['purpose']],
          ['guest_upgrade', 'sign_in'],
        );
      },
    );

    test('a code asked for signing in skips the guest’s upgrade', () async {
      final repo = repository(
        (_) => FakeResponse(202, body: _sent),
        session: _guest,
      );
      await repo.sendEmailCode('user@example.com', forSignIn: true);

      expect((adapter.requests.single.data! as Map)['purpose'], 'sign_in');
    });

    test(
      'the upgrade refused for an email with an account is a conflict',
      () async {
        final repo = repository(
          (request) => switch (request.path) {
            '/api/v1/auth/email-code/send' => FakeResponse(202, body: _sent),
            _ => FakeResponse(409, body: _conflict(ApiErrorCodes.emailTaken)),
          },
          session: _guest,
        );
        await repo.sendEmailCode('user@example.com');
        final result = await repo.signInWithEmailCode(
          email: 'user@example.com',
          code: '123456',
        );

        expect((result as Err).failure, isA<ConflictFailure>());
      },
    );
  });

  group('Telegram’s bot', () {
    test('POST /api/v1/auth/telegram/start to sign in, without a session; '
        'the secret stays out of the request handed on', () async {
      final repo = repository((_) => FakeResponse(201, body: _started));
      final result = await repo.startTelegram('+963933123456');

      expect(
        result,
        Ok(
          TelegramRequest(
            code: 'EZ-7KQ4MX',
            link: Uri.parse('https://t.me/example_bot?start=EZ-7KQ4MX'),
            expiresAt: DateTime.utc(2026, 12, 15, 10, 10),
            checkEvery: const Duration(seconds: 3),
          ),
        ),
      );
      final request = adapter.requests.single;
      expect(request.path, '/api/v1/auth/telegram/start');
      expect(request.data, {'phone': '+963933123456', 'purpose': 'sign_in'});
      expect(request.extra[AuthInterceptor.skipAuthKey], isTrue);
    });

    test('a number in the wrong form names the phone (real answer)', () async {
      final result = await repository(
        (_) => FakeResponse(
          400,
          body: apiFixture('auth_telegram_validation_failed'),
        ),
      ).startTelegram('0933 123');

      expect(
        (result as Err).failure,
        isA<ValidationFailure>().having((f) => f.fieldCodes['phone'], 'phone', [
          'phone_format',
        ]),
      );
    });

    test('asks with the secret until shared, then signs in and a new '
        'account takes the answers', () async {
      var checks = 0;
      final repo = repository(
        (request) => switch (request.path) {
          '/api/v1/auth/telegram/start' => FakeResponse(201, body: _started),
          '/api/v1/auth/telegram/check' => FakeResponse(
            200,
            body: checks++ == 0
                ? _checked('waiting')
                : _checked('verified', session: _newAccountBody['data']),
          ),
          _ => const FakeResponse(200),
        },
      );
      await repo.startTelegram('+963933123456');
      final waiting = await repo.checkTelegram(answers: _answers);
      final shared = await repo.checkTelegram(answers: _answers);

      expect(waiting, const Ok(TelegramCheck(TelegramStatus.waiting)));
      final session = (shared as Ok<TelegramCheck>).value.session!;
      expect(session.isNewAccount, isTrue);
      expect(paths(), [
        '/api/v1/auth/telegram/start',
        '/api/v1/auth/telegram/check',
        '/api/v1/auth/telegram/check',
        '/api/v1/app/me/onboarding',
      ]);
      final check = adapter.requests[1];
      expect(check.data, {
        'secret': 'the-secret',
        'displayName': null,
        'deviceId': null,
        'platform': 'android',
      });
      expect(check.extra[AuthInterceptor.skipAuthKey], isTrue);
      expect(savedDevice, isNotNull);
    });

    test(
      'another number shared ends the request: asking again is refused',
      () async {
        final repo = repository(
          (request) => switch (request.path) {
            '/api/v1/auth/telegram/start' => FakeResponse(201, body: _started),
            _ => FakeResponse(200, body: _checked('mismatch')),
          },
        );
        await repo.startTelegram('+963933123456');

        expect(
          await repo.checkTelegram(),
          const Ok(TelegramCheck(TelegramStatus.mismatch)),
        );
        expect(
          ((await repo.checkTelegram()) as Err).failure.code,
          ApiErrorCodes.telegramSecretInvalid,
        );
      },
    );

    test(
      'a used request and a status the app doesn’t know have ended',
      () async {
        for (final status in ['expired', 'used', 'something_new']) {
          final repo = repository(
            (request) => switch (request.path) {
              '/api/v1/auth/telegram/start' => FakeResponse(
                201,
                body: _started,
              ),
              _ => FakeResponse(200, body: _checked(status)),
            },
          );
          await repo.startTelegram('+963933123456');

          expect(
            await repo.checkTelegram(),
            const Ok(TelegramCheck(TelegramStatus.expired)),
            reason: status,
          );
        }
      },
    );

    test('an unknown secret is refused as such (real answer)', () async {
      final repo = repository(
        (request) => switch (request.path) {
          '/api/v1/auth/telegram/start' => FakeResponse(201, body: _started),
          _ => FakeResponse(
            400,
            body: apiFixture('auth_telegram_secret_invalid'),
          ),
        },
      );
      await repo.startTelegram('+963933123456');

      expect(
        ((await repo.checkTelegram()) as Err).failure,
        isA<ValidationFailure>().having(
          (f) => f.code,
          'code',
          ApiErrorCodes.telegramSecretInvalid,
        ),
      );
    });

    test('a guest’s request is for its upgrade; once shared, the upgrade '
        'takes the secret, and a retry doesn’t ask again', () async {
      var upgrades = 0;
      final repo = repository(
        (request) => switch (request.path) {
          '/api/v1/auth/telegram/start' => FakeResponse(201, body: _started),
          '/api/v1/auth/telegram/check' => FakeResponse(
            200,
            body: _checked('verified'),
          ),
          _ when upgrades++ == 0 => const FakeResponse(500),
          _ => const FakeResponse(200),
        },
        session: _guest,
      );
      await repo.startTelegram('+963933123456');
      final failed = await repo.checkTelegram();
      final result = await repo.checkTelegram();

      expect(failed, isA<Err<TelegramCheck>>());
      expect(
        result,
        Ok(
          TelegramCheck(
            TelegramStatus.verified,
            session: SocialSession(
              tokens: _guest.asMember(),
              isNewAccount: false,
              keptGuest: true,
            ),
          ),
        ),
      );
      expect(paths(), [
        '/api/v1/auth/telegram/start',
        '/api/v1/auth/telegram/check',
        '/api/v1/auth/guest/upgrade/telegram',
        '/api/v1/auth/guest/upgrade/telegram',
      ]);
      expect((adapter.requests.first.data! as Map)['purpose'], 'guest_upgrade');
      expect(adapter.requests.last.data, {'secret': 'the-secret'});
    });

    test(
      'a guest’s request for a number with an account signs in to it',
      () async {
        final repo = repository(
          (request) => switch ((request.data! as Map)['purpose']) {
            'guest_upgrade' => FakeResponse(
              409,
              body: _conflict(ApiErrorCodes.externalLoginConflict),
            ),
            _ => FakeResponse(201, body: _started),
          },
          session: _guest,
        );

        expect(
          await repo.startTelegram('+963933123456'),
          isA<Ok<TelegramRequest>>(),
        );
        expect(
          [for (final r in adapter.requests) (r.data! as Map)['purpose']],
          ['guest_upgrade', 'sign_in'],
        );
      },
    );

    test('asking with no request begun is refused as an ended one', () async {
      final result = await repository(
        (_) => const FakeResponse(200),
      ).checkTelegram();

      expect((result as Err).failure.code, ApiErrorCodes.telegramSecretInvalid);
      expect(adapter.requests, isEmpty);
    });

    test('signing out forgets the request', () async {
      final repo = repository(
        (request) => switch (request.path) {
          '/api/v1/auth/telegram/start' => FakeResponse(201, body: _started),
          _ => const FakeResponse(200),
        },
      );
      await repo.startTelegram('+963933123456');
      await repo.logOut();

      expect(
        ((await repo.checkTelegram()) as Err).failure.code,
        ApiErrorCodes.telegramSecretInvalid,
      );
    });
  });

  group('to link a way or confirm a change (N-33)', () {
    const member = AuthTokens(accessToken: 'access', refreshToken: 'refresh');

    test('a code to the account’s own email, with its session', () async {
      final repo = repository(
        (_) => FakeResponse(202, body: _sent),
        session: member,
      );
      final result = await repo.sendConfirmCode(' user@example.com ');

      expect(result, isA<Ok<EmailCodeSent>>());
      final send = adapter.requests.single;
      expect(send.path, '/api/v1/auth/email-code/send');
      expect(send.data, {'email': 'user@example.com', 'purpose': 'confirm'});
      expect(send.extra[AuthInterceptor.skipAuthKey], isNot(isTrue));
    });

    test(
      'a guest is refused, as it has nothing to confirm (real answer)',
      () async {
        final result = await repository(
          (_) => FakeResponse(
            403,
            body: apiFixture('auth_email_code_confirm_not_allowed'),
          ),
          session: _guest,
        ).sendConfirmCode('user@example.com');

        expect(
          (result as Err).failure,
          isA<ForbiddenFailure>().having(
            (failure) => failure.code,
            'code',
            ApiErrorCodes.accountNotAllowed,
          ),
        );
      },
    );

    for (final (aim, purpose) in [
      (TelegramAim.link, 'link'),
      (TelegramAim.confirm, 'confirm'),
    ]) {
      test('Telegram to $purpose: once shared, its secret is given once, '
          'and asking again answers shared with no new ask', () async {
        final repo = repository(
          (request) => switch (request.path) {
            '/api/v1/auth/telegram/start' => FakeResponse(201, body: _started),
            _ => FakeResponse(200, body: _checked('verified')),
          },
          session: member,
        );
        await repo.startTelegram('+963933123456', aim: aim);
        expect(repo.takeTelegramProof(), isNull, reason: 'not shared yet');

        final checked = await repo.checkTelegram();
        final again = await repo.checkTelegram();

        expect(checked, const Ok(TelegramCheck(TelegramStatus.verified)));
        expect(again, const Ok(TelegramCheck(TelegramStatus.verified)));
        expect(paths(), [
          '/api/v1/auth/telegram/start',
          '/api/v1/auth/telegram/check',
        ]);
        final start = adapter.requests.first;
        expect(start.data, {'phone': '+963933123456', 'purpose': purpose});
        expect(start.extra[AuthInterceptor.skipAuthKey], isNot(isTrue));
        expect(adapter.requests.last.data, {
          'secret': 'the-secret',
          'displayName': null,
          'deviceId': null,
          'platform': 'android',
        });
        expect(repo.takeTelegramProof()?.secret, 'the-secret');
        expect(repo.takeTelegramProof(), isNull);
      });
    }

    test('a request to sign in gives no secret away', () async {
      final repo = repository(
        (request) => switch (request.path) {
          '/api/v1/auth/telegram/start' => FakeResponse(201, body: _started),
          _ => FakeResponse(200, body: _checked('waiting')),
        },
      );
      await repo.startTelegram('+963933123456');
      await repo.checkTelegram();

      expect(repo.takeTelegramProof(), isNull);
    });

    test('another number shared ends the request, with no secret', () async {
      final repo = repository(
        (request) => switch (request.path) {
          '/api/v1/auth/telegram/start' => FakeResponse(201, body: _started),
          _ => FakeResponse(200, body: _checked('mismatch')),
        },
        session: member,
      );
      await repo.startTelegram('+963933123456', aim: TelegramAim.confirm);

      expect(
        await repo.checkTelegram(),
        const Ok(TelegramCheck(TelegramStatus.mismatch)),
      );
      expect(repo.takeTelegramProof(), isNull);
    });
  });
}
