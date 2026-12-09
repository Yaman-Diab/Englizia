import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/data/datasources/account_remote_data_source.dart';
import 'package:englizia/features/account/data/models/trial_sign_in_model.dart';
import 'package:englizia/features/account/data/repositories/account_repository_impl.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_http_adapter.dart';
import '../../../helpers/fakes.dart';

Map<String, Object?> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

final _trialBody = _json(AccountFakeDataSource.trialAsset);

class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

void main() {
  late FakeHttpAdapter adapter;
  String? savedDevice;

  setUp(() => savedDevice = null);

  AccountRepositoryImpl repository(FakeResponse Function() answer) {
    adapter = FakeHttpAdapter((_) => answer());
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    return AccountRepositoryImpl(
      AccountRemoteDataSourceImpl(ApiClient(dio)),
      tokens: FakeTokenStorage(),
      savedDeviceId: () => savedDevice,
      saveDeviceId: (id) async => savedDevice = id,
      devicePlatform: 'android',
    );
  }

  Future<Result<AuthTokens>> send(
    FakeResponse Function() answer, {
    String code = 'PT-UYRK',
  }) => repository(answer).signInWithTrialCode(code: code, name: 'Sara');

  group('TrialSignInModel', () {
    test('sends the code as printed, whatever was typed', () {
      expect(TrialSignInModel.normalized(' pt-uy rk '), 'PT-UYRK');
      expect(
        TrialSignInModel.request(
          code: 'pt-uyrk',
          name: ' Sara ',
          deviceId: 'device-1',
          platform: 'android',
        ),
        {
          'code': 'PT-UYRK',
          'deviceId': 'device-1',
          'platform': 'android',
          'displayName': 'Sara',
        },
      );
    });

    test('its tokens are a trial account\'s', () {
      final tokens = TrialSignInModel.tokens(_trialBody, now: DateTime(2026));
      expect(tokens.kind, AccountKind.trial);
      expect(tokens.userId, '00000000-0000-0000-0000-000000000002');
    });
  });

  test(
    'POST /api/v1/auth/trial without a session, saving the device',
    () async {
      final result = await send(() => FakeResponse(200, body: _trialBody));

      final request = adapter.requests.single;
      expect(request.path, '/api/v1/auth/trial');
      expect(request.headers.containsKey('Authorization'), isFalse);
      expect((request.data! as Map)['code'], 'PT-UYRK');
      expect((result as Ok<AuthTokens>).value.kind, AccountKind.trial);
      expect(savedDevice, '00000000-0000-4000-8000-000000000000');
    },
  );

  test('the next sign-in sends the saved device id', () async {
    savedDevice = 'device-1';
    await send(() => FakeResponse(200, body: _trialBody));
    expect((adapter.requests.single.data! as Map)['deviceId'], 'device-1');
  });

  group('the server\'s refusals', () {
    Future<Failure> refusal(FakeResponse Function() answer) async =>
        ((await send(answer)) as Err).failure;

    test('no such code (the dev server\'s answer)', () async {
      final failure = await refusal(
        () => FakeResponse(
          400,
          body: _json('test/fixtures/api/auth_trial_code_invalid.json'),
        ),
      );
      expect(failure, isA<ValidationFailure>());
      expect(failure.code, ApiErrorCodes.trialCodeInvalid);
    });

    test('an empty code (the dev server\'s answer)', () async {
      final failure = await refusal(
        () => FakeResponse(
          400,
          body: _json('test/fixtures/api/auth_trial_validation_failed.json'),
        ),
      );
      expect(failure, isA<ValidationFailure>());
      expect(failure.code, ApiErrorCodes.validationFailed);
    });

    test('another phone\'s code, and one that is over', () async {
      final inUse = await refusal(
        () => const FakeResponse(
          409,
          body: {
            'statusCode': 409,
            'error': {'code': ApiErrorCodes.trialCodeInUse},
          },
        ),
      );
      expect(inUse, isA<ConflictFailure>());

      final expired = await refusal(
        () => const FakeResponse(
          422,
          body: {
            'statusCode': 422,
            'error': {'code': ApiErrorCodes.trialCodeExpired},
          },
        ),
      );
      expect(expired.code, ApiErrorCodes.trialCodeExpired);
    });
  });

  group('mock mode', () {
    final repo = AccountRepositoryImpl(
      AccountFakeDataSource(_DiskBundle(), latency: Duration.zero),
      tokens: FakeTokenStorage(),
      savedDeviceId: () => null,
      saveDeviceId: (_) async {},
      devicePlatform: null,
    );

    Future<Result<AuthTokens>> code(String code) =>
        repo.signInWithTrialCode(code: code, name: 'Learner');

    test('the example code signs in, typed in small letters too', () async {
      final tokens = (await code('pt-uyrk') as Ok<AuthTokens>).value;
      expect(tokens.kind, AccountKind.trial);
    });

    test('the other codes are refused as the server does', () async {
      expect(
        (await code(AccountFakeDataSource.usedTrialCode) as Err).failure,
        isA<ConflictFailure>(),
      );
      expect(
        (await code(AccountFakeDataSource.expiredTrialCode) as Err)
            .failure
            .code,
        ApiErrorCodes.trialCodeExpired,
      );
      expect(
        (await code('PT-NONE') as Err).failure.code,
        ApiErrorCodes.trialCodeInvalid,
      );
    });
  });
}
