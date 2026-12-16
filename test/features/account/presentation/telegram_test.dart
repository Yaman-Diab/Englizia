import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/account/presentation/telegram/cubit/telegram_cubit.dart';
import 'package:englizia/features/account/presentation/telegram/pages/telegram_page.dart';
import 'package:englizia/features/account/presentation/telegram/telegram_args.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/foundation.dart' show Unicode;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_accounts.dart';
import '../../../helpers/pump_app.dart';

final _start = DateTime.utc(2026, 12, 15, 10);

final _request = TelegramRequest(
  code: 'EZ-7KQ4MX',
  link: Uri.parse('https://t.me/example_bot?start=EZ-7KQ4MX'),
  expiresAt: _start.add(const Duration(minutes: 10)),
  checkEvery: const Duration(seconds: 3),
);

const _answers = OnboardingPath(
  audience: TrackAudience.self,
  trackId: 'trk_general',
);

const _waiting = Ok(TelegramCheck(TelegramStatus.waiting));
const _verified = Ok(
  TelegramCheck(TelegramStatus.verified, session: googleSession),
);

/// Lets the entrances and folds end; the guide's own loop never does.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(AppMotion.slow * 2);
}

void main() {
  setUpAll(initLocalizationForTests);

  late DateTime clock;
  setUp(() => clock = _start);

  FakeAccountRepository accountsWith(List<Result<TelegramCheck>> checks) =>
      FakeAccountRepository()
        ..telegramStartResults = [Ok(_request)]
        ..telegramCheckResults = checks;

  TelegramCubit cubitWith(FakeAccountRepository accounts) {
    final cubit = TelegramCubit(
      accounts,
      const TelegramArgs(answers: _answers),
      now: () => clock,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  group('TelegramState', () {
    TelegramState typed(String code, String number) =>
        TelegramState(now: _start, countryCode: code, number: number);

    test('the number goes in the international form', () {
      expect(typed('+963', '0933 123 456').phone, '+963933123456');
      expect(typed('963', '933123456').phone, '+963933123456');
      expect(typed('+963', '0933 123 456').phoneValid, isTrue);
    });

    test('too short, too long or no code isn’t a number', () {
      expect(typed('+963', '93').phoneValid, isFalse);
      expect(typed('+963', '9331234567890123').phoneValid, isFalse);
      expect(typed('+', '933123456').phoneValid, isFalse);
      expect(typed('+0', '933123456').phoneValid, isFalse);
      expect(typed('+9631', '933123456').phoneValid, isFalse);
      expect(typed('+', '933123456').canStart, isFalse);
    });
  });

  group('TelegramCubit', () {
    test('the number begins a request and opens the bot', () async {
      final accounts = accountsWith(const [_waiting]);
      final cubit = cubitWith(accounts)..numberChanged('0933 123 456');
      await cubit.start();

      expect(accounts.telegramStarts, [('+963933123456', false)]);
      expect(cubit.state.step, TelegramStep.waiting);
      expect(cubit.state.request, _request);
      expect(cubit.state.opens, 1);
      expect(cubit.state.timeLeft, const Duration(minutes: 10));
    });

    test('a number in the wrong form is said without asking', () async {
      final accounts = accountsWith(const [_waiting]);
      final cubit = cubitWith(accounts)..numberChanged('93');
      await cubit.start();

      expect(cubit.state.phoneProblem, TelegramPhoneProblem.invalid);
      expect(accounts.telegramStarts, isEmpty);
      cubit.numberChanged('933123456');
      expect(cubit.state.phoneProblem, isNull);
    });

    test('the server’s refusals are said under the number', () async {
      for (final (failure, problem) in [
        (
          const RateLimitFailure(code: ApiErrorCodes.telegramDailyLimit),
          TelegramPhoneProblem.dailyLimit,
        ),
        (
          const ValidationFailure(
            code: ApiErrorCodes.validationFailed,
            fieldCodes: {
              'phone': ['phone_format'],
            },
          ),
          TelegramPhoneProblem.invalid,
        ),
      ]) {
        final accounts = FakeAccountRepository()
          ..telegramStartResults = [Err(failure)];
        final cubit = cubitWith(accounts)..numberChanged('933123456');
        await cubit.start();

        expect(cubit.state.phoneProblem, problem);
        expect(cubit.state.step, TelegramStep.phone);
        expect(cubit.state.opens, 0);
      }
    });

    test('shared: the session is handed on, with the answers', () async {
      final accounts = accountsWith(const [_waiting, _verified]);
      final cubit = cubitWith(accounts)..numberChanged('933123456');
      await cubit.start();
      await cubit.check();
      expect(cubit.state.session, isNull);
      await cubit.check();

      expect(accounts.telegramChecks, [_answers, _answers]);
      expect(cubit.state.session, googleSession);
      expect(cubit.state.busy, isTrue);
    });

    for (final aim in [TelegramAim.link, TelegramAim.confirm]) {
      test('to ${aim.name}, the number shared ends proved, with no session; '
          'the request says what it is for', () async {
        final accounts = accountsWith(const [
          _waiting,
          Ok(TelegramCheck(TelegramStatus.verified)),
        ]);
        final cubit = TelegramCubit(
          accounts,
          TelegramArgs(aim: aim),
          now: () => clock,
        )..numberChanged('933123456');
        addTearDown(cubit.close);
        await cubit.start();
        await cubit.check();
        expect(cubit.state.proved, isFalse);
        await cubit.check();

        expect(accounts.telegramAims, [aim]);
        expect(cubit.state.proved, isTrue);
        expect(cubit.state.session, isNull);
        expect(cubit.state.busy, isTrue);
      });
    }

    test(
      'signing in, a shared number with no session proves nothing',
      () async {
        final cubit = cubitWith(
          accountsWith(const [Ok(TelegramCheck(TelegramStatus.verified))]),
        )..numberChanged('933123456');
        await cubit.start();
        await cubit.check();

        expect(cubit.state.proved, isFalse);
        expect(cubit.state.session, isNull);
      },
    );

    test('another number shared, then the number again', () async {
      final accounts = accountsWith(const [
        Ok(TelegramCheck(TelegramStatus.mismatch)),
      ]);
      final cubit = cubitWith(accounts)..numberChanged('933123456');
      await cubit.start();
      await cubit.check();
      expect(cubit.state.step, TelegramStep.mismatch);

      cubit.startOver();
      expect(cubit.state.step, TelegramStep.phone);
      expect(cubit.state.number, '933123456', reason: 'kept for editing');
      expect(cubit.state.request, isNull);
    });

    test('an ended request, by the server or its own time', () async {
      for (final check in const [
        Ok(TelegramCheck(TelegramStatus.expired)),
        Err<TelegramCheck>(
          ValidationFailure(code: ApiErrorCodes.telegramSecretInvalid),
        ),
      ]) {
        final cubit = cubitWith(accountsWith([check]))
          ..numberChanged('933123456');
        await cubit.start();
        await cubit.check();
        expect(cubit.state.step, TelegramStep.expired);
      }
    });

    test('«حاول مرة أخرى» begins a new request for the same number', () async {
      final accounts = accountsWith(const [
        Ok(TelegramCheck(TelegramStatus.expired)),
      ]);
      final cubit = cubitWith(accounts)..numberChanged('933123456');
      await cubit.start();
      await cubit.check();
      await cubit.tryAgain();

      expect(accounts.telegramStarts, hasLength(2));
      expect(cubit.state.step, TelegramStep.waiting);
      expect(cubit.state.opens, 2);
    });

    test('a failure while asking waits for the next ask', () async {
      final accounts = accountsWith(const [Err(NetworkFailure()), _verified]);
      final cubit = cubitWith(accounts)..numberChanged('933123456');
      await cubit.start();
      await cubit.check();

      expect(cubit.state.step, TelegramStep.waiting);
      expect(cubit.state.failure, isNull);
      await cubit.check();
      expect(cubit.state.session, googleSession);
    });

    test('a guest’s account refused for a number with one offers to '
        'sign in to it', () async {
      final accounts = accountsWith(const [
        Err(ConflictFailure(code: ApiErrorCodes.externalLoginConflict)),
        _verified,
      ]);
      final cubit = cubitWith(accounts)..numberChanged('933123456');
      await cubit.start();
      await cubit.check();
      expect(cubit.state.hasAccount, isTrue);
      expect(cubit.state.step, TelegramStep.phone);

      await cubit.signInInstead();
      expect(accounts.telegramStarts.last, ('+963933123456', true));
      expect(cubit.state.step, TelegramStep.waiting);
    });

    testWidgets('asks every few seconds, and the end of the request stops '
        'asking', (tester) async {
      final accounts = accountsWith(const [_waiting]);
      final cubit = TelegramCubit(
        accounts,
        const TelegramArgs(),
        now: () => clock,
      )..numberChanged('933123456');
      await cubit.start();

      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      expect(accounts.telegramChecks, hasLength(2));

      clock = _request.expiresAt;
      await tester.pump(const Duration(seconds: 1));
      expect(cubit.state.step, TelegramStep.expired);
      await tester.pump(const Duration(seconds: 6));
      expect(accounts.telegramChecks, hasLength(2));
      await cubit.close();
    });
  });

  group('TelegramPage', () {
    late List<SocialSession> signedIn;
    late List<Uri> opened;
    late int backs;
    late int proved;
    late TelegramCubit page;

    setUp(() {
      signedIn = [];
      opened = [];
      backs = 0;
      proved = 0;
    });

    Future<void> pumpPage(
      WidgetTester tester, {
      FakeAccountRepository? accounts,
      LayoutCase? layout,
      TelegramArgs args = const TelegramArgs(),
    }) async {
      page = TelegramCubit(
        accounts ?? accountsWith(const [_waiting]),
        args,
        now: () => clock,
      );
      await tester.pumpLocalized(
        BlocProvider.value(
          value: page,
          child: TelegramPage(
            onSignedIn: signedIn.add,
            onProved: () => proved++,
            onOpenBot: opened.add,
            onBack: () => backs++,
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        themeMode: layout?.themeMode ?? ThemeMode.light,
        size: layout?.size ?? defaultViewport,
      );
      await _settle(tester);
    }

    Future<void> openBot(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField).last, '0933123456');
      await tester.pump();
      await tester.tap(find.text('افتح تلغرام'));
      await _settle(tester);
    }

    testLayouts('the number lays out without overflow', (tester, layout) async {
      await pumpPage(tester, layout: layout);

      expect(find.byType(TextField), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await page.close();
    });

    testLayouts('the wait lays out without overflow', (tester, layout) async {
      await pumpPage(tester, layout: layout);
      await tester.enterText(find.byType(TextField).last, '0933123456');
      await tester.pump();
      await page.start();
      await _settle(tester);

      expect(find.textContaining('EZ-7KQ4MX'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await page.close();
    });

    testWidgets('the code comes first, left to right, with +963', (
      tester,
    ) async {
      await pumpPage(tester);

      final fields = tester.widgetList<TextField>(find.byType(TextField));
      expect(fields.first.controller!.text, '+963');
      expect(
        tester.getCenter(find.byType(TextField).first).dx,
        lessThan(tester.getCenter(find.byType(TextField).last).dx),
      );
      await page.close();
    });

    testWidgets('«افتح تلغرام» opens the bot, then waits for it', (
      tester,
    ) async {
      await pumpPage(tester);
      await openBot(tester);

      expect(opened, [_request.link]);
      expect(find.text('بانتظار تلغرام'), findsOneWidget);
      expect(
        find.text('يبقى ${Unicode.LRI}10:00${Unicode.PDI}'),
        findsOneWidget,
      );

      await tester.tap(find.text('افتح تلغرام مرة أخرى'));
      expect(opened, [_request.link, _request.link]);
      await page.close();
    });

    testWidgets('back from the wait returns to the number', (tester) async {
      await pumpPage(tester);
      await openBot(tester);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await _settle(tester);

      expect(find.text('رقم هاتفك'), findsOneWidget);
      expect(backs, 0);
      await page.close();
    });

    testWidgets('another number shared says so, and starts over', (
      tester,
    ) async {
      await pumpPage(
        tester,
        accounts: accountsWith(const [
          Ok(TelegramCheck(TelegramStatus.mismatch)),
        ]),
      );
      await openBot(tester);
      await page.check();
      await _settle(tester);

      expect(find.text('الرقم مختلف'), findsOneWidget);
      await tester.tap(find.text('ابدأ من جديد'));
      await _settle(tester);
      expect(find.text('رقم هاتفك'), findsOneWidget);
      await page.close();
    });

    testWidgets('shared: the session is handed on', (tester) async {
      await pumpPage(tester, accounts: accountsWith(const [_verified]));
      await openBot(tester);
      await page.check();
      await tester.pump();

      expect(signedIn, [googleSession]);
      await page.close();
    });

    testWidgets('to confirm, the number shared hands back, once', (
      tester,
    ) async {
      await pumpPage(
        tester,
        accounts: accountsWith(const [
          Ok(TelegramCheck(TelegramStatus.verified)),
        ]),
        args: const TelegramArgs(aim: TelegramAim.confirm),
      );
      await openBot(tester);
      await page.check();
      await page.check();
      await tester.pump();

      expect(proved, 1);
      expect(signedIn, isEmpty);
      await page.close();
    });

    testWidgets('the number’s tries of the day are said under it', (
      tester,
    ) async {
      await pumpPage(
        tester,
        accounts: FakeAccountRepository()
          ..telegramStartResults = const [
            Err(RateLimitFailure(code: ApiErrorCodes.telegramDailyLimit)),
          ],
      );
      await openBot(tester);

      expect(
        find.text('جرّبت كثيرًا اليوم بهذا الرقم، جرّب غدًا'),
        findsOneWidget,
      );
      expect(opened, isEmpty);
      await page.close();
    });
  });
}
