import 'dart:async';

import 'package:englizia/core/design_system/widgets/code_boxes.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/account/domain/entities/social_session.dart';
import 'package:englizia/features/account/presentation/email_code/cubit/email_code_cubit.dart';
import 'package:englizia/features/account/presentation/email_code/email_code_args.dart';
import 'package:englizia/features/account/presentation/email_code/pages/email_code_page.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/foundation.dart' show Unicode;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_accounts.dart';
import '../../../helpers/pump_app.dart';

final _start = DateTime.utc(2026, 12, 15, 10);

EmailCodeSent _sentAt(DateTime now) => EmailCodeSent(
  resendAt: now.add(const Duration(minutes: 1)),
  expiresAt: now.add(const Duration(minutes: 15)),
);

const _answers = OnboardingPath(
  audience: TrackAudience.self,
  trackId: 'trk_general',
);

const _wrong = Err<SocialSession>(
  ValidationFailure(code: ApiErrorCodes.emailCodeInvalid),
);

void main() {
  setUpAll(initLocalizationForTests);

  late DateTime clock;
  setUp(() => clock = _start);

  EmailCodeCubit cubitWith(
    FakeAccountRepository accounts, {
    String? name,
    OnboardingPath? answers,
  }) {
    final cubit = EmailCodeCubit(
      accounts,
      EmailCodeArgs(
        email: 'user@example.com',
        sent: _sentAt(_start),
        name: name,
        answers: answers,
      ),
      now: () => clock,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  group('EmailCodeCubit', () {
    test(
      'the sixth digit checks the code, with the name and answers',
      () async {
        final accounts = FakeAccountRepository();
        final cubit = cubitWith(accounts, name: 'Learner', answers: _answers)
          ..codeChanged('12345');
        expect(accounts.codeSignIns, isEmpty);

        cubit.codeChanged('123456');
        await pumpEventQueue();

        expect(accounts.codeSignIns, [
          ('user@example.com', '123456', 'Learner', _answers),
        ]);
        expect(cubit.state.session, googleSession);
        expect(cubit.state.busy, isTrue, reason: 'nothing more is sent');
      },
    );

    test('a wrong code clears the boxes and shakes them; editing clears '
        'the line', () async {
      final accounts = FakeAccountRepository()..codeResults = [_wrong];
      final cubit = cubitWith(accounts)..codeChanged('000000');
      await pumpEventQueue();

      expect(cubit.state.problem, EmailCodeProblem.wrong);
      expect(cubit.state.code, '');
      expect(cubit.state.shakes, 1);

      cubit.codeChanged('1');
      expect(cubit.state.problem, isNull);
    });

    test('the fifth wrong code has ended it: no more checks', () async {
      final accounts = FakeAccountRepository()..codeResults = [_wrong];
      final cubit = cubitWith(accounts);
      for (var i = 0; i < EmailCodeCubit.tries; i++) {
        cubit.codeChanged('00000$i');
        await pumpEventQueue();
      }

      expect(cubit.state.problem, EmailCodeProblem.expired);
      expect(cubit.state.expired, isTrue);
      cubit.codeChanged('123456');
      await pumpEventQueue();
      expect(accounts.codeSignIns, hasLength(EmailCodeCubit.tries));
    });

    test('a code past its time has ended', () async {
      final cubit = cubitWith(FakeAccountRepository());
      clock = _start.add(const Duration(minutes: 15));
      cubit.codeChanged('12345');
      // The clock in the state ticks each second.
      await Future<void>.delayed(const Duration(milliseconds: 1100));

      expect(cubit.state.expired, isTrue);
      expect(cubit.state.canCheck(EmailCodeCubit.length), isFalse);
    });

    test(
      'another code waits for the server’s time, then starts over',
      () async {
        final accounts = FakeAccountRepository()
          ..codeResults = [_wrong]
          ..codeSendResults = [
            Ok(_sentAt(_start.add(const Duration(minutes: 2)))),
          ];
        final cubit = cubitWith(accounts)..codeChanged('000000');
        await pumpEventQueue();
        expect(cubit.state.canResend, isFalse);
        expect(cubit.state.resendLeft, const Duration(minutes: 1));

        await cubit.resend();
        expect(accounts.codeSends, isEmpty);

        clock = _start.add(const Duration(minutes: 2));
        cubit.codeChanged('1');
        await Future<void>.delayed(const Duration(milliseconds: 1100));
        expect(cubit.state.canResend, isTrue);
        await cubit.resend();

        expect(accounts.codeSends, [('user@example.com', false)]);
        expect(cubit.state.problem, isNull);
        expect(cubit.state.code, '');
        expect(
          cubit.state.sent.expiresAt,
          _start.add(const Duration(minutes: 17)),
        );
      },
    );

    test('a new code clears the wrong tries counted', () async {
      final accounts = FakeAccountRepository()..codeResults = [_wrong];
      final cubit = cubitWith(accounts);
      for (var i = 0; i < EmailCodeCubit.tries - 1; i++) {
        cubit.codeChanged('00000$i');
        await pumpEventQueue();
      }
      clock = _start.add(const Duration(minutes: 2));
      cubit.codeChanged('1');
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await cubit.resend();
      cubit.codeChanged('000009');
      await pumpEventQueue();

      expect(cubit.state.problem, EmailCodeProblem.wrong);
    });

    test('today’s codes used: said, and no more asked for', () async {
      final accounts = FakeAccountRepository()
        ..codeSendResults = const [
          Err(RateLimitFailure(code: ApiErrorCodes.codeDailyLimit)),
        ];
      clock = _start.add(const Duration(minutes: 2));
      final cubit = cubitWith(accounts);
      await cubit.resend();

      expect(cubit.state.problem, EmailCodeProblem.dailyLimit);
      expect(cubit.state.canResend, isFalse);
    });

    test('asked again too soon waits the server’s time', () async {
      final accounts = FakeAccountRepository()
        ..codeSendResults = const [
          Err(
            RateLimitFailure(
              code: ApiErrorCodes.resendTooSoon,
              retryAfter: Duration(seconds: 40),
            ),
          ),
        ];
      clock = _start.add(const Duration(minutes: 2));
      final cubit = cubitWith(accounts);
      await cubit.resend();

      expect(cubit.state.resendLeft, const Duration(seconds: 40));
      expect(cubit.state.sent.expiresAt, _sentAt(_start).expiresAt);
    });

    test('a guest’s account refused for an email with one offers to '
        'sign in to it, by a new code', () async {
      final accounts = FakeAccountRepository()
        ..codeResults = const [
          Err(ConflictFailure(code: ApiErrorCodes.emailTaken)),
          Ok(googleSession),
        ];
      final cubit = cubitWith(accounts)..codeChanged('123456');
      await pumpEventQueue();
      expect(cubit.state.problem, EmailCodeProblem.hasAccount);
      expect(cubit.state.canCheck(EmailCodeCubit.length), isFalse);

      await cubit.signInInstead();
      expect(accounts.codeSends, [('user@example.com', true)]);
      expect(cubit.state.problem, isNull);

      cubit.codeChanged('654321');
      await pumpEventQueue();
      expect(cubit.state.session, googleSession);
    });

    test(
      'a failed connection keeps the code; the retry checks it again',
      () async {
        final accounts = FakeAccountRepository()
          ..codeResults = const [Err(NetworkFailure()), Ok(googleSession)];
        final cubit = cubitWith(accounts)..codeChanged('123456');
        await pumpEventQueue();

        expect(cubit.state.failure, const NetworkFailure());
        expect(cubit.state.code, '123456');
        await cubit.retry();
        expect(accounts.codeSignIns.map((c) => c.$2), ['123456', '123456']);
        expect(cubit.state.session, googleSession);
      },
    );
  });

  group('EmailCodePage', () {
    late List<SocialSession> signedIn;
    late int changes;

    /// The page's cubit: closed at each test's end, which stops its clock
    /// before the test checks for timers left.
    late EmailCodeCubit page;

    setUp(() {
      signedIn = [];
      changes = 0;
    });

    Future<EmailCodeCubit> pumpPage(
      WidgetTester tester, {
      FakeAccountRepository? accounts,
      LayoutCase? layout,
    }) async {
      final cubit = EmailCodeCubit(
        accounts ?? FakeAccountRepository(),
        EmailCodeArgs(email: 'user@example.com', sent: _sentAt(_start)),
        now: () => clock,
      );
      page = cubit;
      await tester.pumpLocalized(
        BlocProvider.value(
          value: cubit,
          child: EmailCodePage(
            onSignedIn: signedIn.add,
            onChangeEmail: () => changes++,
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        themeMode: layout?.themeMode ?? ThemeMode.light,
        size: layout?.size ?? defaultViewport,
      );
      await tester.pump(const Duration(seconds: 1));
      return cubit;
    }

    testLayouts('lays out without overflow', (tester, layout) async {
      await pumpPage(tester, layout: layout);

      expect(find.byType(CodeBoxes), findsOneWidget);
      expect(find.textContaining('user@example.com'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await page.close();
    });

    testLayouts('fits with an error and the wait', (tester, layout) async {
      final accounts = FakeAccountRepository()..codeResults = [_wrong];
      await pumpPage(tester, accounts: accounts, layout: layout);
      await tester.enterText(find.byType(TextField), '000000');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(tester.takeException(), isNull);
      await page.close();
    });

    testWidgets('six digits sign in and hand the session on', (tester) async {
      await pumpPage(tester);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();

      expect(signedIn, [googleSession]);
      await page.close();
    });

    testWidgets('only digits are taken, six at most, in boxes left to right', (
      tester,
    ) async {
      final accounts = FakeAccountRepository()..gate = Completer<void>();
      await pumpPage(tester, accounts: accounts);
      await tester.enterText(find.byType(TextField), '12a3 4567');
      await tester.pump();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, '123456');
      final one = tester.getCenter(find.text('1'));
      final six = tester.getCenter(find.text('6'));
      expect(one.dx, lessThan(six.dx), reason: 'left to right in Arabic');
      accounts.gate!.complete();
      await page.close();
    });

    testWidgets('a wrong code says so under the boxes', (tester) async {
      final accounts = FakeAccountRepository()..codeResults = [_wrong];
      await pumpPage(tester, accounts: accounts);
      await tester.enterText(find.byType(TextField), '000000');
      await tester.pump();

      expect(find.text('الرمز غير صحيح'), findsOneWidget);
      await page.close();
    });

    testWidgets('an ended code asks for a new one', (tester) async {
      clock = _start.add(const Duration(minutes: 16));
      await pumpPage(tester);

      expect(find.text('انتهى الرمز، اطلب رمزًا جديدًا'), findsOneWidget);
      expect(find.text('أعد الإرسال'), findsOneWidget);
      await page.close();
    });

    testWidgets('the resend counts the wait down; «غيّر البريد» goes back', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(
        find.text('أعد الإرسال بعد ${Unicode.LRI}1:00${Unicode.PDI}'),
        findsOneWidget,
      );
      await tester.tap(find.text('غيّر البريد'));
      expect(changes, 1);
      await page.close();
    });
  });
}
