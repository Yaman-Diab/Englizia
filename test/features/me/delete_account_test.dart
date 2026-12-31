import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/me/data/datasources/profile_remote_data_source.dart';
import 'package:englizia/features/me/data/models/account_deletion_model.dart';
import 'package:englizia/features/me/data/models/account_ways_model.dart';
import 'package:englizia/features/me/data/repositories/profile_repository_impl.dart';
import 'package:englizia/features/me/domain/entities/account_deletion.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/owner_proof/cubit/owner_proof_cubit.dart';
import 'package:englizia/features/me/presentation/settings/cubit/delete_account_cubit.dart';
import 'package:englizia/features/me/presentation/settings/pages/account_pages.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_accounts.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/fake_profile_repository.dart';
import '../../helpers/fake_settings_repository.dart';
import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

/// The server's envelope around an error, as its other answers have it.
Map<String, Object?> _refusal(int status, String code) => {
  'statusCode': status,
  'message': 'refused',
  'data': null,
  'error': {'code': code, 'details': null},
  'traceId': '00000000000000000000000000000000',
};

/// `AccountDeletionDto` as the backend's note B-38 writes it.
Map<String, Object?> _answer({String? deletesAt}) => {
  'statusCode': 200,
  'message': 'OK',
  'data': {
    'status': deletesAt == null ? 'deleted' : 'scheduled',
    'requestedAt': '2026-12-03T12:00:00.000Z',
    'deletesAt': deletesAt,
    'source': 'app',
    'channel': null,
  },
  'error': null,
  'traceId': '00000000000000000000000000000000',
};

Failure _failureOf(Result<Object?> result) => switch (result) {
  Err(:final failure) => failure,
  Ok() => fail('answered with no failure'),
};

const _wrongPassword = ValidationFailure(
  code: ApiErrorCodes.currentPasswordInvalid,
);

void main() {
  setUpAll(initLocalizationForTests);

  final today = DateTime(2026, 11, 5, 10);
  final scheduled = AccountDeletion(deletesAt: DateTime.utc(2026, 12, 10, 12));

  group('the contract', () {
    test('a guest is told apart by the account\'s type', () {
      final me = asJsonMap(ApiClient.unwrap(apiFixture('app_me_guest')));
      expect(AccountWaysModel.fromUser(me), const AccountWays(guest: true));
    });

    test('an account confirms with any way it signs in', () {
      final ways = AccountWaysModel.fromUser(const {
        'accountType': 'standard',
        'authMethods': ['password', 'google'],
      });
      expect(ways.guest, isFalse);
      expect(ways.password, isTrue);
      expect(ways.google, isTrue);
      expect(ways.apple, isFalse);
    });

    test('one way goes in the request, a guest\'s is empty', () {
      expect(AccountDeletionModel.request(const PasswordProof('secret')), {
        'password': 'secret',
      });
      expect(AccountDeletionModel.request(const GoogleProof('token')), {
        'google': {'idToken': 'token'},
      });
      expect(AccountDeletionModel.request(const NoProof()), isEmpty);
    });
  });

  group('POST /api/v1/app/me/deletion', () {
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

    test('a password account waits until the server\'s date', () async {
      await answer(
        () =>
            FakeResponse(200, body: _answer(deletesAt: '2026-12-10T12:00:00Z')),
      );

      final result = await repository.deleteAccount(
        const PasswordProof('secret'),
      );

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/app/me/deletion');
      expect(request.data, {'password': 'secret'});
      expect(result, Ok<AccountDeletion>(scheduled));
    });

    test('a guest sends nothing and is gone at once: the dev server\u2019s '
        'answer', () async {
      await answer(
        () => FakeResponse(200, body: apiFixture('app_me_deletion_guest')),
      );

      final result = await repository.deleteAccount(const NoProof());

      expect(adapter.requests.single.data, isEmpty);
      expect(result, const Ok<AccountDeletion>(AccountDeletion()));
    });

    test('a wrong password is a 400 with its own code', () async {
      await answer(
        () => FakeResponse(
          400,
          body: _refusal(400, 'auth.current_password_invalid'),
        ),
      );

      final result = await repository.deleteAccount(const PasswordProof('x'));

      final failure = _failureOf(result);
      expect(failure, isA<ValidationFailure>());
      expect(failure.code, ApiErrorCodes.currentPasswordInvalid);
    });

    test('a Google token too old, and a way that isn\'t the account\'s, '
        'are told apart', () async {
      await answer(
        () => FakeResponse(400, body: _refusal(400, 'account.reauth_invalid')),
      );
      final old = await repository.deleteAccount(const GoogleProof('old'));
      expect(_failureOf(old).code, ApiErrorCodes.reauthInvalid);
      expect(_failureOf(old).localizedMessage, 'error_reauth_invalid'.tr());

      await answer(
        () => FakeResponse(400, body: _refusal(400, 'account.reauth_required')),
      );
      final other = await repository.deleteAccount(const PasswordProof('x'));
      expect(_failureOf(other).code, ApiErrorCodes.reauthRequired);
      expect(_failureOf(other).localizedMessage, 'error_reauth_required'.tr());
    });

    test('too many tries wait as the server says', () async {
      await answer(
        () => FakeResponse(
          429,
          body: _refusal(429, 'auth.locked_out'),
          headers: const {
            'retry-after': ['120'],
          },
        ),
      );

      final result = await repository.deleteAccount(const PasswordProof('x'));

      final failure = _failureOf(result);
      expect(failure, isA<RateLimitFailure>());
      expect((failure as RateLimitFailure).retryAfter?.inSeconds, 120);
    });

    test('an account the app may not delete says so', () async {
      await answer(
        () => FakeResponse(
          403,
          body: _refusal(403, 'account.deletion_not_allowed'),
        ),
      );

      final result = await repository.deleteAccount(const PasswordProof('x'));

      expect(
        _failureOf(result).localizedMessage,
        'error_deletion_not_allowed'.tr(),
      );
    });

    test('the ways to confirm come from GET /api/v1/app/me', () async {
      await answer(() => FakeResponse(200, body: apiFixture('app_me_guest')));

      final result = await repository.getAccountWays();

      expect(adapter.requests.single.path, '/api/v1/app/me');
      expect(result, const Ok<AccountWays>(AccountWays(guest: true)));
    });
  });

  group('mock mode', () {
    ProfileFakeDataSource source() => ProfileFakeDataSource(
      rootBundle,
      now: () => today,
      latency: Duration.zero,
    );

    test('the mock\'s account confirms both ways', () async {
      final ways = AccountWaysModel.fromUser(await source().getPreferences());
      expect(ways.password, isTrue);
      expect(ways.google, isTrue);
    });

    test('a wrong password is refused as the server refuses it', () async {
      expect(
        () => source().deleteAccount(const {'password': 'no'}),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            ApiErrorCodes.currentPasswordInvalid,
          ),
        ),
      );
    });

    test('the right one waits; a guest\'s is gone', () async {
      final waits = AccountDeletionModel.fromJson(
        await source().deleteAccount(const {
          'password': ProfileFakeDataSource.mockPassword,
        }),
      );
      expect(waits.deletesAt, today.toUtc().add(const Duration(days: 7)));

      final gone = AccountDeletionModel.fromJson(
        await source().deleteAccount(const {}),
      );
      expect(gone.deletesAt, isNull);
    });
  });

  late FakeProfileRepository profiles;
  late FakeAccountRepository accounts;
  late FakeSettingsRepository settings;

  setUp(() {
    profiles = FakeProfileRepository(mockProfile(now: today))
      ..deletionResults = [Ok(scheduled)];
    accounts = FakeAccountRepository();
    settings = FakeSettingsRepository();
  });

  DeleteAccountCubit cubit({bool guest = false}) {
    final subject = DeleteAccountCubit(
      profiles,
      settings,
      isGuest: () => guest,
    );
    addTearDown(subject.close);
    return subject;
  }

  group('the cubit', () {
    test('a guest\'s ways are known with no request', () async {
      final subject = cubit(guest: true);
      expect(await subject.readWays(), isNull);
      expect(subject.state.ways, const AccountWays(guest: true));
      expect(profiles.waysReads, 0);
    });

    test('an account\'s are read once; a failed read is tried again', () async {
      profiles.waysFailure = const NetworkFailure();
      final subject = cubit();
      expect(await subject.readWays(), const NetworkFailure());
      expect(subject.state.ways, isNull);
      expect(subject.state.reading, isFalse);

      profiles.waysFailure = null;
      expect(await subject.readWays(), isNull);
      expect(await subject.readWays(), isNull);
      expect(subject.state.ways?.password, isTrue);
      expect(profiles.waysReads, 2);
    });

    test('two asks at once make one read', () async {
      final subject = cubit();
      await Future.wait([subject.readWays(), subject.readWays()]);
      expect(profiles.waysReads, 1);
    });

    test('nothing is sent with nothing to confirm with', () async {
      final subject = cubit();
      await subject.readWays();
      expect(await subject.delete(), isNull);
      expect(profiles.deletions, isEmpty);
    });

    test('the proof confirms, and the answer is kept', () async {
      final subject = cubit();
      await subject.readWays();
      expect(await subject.delete(const PasswordProof('secret')), isNull);
      expect(
        profiles.deletions.single,
        isA<PasswordProof>().having((p) => p.password, 'password', 'secret'),
      );
      expect(subject.state.deletion, scheduled);
      expect(subject.state.sending, isFalse);

      await subject.delete(const PasswordProof('secret'));
      expect(profiles.deletions, hasLength(1), reason: 'sent once');
    });

    test('a guest sends no proof', () async {
      profiles.deletionResults = const [Ok(AccountDeletion())];
      final subject = cubit(guest: true);
      await subject.readWays();
      expect(await subject.delete(), isNull);
      expect(profiles.deletions.single, isA<NoProof>());
      expect(subject.state.deletion, const AccountDeletion());
    });

    test('a way that isn\'t the account\'s: the ways are read again', () async {
      const refused = ValidationFailure(code: ApiErrorCodes.reauthRequired);
      profiles.deletionResults = const [Err(refused)];
      final subject = cubit();
      await subject.readWays();
      profiles.ways = const AccountWays(methods: {SignInMethod.google});

      expect(await subject.delete(const PasswordProof('secret')), refused);
      expect(profiles.waysReads, 2);
      expect(subject.state.ways?.password, isFalse);
      expect(subject.state.ways?.google, isTrue);
    });

    test('a wrong password keeps the ways and the page as they are', () async {
      profiles.deletionResults = const [Err(_wrongPassword)];
      final subject = cubit();
      await subject.readWays();
      expect(await subject.delete(const PasswordProof('x')), _wrongPassword);
      expect(subject.state.ways?.password, isTrue);
      expect(profiles.waysReads, 1);
    });
  });

  group('the page', () {
    late List<AccountDeletion> deleted;

    Future<DeleteAccountCubit> pump(
      WidgetTester tester, {
      bool guest = false,
      LayoutCase? layout,
      SignInWays signInWays = SignInWays.fallback,
    }) async {
      deleted = [];
      final subject = cubit(guest: guest);
      final proofs = OwnerProofCubit(
        accounts,
        FakeSettingsRepository()..ways = [Ok(signInWays)],
      );
      await proofs.start();
      await tester.pumpLocalized(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: subject),
            // The tree closes it as it goes, its code's clock with it.
            BlocProvider(create: (_) => proofs),
          ],
          child: DeleteAccountPage(
            onBack: () {},
            onDeleted: deleted.add,
            onTelegram: () async => false,
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        size: layout?.size ?? defaultViewport,
        themeMode: layout?.themeMode ?? ThemeMode.light,
      );
      await subject.readWays();
      await tester.pump();
      await tester.pump();
      return subject;
    }

    Future<void> toConfirm(WidgetTester tester) async {
      await tester.tap(find.text('settings_delete_continue'.tr()));
      await settle(tester);
    }

    testLayouts('both steps lay out without overflow', (tester, layout) async {
      profiles.ways = const AccountWays(
        methods: {SignInMethod.password, SignInMethod.google},
      );
      await pump(tester, layout: layout);
      expect(tester.takeException(), isNull);
      expect(find.text('settings_delete_wait'.tr()), findsOneWidget);

      await toConfirm(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('sign_in_or'.tr()), findsOneWidget);
    });

    testLayouts('a guest\'s warning lays out without overflow', (
      tester,
      layout,
    ) async {
      await pump(tester, guest: true, layout: layout);
      expect(tester.takeException(), isNull);
      expect(find.text('settings_delete_now'.tr()), findsOneWidget);
    });

    testLayouts('the wait with its days lays out without overflow', (
      tester,
      layout,
    ) async {
      final subject = await pump(tester, layout: layout);
      await subject.readDays();
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('the wait names its days once they are known (N-42)', (
      tester,
    ) async {
      final subject = await pump(tester);
      await subject.readDays();
      await tester.pump();
      await tester.pump();
      expect(find.text('settings_delete_wait_days'.plural(7)), findsOneWidget);

      settings.deletionDays = const Err(NetworkFailure());
      final other = cubit();
      await other.readDays();
      expect(other.state.days, isNull);
    });

    testWidgets('an account is told of the wait, not of an end at once', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('settings_delete_wait'.tr()), findsOneWidget);
      expect(find.text('settings_delete_now'.tr()), findsNothing);
      expect(find.text('settings_delete_progress'.tr()), findsOneWidget);
    });

    testWidgets('the password confirms, and the answer is handed on', (
      tester,
    ) async {
      await pump(tester);
      await toConfirm(tester);

      final delete = find.widgetWithText(
        FilledButton,
        'settings_delete_button'.tr(),
      );
      expect(tester.widget<FilledButton>(delete).onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'secret');
      await tester.pump();
      await tester.tap(delete);
      await settle(tester);

      expect(profiles.deletions.single, isA<PasswordProof>());
      expect(deleted, [scheduled]);
    });

    testWidgets('a wrong password is said under its field', (tester) async {
      profiles.deletionResults = const [Err(_wrongPassword)];
      await pump(tester);
      await toConfirm(tester);

      await tester.enterText(find.byType(TextField), 'x');
      await tester.pump();
      await tester.tap(find.text('settings_delete_button'.tr()));
      await settle(tester);

      expect(find.text('settings_password_wrong'.tr()), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(deleted, isEmpty);
    });

    testWidgets('a Google account confirms with Google, with no field', (
      tester,
    ) async {
      profiles.ways = const AccountWays(methods: {SignInMethod.google});
      await pump(tester);
      await toConfirm(tester);

      expect(find.byType(TextField), findsNothing);
      expect(find.text('settings_delete_reauth'.tr()), findsOneWidget);
      final delete = find.widgetWithText(
        FilledButton,
        'settings_delete_button'.tr(),
      );
      expect(tester.widget<FilledButton>(delete).onPressed, isNull);

      await tester.tap(
        find.text('settings_delete_with'.tr(args: ['settings_google'.tr()])),
      );
      await settle(tester);
      expect(accounts.freshTokens, 1);
      await tester.tap(delete);
      await settle(tester);

      expect(profiles.deletions.single, isA<GoogleProof>());
      expect(deleted, [scheduled]);
    });

    testWidgets('a token the server refuses is said, and Google asked again', (
      tester,
    ) async {
      profiles
        ..ways = const AccountWays(methods: {SignInMethod.google})
        ..deletionResults = const [
          Err(ValidationFailure(code: ApiErrorCodes.reauthInvalid)),
        ];
      await pump(tester);
      await toConfirm(tester);
      final google = find.text(
        'settings_delete_with'.tr(args: ['settings_google'.tr()]),
      );
      await tester.tap(google);
      await settle(tester);
      await tester.tap(find.text('settings_delete_button'.tr()));
      await tester.pump();
      await tester.pump();

      expect(find.text('error_reauth_invalid'.tr()), findsOneWidget);
      expect(deleted, isEmpty);
      await settle(tester);
      await tester.tap(google);
      await settle(tester);
      expect(accounts.freshTokens, 2);
    });

    testWidgets('an account made with a code deletes with a code', (
      tester,
    ) async {
      profiles.ways = const AccountWays(
        methods: {SignInMethod.emailCode},
        email: 'user@example.com',
      );
      await pump(tester, signInWays: const SignInWays(emailCode: true));
      await toConfirm(tester);

      expect(find.text('settings_delete_unavailable'.tr()), findsNothing);
      await tester.tap(find.text('owner_send_code'.tr()));
      await settle(tester);
      expect(accounts.confirmCodes, ['user@example.com']);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();
      await tester.tap(find.text('settings_delete_button'.tr()));
      await settle(tester);

      expect(
        profiles.deletions.single,
        isA<EmailCodeProof>().having((p) => p.code, 'code', '123456'),
      );
      expect(deleted, [scheduled]);
    });

    testWidgets('an account with Apple alone, which the app can\'t sign in '
        'to yet, is told so', (tester) async {
      profiles.ways = const AccountWays(methods: {SignInMethod.apple});
      await pump(tester);
      await toConfirm(tester);

      expect(find.text('settings_delete_unavailable'.tr()), findsOneWidget);
      final delete = find.widgetWithText(
        FilledButton,
        'settings_delete_button'.tr(),
      );
      expect(tester.widget<FilledButton>(delete).onPressed, isNull);
    });

    testWidgets('the ways not read: the warning stays and says why', (
      tester,
    ) async {
      profiles.waysFailure = const NetworkFailure();
      await pump(tester);
      await tester.tap(find.text('settings_delete_continue'.tr()));
      await tester.pump();
      await tester.pump();

      expect(find.text('error_network'.tr()), findsOneWidget);
      expect(find.text('settings_delete_will'.tr()), findsOneWidget);
    });

    testWidgets('a guest is told it is at once, and deletes from the warning', (
      tester,
    ) async {
      profiles.deletionResults = const [Ok(AccountDeletion())];
      await pump(tester, guest: true);

      expect(find.text('settings_delete_now'.tr()), findsOneWidget);
      expect(find.text('settings_delete_continue'.tr()), findsNothing);
      await tester.tap(find.text('settings_delete_button'.tr()));
      await settle(tester);

      expect(profiles.deletions.single, isA<NoProof>());
      expect(deleted, [const AccountDeletion()]);
    });
  });

  group('after the deletion', () {
    testLayouts('the date lays out without overflow', (tester, layout) async {
      await tester.pumpLocalized(
        AccountDeletedPage(deletesAt: scheduled.deletesAt, onStart: () {}),
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the day is the phone\'s, and signing in keeps the account', (
      tester,
    ) async {
      var started = 0;
      await tester.pumpLocalized(
        AccountDeletedPage(
          deletesAt: scheduled.deletesAt,
          onStart: () => started++,
        ),
      );

      final day = formatDay(scheduled.deletesAt!.toLocal(), 'ar');
      expect(
        find.text('settings_delete_scheduled'.tr(args: [day])),
        findsOneWidget,
      );
      expect(find.text('settings_delete_scheduled_hint'.tr()), findsOneWidget);
      await tester.tap(find.text('settings_delete_start'.tr()));
      expect(started, 1);
    });

    testWidgets('a guest\'s is gone, with no date', (tester) async {
      await tester.pumpLocalized(AccountDeletedPage(onStart: () {}));

      expect(find.text('settings_delete_done'.tr()), findsOneWidget);
      expect(find.text('settings_delete_scheduled_hint'.tr()), findsNothing);
    });
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}
