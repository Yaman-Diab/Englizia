import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/account_button.dart';
import 'package:englizia/core/design_system/widgets/app_text_field.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_sender.dart';
import 'package:englizia/features/account/presentation/sign_in/cubit/sign_in_cubit.dart';
import 'package:englizia/features/account/presentation/sign_in/pages/sign_in_page.dart';
import 'package:englizia/features/account/presentation/sign_up/cubit/sign_up_cubit.dart';
import 'package:englizia/features/account/presentation/sign_up/pages/sign_up_page.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/save_progress/cubit/save_progress_cubit.dart';
import 'package:englizia/features/onboarding/presentation/save_progress/pages/save_progress_page.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_accounts.dart';
import '../../../helpers/fake_settings_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

/// The ways with the code by email on beside the password.
const _both = SignInWays(emailCode: true);

/// The code alone: the panel turned the password off.
const _codeOnly = SignInWays(password: false, emailCode: true);

final _now = DateTime.utc(2026, 12, 15, 10);

final _sent = EmailCodeSent(
  resendAt: _now.add(const Duration(minutes: 1)),
  expiresAt: _now.add(const Duration(minutes: 15)),
);

const _answers = OnboardingPath(
  audience: TrackAudience.self,
  trackId: 'trk_general',
);

/// Lets the entrances and folds end; the guide's own loop never does.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(AppMotion.slow * 2);
}

FakeSettingsRepository _settings(List<SignInWays> ways) =>
    FakeSettingsRepository()..ways = [for (final way in ways) Ok(way)];

void main() {
  setUpAll(initLocalizationForTests);

  group('SignInCubit by a code', () {
    Future<SignInCubit> started(
      FakeAccountRepository accounts, {
      FakeSettingsRepository? settings,
      bool preferPassword = false,
    }) async {
      final cubit = SignInCubit(
        accounts,
        settings ?? _settings([_both]),
        preferPassword: preferPassword,
        now: () => _now,
      );
      addTearDown(cubit.close);
      await cubit.start();
      return cubit;
    }

    test('with the code on, the email takes a code first', () async {
      final cubit = await started(FakeAccountRepository());

      expect(cubit.state.byCode, isTrue);
      expect(cubit.state.canUsePassword, isTrue);
      cubit.emailChanged('user@example.com');
      expect(cubit.state.canSubmit, isTrue, reason: 'no password needed');
    });

    test('a password just set starts with the password', () async {
      final cubit = await started(
        FakeAccountRepository(),
        preferPassword: true,
      );

      expect(cubit.state.byCode, isFalse);
      cubit.useCode(true);
      expect(cubit.state.byCode, isTrue);
    });

    test('the code alone has no password to go to', () async {
      final cubit = await started(
        FakeAccountRepository(),
        settings: _settings([_codeOnly]),
        preferPassword: true,
      );

      expect(cubit.state.byCode, isTrue);
      cubit.useCode(false);
      expect(cubit.state.byCode, isTrue);
    });

    test('ways that can’t be read are the ones the app had', () async {
      final cubit = await started(
        FakeAccountRepository(),
        settings: FakeSettingsRepository()
          ..ways = const [Err(NetworkFailure())],
      );

      expect(cubit.state.ways, SignInWays.fallback);
      expect(cubit.state.byCode, isFalse);
      cubit.useCode(true);
      expect(cubit.state.byCode, isFalse);
    });

    test('an address that isn’t one is said without asking', () async {
      final accounts = FakeAccountRepository();
      final cubit = await started(accounts);
      cubit.emailChanged('user@');
      await cubit.submit();

      expect(cubit.state.emailProblem, EmailRefusal.invalid);
      expect(accounts.codeSends, isEmpty);
      cubit.emailChanged('user@example.com');
      expect(cubit.state.emailProblem, isNull);
    });

    test('a code sent opens «أدخل الرمز», each time it is sent', () async {
      final accounts = FakeAccountRepository()..codeSendResults = [Ok(_sent)];
      final cubit = await started(accounts);
      cubit.emailChanged(' user@example.com ');
      await cubit.submit();
      await cubit.submit();

      expect(accounts.codeSends, [
        ('user@example.com', false),
        ('user@example.com', false),
      ]);
      expect(cubit.state.codeSent, _sent);
      expect(cubit.state.codeOpens, 2);
    });

    test('asked again too soon opens it with the code sent before', () async {
      final accounts = FakeAccountRepository()
        ..codeSendResults = [
          Ok(_sent),
          const Err(
            RateLimitFailure(
              code: ApiErrorCodes.resendTooSoon,
              retryAfter: Duration(seconds: 30),
            ),
          ),
        ];
      final cubit = await started(accounts);
      cubit.emailChanged('user@example.com');
      await cubit.submit();
      await cubit.submit();

      expect(cubit.state.codeOpens, 2);
      expect(
        cubit.state.codeSent,
        EmailCodeSent(
          resendAt: _now.add(const Duration(seconds: 30)),
          expiresAt: _sent.expiresAt,
        ),
      );
    });

    test('the email’s refusals are said under it', () async {
      for (final (failure, refusal) in [
        (
          const RateLimitFailure(code: ApiErrorCodes.codeDailyLimit),
          EmailRefusal.dailyLimit,
        ),
        (
          const ValidationFailure(code: ApiErrorCodes.emailDomainInvalid),
          EmailRefusal.unreachable,
        ),
        (
          const ValidationFailure(
            code: ApiErrorCodes.validationFailed,
            fieldCodes: {
              'email': ['email'],
            },
          ),
          EmailRefusal.invalid,
        ),
      ]) {
        final accounts = FakeAccountRepository()
          ..codeSendResults = [Err(failure)];
        final cubit = await started(accounts);
        cubit.emailChanged('user@example.com');
        await cubit.submit();

        expect(cubit.state.emailProblem, refusal);
        expect(cubit.state.failure, isNull);
        expect(cubit.state.codeOpens, 0);
      }
    });

    test('a way turned off since reads the ways again', () async {
      final settings = _settings([_both, SignInWays.fallback]);
      final accounts = FakeAccountRepository()
        ..codeSendResults = const [
          Err(ValidationFailure(code: ApiErrorCodes.signInMethodOff)),
        ];
      final cubit = await started(accounts, settings: settings);
      cubit.emailChanged('user@example.com');
      await cubit.submit();
      await pumpEventQueue();

      expect(
        cubit.state.failure,
        const ValidationFailure(code: ApiErrorCodes.signInMethodOff),
      );
      expect(settings.waysReads, [false, true]);
      expect(cubit.state.byCode, isFalse, reason: 'the password is left');
    });
  });

  group('SignInPage by a code', () {
    late List<(String, EmailCodeSent)> opened;
    late int telegrams;
    setUp(() {
      opened = [];
      telegrams = 0;
    });

    Future<SignInCubit> pumpPage(
      WidgetTester tester, {
      SignInWays ways = _both,
      FakeAccountRepository? accounts,
      LayoutCase? layout,
    }) async {
      final cubit = SignInCubit(
        accounts ?? (FakeAccountRepository()..codeSendResults = [Ok(_sent)]),
        _settings([ways]),
        now: () => _now,
      );
      addTearDown(cubit.close);
      await cubit.start();
      await tester.pumpLocalized(
        BlocProvider.value(
          value: cubit,
          child: SignInPage(
            onSignedIn: (_, _, _) {},
            onCodeSent: (email, sent) => opened.add((email, sent)),
            onApple: () {},
            onTelegram: () => telegrams++,
            onForgotPassword: (_) {},
            onCreateAccount: () {},
            onBack: () {},
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        themeMode: layout?.themeMode ?? ThemeMode.light,
        size: layout?.size ?? defaultViewport,
      );
      await _settle(tester);
      return cubit;
    }

    testLayouts('lays out without overflow', (tester, layout) async {
      await pumpPage(tester, layout: layout);

      expect(tester.takeException(), isNull);
    });

    testWidgets('the email alone sends a code, which opens «أدخل الرمز»', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(find.byType(AppTextField), findsOneWidget);
      expect(find.text('نسيت كلمة المرور؟'), findsNothing);
      await tester.enterText(find.byType(TextField), 'user@example.com');
      await tester.pump();
      await tester.tap(find.text('أرسل الرمز'));
      await _settle(tester);

      expect(opened, [('user@example.com', _sent)]);
    });

    testWidgets('«ادخل بكلمة المرور» brings the password back, and the link '
        'returns to the code', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.text('ادخل بكلمة المرور'));
      await _settle(tester);

      expect(find.byType(AppTextField), findsNWidgets(2));
      expect(find.text('نسيت كلمة المرور؟'), findsOneWidget);
      expect(find.text('تسجيل الدخول'), findsOneWidget);

      await tester.tap(find.text('ادخل برمز إلى بريدك'));
      await _settle(tester);
      expect(find.byType(AppTextField), findsOneWidget);
    });

    testWidgets('the code alone has no link to a password', (tester) async {
      await pumpPage(tester, ways: _codeOnly);

      expect(find.text('ادخل بكلمة المرور'), findsNothing);
    });

    testWidgets('the password alone has no link to a code', (tester) async {
      await pumpPage(tester, ways: SignInWays.fallback);

      expect(find.byType(AppTextField), findsNWidgets(2));
      expect(find.text('ادخل برمز إلى بريدك'), findsNothing);
    });

    testWidgets('a way the panel turned off isn’t offered', (tester) async {
      await pumpPage(
        tester,
        ways: const SignInWays(emailCode: true, google: false),
      );

      expect(find.byType(AccountButton), findsNothing);
      expect(find.text('أو'), findsNothing);
    });

    testWidgets('Telegram, where it is on, opens its screens', (tester) async {
      await pumpPage(tester, ways: SignInWays.fallback);
      expect(find.text('المتابعة باستخدام تلغرام'), findsNothing);

      await pumpPage(tester, ways: const SignInWays(telegram: true));
      await tester.tap(find.text('المتابعة باستخدام تلغرام'));
      expect(telegrams, 1);
    });

    testWidgets('today’s codes used is said under the email', (tester) async {
      await pumpPage(
        tester,
        accounts: FakeAccountRepository()
          ..codeSendResults = const [
            Err(RateLimitFailure(code: ApiErrorCodes.codeDailyLimit)),
          ],
      );
      await tester.enterText(find.byType(TextField), 'user@example.com');
      await tester.pump();
      await tester.tap(find.text('أرسل الرمز'));
      await _settle(tester);

      expect(find.text('طلبت رموزًا كثيرة اليوم، جرّب غدًا'), findsOneWidget);
      expect(opened, isEmpty);
    });
  });

  group('SignUp by a code', () {
    Future<SignUpCubit> started(
      FakeAccountRepository accounts, {
      SignInWays ways = _both,
    }) async {
      final cubit = SignUpCubit(accounts, _settings([ways]), answers: _answers);
      addTearDown(cubit.close);
      await cubit.start();
      return cubit;
    }

    test('the name and email send a code; no password is asked', () async {
      final accounts = FakeAccountRepository()..codeSendResults = [Ok(_sent)];
      final cubit = await started(accounts);
      expect(cubit.state.fields, [SignUpField.name, SignUpField.email]);

      cubit
        ..changed(SignUpField.name, 'Learner')
        ..changed(SignUpField.email, 'user@example.com');
      expect(cubit.state.canSubmit, isTrue);
      await cubit.submit();

      expect(accounts.codeSends, [('user@example.com', false)]);
      expect(accounts.accountAnswers, isEmpty, reason: 'no account yet');
      expect(cubit.state.codeSent, _sent);
      expect(cubit.state.codeOpens, 1);
    });

    test('with the code off, the password’s form', () async {
      final cubit = await started(
        FakeAccountRepository(),
        ways: SignInWays.fallback,
      );

      expect(cubit.state.fields, SignUpField.values);
    });

    test('a refused email is said under it and shakes it', () async {
      final accounts = FakeAccountRepository()
        ..codeSendResults = const [
          Err(ValidationFailure(code: ApiErrorCodes.emailDomainInvalid)),
        ];
      final cubit = await started(accounts);
      cubit
        ..changed(SignUpField.name, 'Learner')
        ..changed(SignUpField.email, 'user@example.com');
      await cubit.submit();

      expect(cubit.state.emailRefusal, EmailRefusal.unreachable);
      expect(cubit.state.showsError(SignUpField.email), isTrue);
      expect(cubit.state.shakes[SignUpField.email], 1);

      cubit.changed(SignUpField.email, 'user@example.org');
      expect(cubit.state.emailRefusal, isNull);
    });
  });

  group('SignUpPage by a code', () {
    late List<(String, String, EmailCodeSent)> opened;
    setUp(() => opened = []);

    Future<void> pumpPage(WidgetTester tester, {LayoutCase? layout}) async {
      final cubit = SignUpCubit(
        FakeAccountRepository()..codeSendResults = [Ok(_sent)],
        _settings([_both]),
      );
      addTearDown(cubit.close);
      await cubit.start();
      await tester.pumpLocalized(
        BlocProvider.value(
          value: cubit,
          child: SignUpPage(
            onCreated: (_, _) {},
            onCodeSent: (email, name, sent) => opened.add((email, name, sent)),
            onSignIn: (_) {},
            onBack: () {},
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        themeMode: layout?.themeMode ?? ThemeMode.light,
        size: layout?.size ?? defaultViewport,
      );
      await _settle(tester);
    }

    testLayouts('lays out without overflow', (tester, layout) async {
      await pumpPage(tester, layout: layout);

      expect(tester.takeException(), isNull);
    });

    testWidgets('no password field; the code opens with the name', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(find.byType(AppTextField), findsNWidgets(2));
      await tester.enterText(find.byType(TextField).first, 'Learner');
      await tester.enterText(find.byType(TextField).last, 'user@example.com');
      await tester.pump();
      await tester.tap(find.text('أرسل الرمز'));
      await _settle(tester);

      expect(opened, [('user@example.com', 'Learner', _sent)]);
    });
  });

  group('SaveProgressPage by the ways', () {
    late List<AccountProvider> created;
    setUp(() => created = []);

    Future<void> pumpPage(WidgetTester tester, SignInWays ways) async {
      final connectivity = FakeConnectivityService();
      addTearDown(connectivity.dispose);
      final cubit = SaveProgressCubit(
        FakeAccountRepository(),
        connectivity,
        _settings([ways]),
      );
      addTearDown(cubit.close);
      await cubit.start();
      await tester.pumpLocalized(
        BlocProvider.value(
          value: cubit,
          child: SaveProgressPage(
            path: _answers,
            onCreateAccount: created.add,
            onTerms: () {},
            onPrivacy: () {},
            onGuestCreated: (_) {},
            onGoogleSession: (_) {},
            onBack: () {},
          ),
        ),
      );
      await _settle(tester);
    }

    testWidgets('every way on: Google, the email and «لاحقًا»', (tester) async {
      await pumpPage(tester, _both);

      expect(find.text('المتابعة باستخدام Google'), findsOneWidget);
      expect(find.text('المتابعة بالبريد الإلكتروني'), findsOneWidget);
      expect(find.text('لاحقًا'), findsOneWidget);
    });

    testWidgets('a way turned off isn’t offered', (tester) async {
      await pumpPage(
        tester,
        const SignInWays(password: false, google: false, guest: false),
      );

      expect(find.text('المتابعة باستخدام Google'), findsNothing);
      expect(find.text('المتابعة بالبريد الإلكتروني'), findsNothing);
      expect(find.text('لاحقًا'), findsNothing);
    });

    testWidgets('the code alone still offers the email', (tester) async {
      await pumpPage(tester, _codeOnly);

      expect(find.text('المتابعة بالبريد الإلكتروني'), findsOneWidget);
      expect(find.text('المتابعة باستخدام تلغرام'), findsNothing);
    });

    testWidgets('Telegram, where it is on, opens its screens', (tester) async {
      await pumpPage(tester, const SignInWays(telegram: true));
      await tester.tap(find.text('المتابعة باستخدام تلغرام'));

      expect(created, [AccountProvider.telegram]);
    });
  });
}
