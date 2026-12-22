import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/account/domain/entities/email_code.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/owner_proof/cubit/owner_proof_cubit.dart';
import 'package:englizia/features/me/presentation/owner_proof/widgets/owner_proof_form.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_accounts.dart';
import '../../helpers/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

final _now = DateTime.utc(2026, 12, 15, 10);

/// Every way on in the panel.
const _allOn = SignInWays(emailCode: true, telegram: true);

const _everyWay = AccountWays(
  methods: {
    SignInMethod.password,
    SignInMethod.google,
    SignInMethod.telegram,
    SignInMethod.emailCode,
  },
  email: 'user@example.com',
);

void main() {
  setUpAll(initLocalizationForTests);

  late FakeAccountRepository accounts;
  late FakeSettingsRepository settings;
  late DateTime clock;

  setUp(() {
    clock = _now;
    accounts = FakeAccountRepository()
      ..codeSendResults = [
        Ok(
          EmailCodeSent(
            resendAt: _now.add(const Duration(minutes: 1)),
            expiresAt: _now.add(const Duration(minutes: 15)),
          ),
        ),
      ];
    settings = FakeSettingsRepository()..ways = const [Ok(_allOn)];
  });

  Future<OwnerProofCubit> make(AccountWays ways) async {
    final subject = OwnerProofCubit(
      accounts,
      settings,
      ways: ways,
      now: () => clock,
    );
    await subject.start();
    return subject;
  }

  Future<OwnerProofCubit> cubit([AccountWays ways = _everyWay]) async {
    final subject = await make(ways);
    addTearDown(subject.close);
    return subject;
  }

  group('the ways offered', () {
    test('the account’s own, Telegram only while on, a code whatever the '
        'switch', () async {
      final every = (await cubit()).state;
      expect([
        every.password,
        every.google,
        every.emailCode,
        every.telegram,
      ], everyElement(isTrue));

      settings.ways = const [Ok(SignInWays.fallback)];
      final off = (await cubit()).state;
      expect(off.emailCode, isTrue);
      expect(off.telegram, isFalse);
      expect(off.password, isTrue);
    });

    test('a code goes to any account’s email, Telegram only to its own '
        'number', () async {
      final state = (await cubit(
        const AccountWays(
          methods: {SignInMethod.google},
          email: 'user@example.com',
        ),
      )).state;
      expect(state.emailCode, isTrue);
      expect(state.telegram, isFalse);
    });

    test('the server can’t send mail: the code is offered no more', () async {
      accounts.codeSendResults = [
        const Err(ValidationFailure(code: ApiErrorCodes.signInMethodOff)),
      ];
      final subject = await cubit();
      expect(subject.state.emailCode, isTrue);

      expect(
        await subject.sendCode(),
        const ValidationFailure(code: ApiErrorCodes.signInMethodOff),
      );
      expect(subject.state.emailCode, isFalse);
      expect(subject.state.password, isTrue);
    });

    test('a code already sent stands when a new one can’t go', () async {
      accounts.codeSendResults = [
        // Another may be asked for at once.
        Ok(
          EmailCodeSent(
            resendAt: _now,
            expiresAt: _now.add(const Duration(minutes: 15)),
          ),
        ),
        const Err(ValidationFailure(code: ApiErrorCodes.signInMethodOff)),
      ];
      final subject = await cubit();
      await subject.sendCode();
      expect(subject.state.canResend, isTrue);
      expect(await subject.sendCode(), isNotNull);

      expect(subject.state.emailCode, isTrue);
      expect(subject.proof(code: '123456'), isA<EmailCodeProof>());
    });

    test('another refusal keeps the code', () async {
      accounts.codeSendResults = [const Err(NetworkFailure())];
      final subject = await cubit();
      await subject.sendCode();
      expect(subject.state.emailCode, isTrue);
    });

    test(
      'Apple alone, which the app can’t sign in to yet, offers none',
      () async {
        final state = (await cubit(
          const AccountWays(methods: {SignInMethod.apple}),
        )).state;
        expect(state.any, isFalse);
      },
    );

    test('the panel not read: the app’s own ways', () async {
      settings.ways = const [Err(NetworkFailure())];
      final state = (await cubit()).state;
      expect(state.signInWays, SignInWays.fallback);
      expect(state.password, isTrue);
    });
  });

  group('the proof', () {
    test('the password typed; none without it', () async {
      final subject = await cubit();
      expect(subject.proof(), isNull);
      expect(
        subject.proof(password: 'secret'),
        isA<PasswordProof>().having((p) => p.password, 'password', 'secret'),
      );
    });

    test('Google signed in to again goes before the password', () async {
      final subject = await cubit();
      expect(await subject.proveWithGoogle(), isNull);

      expect(subject.state.proved, SignInMethod.google);
      expect(
        subject.proof(password: 'typed'),
        isA<GoogleProof>().having((p) => p.idToken, 'token', 'fresh-id-token'),
      );
    });

    test('Google’s sheet closed proves nothing, and is no failure', () async {
      accounts.freshTokenResults = const [Ok(null)];
      final subject = await cubit();
      expect(await subject.proveWithGoogle(), isNull);
      expect(subject.state.proved, isNull);
      expect(subject.state.googling, isFalse);
    });

    test('Google failing is said', () async {
      accounts.freshTokenResults = const [Err(ProviderFailure())];
      final subject = await cubit();
      expect(await subject.proveWithGoogle(), const ProviderFailure());
      expect(subject.state.proved, isNull);
    });

    test('a code to confirm goes to the account’s email; its six digits '
        'prove', () async {
      final subject = await cubit();
      expect(subject.state.canResend, isFalse);
      expect(await subject.sendCode(), isNull);

      expect(accounts.confirmCodes, ['user@example.com']);
      expect(accounts.codeSends, isEmpty, reason: 'not one to sign in');
      expect(subject.state.codeSent, isNotNull);
      expect(subject.proof(code: '12345'), isNull);
      expect(
        subject.proof(code: '123456'),
        isA<EmailCodeProof>().having((p) => p.code, 'code', '123456'),
      );
    });

    test('another code waits for its time', () async {
      final subject = await cubit();
      await subject.sendCode();
      expect(subject.state.canResend, isFalse);
      expect(subject.state.resendLeft, const Duration(minutes: 1));
      await subject.sendCode();
      expect(accounts.confirmCodes, hasLength(1));
    });

    test('Telegram’s number shared again proves, once taken', () async {
      final subject = await cubit();
      subject.telegramShared();
      expect(subject.state.proved, isNull, reason: 'nothing to take');

      accounts.telegramProof = const TelegramProof('the-secret');
      subject.telegramShared();
      expect(subject.state.proved, SignInMethod.telegram);
      expect(
        subject.proof(password: 'typed'),
        isA<TelegramProof>().having((p) => p.secret, 'secret', 'the-secret'),
      );
    });

    test('a proof the server refuses is dropped; a wrong password isn’t a '
        'refused token', () async {
      final subject = await cubit();
      await subject.proveWithGoogle();
      subject.refused(
        const ValidationFailure(code: ApiErrorCodes.currentPasswordInvalid),
      );
      expect(subject.state.proved, SignInMethod.google);

      subject.refused(
        const ValidationFailure(code: ApiErrorCodes.reauthInvalid),
      );
      expect(subject.state.proved, isNull);
      expect(subject.proof(), isNull);
    });

    test('another change starts with nothing proved and no code', () async {
      final subject = await cubit();
      await subject.proveWithGoogle();
      await subject.sendCode();
      subject.reset();

      expect(subject.state.proved, isNull);
      expect(subject.state.codeSent, isNull);
      expect(subject.proof(), isNull);
    });

    test('a refusal belongs under the field of the proof it refused', () {
      const wrongPassword = ValidationFailure(
        code: ApiErrorCodes.currentPasswordInvalid,
      );
      const wrongCode = ValidationFailure(code: ApiErrorCodes.emailCodeInvalid);
      const refused = ValidationFailure(code: ApiErrorCodes.reauthInvalid);
      expect(
        OwnerProofCubit.problemOf(wrongPassword, const PasswordProof('x')),
        OwnerProofProblem.password,
      );
      expect(
        OwnerProofCubit.problemOf(wrongCode, const EmailCodeProof('1')),
        OwnerProofProblem.code,
      );
      expect(
        OwnerProofCubit.problemOf(refused, const EmailCodeProof('1')),
        OwnerProofProblem.code,
      );
      expect(
        OwnerProofCubit.problemOf(refused, const GoogleProof('t')),
        isNull,
      );
    });
  });

  group('the sheet', () {
    late List<AccountProof> sent;
    late List<Failure?> answers;
    late int telegrams;

    Future<void> pump(
      WidgetTester tester, {
      AccountWays ways = _everyWay,
      LayoutCase? layout,
    }) async {
      sent = [];
      telegrams = 0;
      final subject = await make(ways);
      await tester.pumpLocalized(
        // The tree closes it as it goes, its code's clock with it; once.
        BlocProvider(
          create: (_) => subject,
          child: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showOwnerProofSheet(
                    context,
                    onConfirm: (proof) async {
                      sent.add(proof);
                      return answers.isEmpty ? null : answers.removeAt(0);
                    },
                    onTelegram: () async {
                      telegrams++;
                      accounts.telegramProof = const TelegramProof('secret');
                      return true;
                    },
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        size: layout?.size ?? defaultViewport,
        themeMode: layout?.themeMode ?? ThemeMode.light,
      );
      await tester.tap(find.text('open'));
      await tester.settleFrames();
    }

    setUp(() => answers = []);

    testLayouts('every way lays out without overflow', (tester, layout) async {
      await pump(tester, layout: layout);
      expect(find.text('owner_title'.tr()), findsOneWidget);
      expect(find.text('owner_send_code'.tr()), findsOneWidget);
      expect(find.text('owner_telegram'.tr()), findsOneWidget);
      expect(find.text('sign_in_or'.tr()), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the code: sent, typed, and sent with the change', (
      tester,
    ) async {
      await pump(
        tester,
        ways: const AccountWays(
          methods: {SignInMethod.google},
          email: 'user@example.com',
        ),
      );
      await tester.tap(find.text('owner_send_code'.tr()));
      await tester.settleFrames();
      expect(accounts.confirmCodes, ['user@example.com']);

      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();
      await tester.tap(find.text('owner_confirm'.tr()));
      await tester.settleFrames();

      expect(sent.single, isA<EmailCodeProof>());
      expect(find.text('owner_title'.tr()), findsNothing, reason: 'closed');
    });

    testWidgets('a wrong code is said under its boxes, which empty', (
      tester,
    ) async {
      answers = [const ValidationFailure(code: ApiErrorCodes.emailCodeInvalid)];
      await pump(
        tester,
        ways: const AccountWays(
          methods: {SignInMethod.google},
          email: 'user@example.com',
        ),
      );
      await tester.tap(find.text('owner_send_code'.tr()));
      await tester.settleFrames();
      await tester.enterText(find.byType(TextField), '000000');
      await tester.pump();
      await tester.tap(find.text('owner_confirm'.tr()));
      await tester.settleFrames();

      expect(find.text('email_code_wrong'.tr()), findsOneWidget);
      expect(find.text('owner_title'.tr()), findsOneWidget, reason: 'open');
    });

    testWidgets('Telegram confirms with its secret', (tester) async {
      await pump(
        tester,
        ways: const AccountWays(
          methods: {SignInMethod.telegram, SignInMethod.google},
        ),
      );
      await tester.tap(find.text('owner_telegram'.tr()));
      await tester.settleFrames();
      expect(telegrams, 1);

      await tester.tap(find.text('owner_confirm'.tr()));
      await tester.settleFrames();
      expect(
        sent.single,
        isA<TelegramProof>().having((p) => p.secret, 'secret', 'secret'),
      );
    });

    testWidgets('a refusal with no field is said in the sheet, not behind '
        'it', (tester) async {
      answers = [
        const ConflictFailure(code: ApiErrorCodes.externalLoginConflict),
      ];
      await pump(tester);
      await tester.enterText(find.byType(TextField), 'secret');
      await tester.pump();
      await tester.tap(find.text('owner_confirm'.tr()));
      await tester.settleFrames();

      expect(find.text('error_login_conflict'.tr()), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
