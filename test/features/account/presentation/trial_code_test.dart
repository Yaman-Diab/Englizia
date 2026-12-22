import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/presentation/sign_in/cubit/sign_in_cubit.dart';
import 'package:englizia/features/account/presentation/sign_in/pages/sign_in_page.dart';
import 'package:englizia/features/account/presentation/trial_code/cubit/trial_code_cubit.dart';
import 'package:englizia/features/account/presentation/trial_code/pages/trial_code_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_accounts.dart';
import '../../../helpers/fake_settings_repository.dart';
import '../../../helpers/pump_app.dart';

void main() {
  setUpAll(initLocalizationForTests);

  TrialCodeCubit cubitWith(FakeAccountRepository accounts) {
    final cubit = TrialCodeCubit(accounts, defaultName: 'Learner');
    addTearDown(cubit.close);
    return cubit;
  }

  group('TrialCodeCubit', () {
    test('sends nothing without a code', () async {
      final accounts = FakeAccountRepository();
      final cubit = cubitWith(accounts)..codeChanged('  ');
      expect(cubit.state.canSubmit, isFalse);
      await cubit.submit();
      expect(accounts.trialSignIns, isEmpty);
    });

    test('a code signs in, named as typed or by default', () async {
      final accounts = FakeAccountRepository();
      final cubit = cubitWith(accounts)
        ..codeChanged('pt-uyrk')
        ..nameChanged(' Sara ');
      await cubit.submit();
      expect(accounts.trialSignIns.single, ('pt-uyrk', 'Sara'));
      expect(cubit.state.session, trialTokens);

      final unnamed = cubitWith(accounts)..codeChanged('PT-UYRK');
      await unnamed.submit();
      expect(accounts.trialSignIns.last.$2, 'Learner');
    });

    test('each refusal says its own, until the code changes', () async {
      Future<TrialCodeState> refused(Failure failure) async {
        final cubit = cubitWith(
          FakeAccountRepository()..trialResults = [Err(failure)],
        )..codeChanged('PT-UYRK');
        await cubit.submit();
        return cubit.state;
      }

      expect(
        (await refused(
          const ValidationFailure(code: ApiErrorCodes.trialCodeInvalid),
        )).problem,
        TrialCodeProblem.invalid,
      );
      expect(
        (await refused(
          const ConflictFailure(code: ApiErrorCodes.trialCodeInUse),
        )).problem,
        TrialCodeProblem.inUse,
      );
      final expired = await refused(
        const ValidationFailure(code: ApiErrorCodes.trialCodeExpired),
      );
      expect(expired.problem, TrialCodeProblem.expired);
      expect(expired.refusals, 1);
      expect(expired.session, isNull);

      final cubit = cubitWith(
        FakeAccountRepository()
          ..trialResults = const [
            Err(ValidationFailure(code: ApiErrorCodes.trialCodeInvalid)),
          ],
      )..codeChanged('PT-UYRK');
      await cubit.submit();
      cubit.codeChanged('PT-UYRL');
      expect(cubit.state.problem, isNull);
    });

    test('no connection is a failure to retry, not a wrong code', () async {
      final cubit = cubitWith(
        FakeAccountRepository()..trialResults = const [Err(NetworkFailure())],
      )..codeChanged('PT-UYRK');
      await cubit.submit();
      expect(cubit.state.problem, isNull);
      expect(cubit.state.failure, isA<NetworkFailure>());
    });
  });

  group('TrialCodePage', () {
    Future<(TrialCodeCubit, List<AuthTokens>)> pumpPage(
      WidgetTester tester, {
      FakeAccountRepository? accounts,
      LayoutCase? layout,
      VoidCallback? onSuspended,
    }) async {
      final cubit = cubitWith(accounts ?? FakeAccountRepository());
      final signedIn = <AuthTokens>[];
      await tester.pumpLocalized(
        BlocProvider.value(
          value: cubit,
          child: TrialCodePage(
            onSignedIn: signedIn.add,
            onBack: () {},
            onSuspended: onSuspended,
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        size: layout?.size ?? defaultViewport,
        themeMode: layout?.themeMode ?? ThemeMode.light,
      );
      await tester.pump(const Duration(seconds: 1));
      return (cubit, signedIn);
    }

    testWidgets('«ادخل» waits for a code, then hands the session on', (
      tester,
    ) async {
      final (_, signedIn) = await pumpPage(tester);
      await tester.tap(find.text('trial_code_submit'.tr()));
      await tester.pump();
      expect(signedIn, isEmpty);

      await tester.enterText(find.byType(TextField).first, 'pt-uyrk');
      await tester.pump();
      await tester.tap(find.text('trial_code_submit'.tr()));
      await tester.pump();
      await tester.pump();
      expect(signedIn, [trialTokens]);
    });

    testWidgets('a code in use says so under its field', (tester) async {
      await pumpPage(
        tester,
        accounts: FakeAccountRepository()
          ..trialResults = const [
            Err(ConflictFailure(code: ApiErrorCodes.trialCodeInUse)),
          ],
      );
      await tester.enterText(find.byType(TextField).first, 'PT-UYRK');
      await tester.pump();
      await tester.tap(find.text('trial_code_submit'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('trial_code_in_use'.tr()), findsOneWidget);
    });

    testWidgets('a suspended account opens its screen', (tester) async {
      var suspended = 0;
      await pumpPage(
        tester,
        onSuspended: () => suspended++,
        accounts: FakeAccountRepository()
          ..trialResults = const [
            Err(ForbiddenFailure(code: ApiErrorCodes.accountDisabled)),
          ],
      );
      await tester.enterText(find.byType(TextField).first, 'PT-UYRK');
      await tester.pump();
      await tester.tap(find.text('trial_code_submit'.tr()));
      await tester.pump();
      await tester.pump();
      expect(suspended, 1);
    });

    testLayouts('lays out without overflow, refused', (tester, layout) async {
      await pumpPage(
        tester,
        layout: layout,
        accounts: FakeAccountRepository()
          ..trialResults = const [
            Err(ValidationFailure(code: ApiErrorCodes.trialCodeInvalid)),
          ],
      );
      await tester.enterText(find.byType(TextField).first, 'PT-UYRK');
      await tester.enterText(find.byType(TextField).last, 'Learner');
      await tester.tap(find.text('trial_code_submit'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('trial_code_invalid'.tr()), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('sign-in offers the trial code under «أنشئ حسابًا»', (
    tester,
  ) async {
    var opened = 0;
    final cubit = SignInCubit(
      FakeAccountRepository(),
      FakeSettingsRepository(),
    );
    addTearDown(cubit.close);
    await tester.pumpLocalized(
      BlocProvider.value(
        value: cubit,
        child: SignInPage(
          onSignedIn: (_, _, _) {},
          onCodeSent: (_, _) {},
          onApple: () {},
          onTelegram: () {},
          onForgotPassword: (_) {},
          onCreateAccount: () {},
          onBack: () {},
          onTrialCode: () => opened++,
        ),
      ),
      size: narrowViewport,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('sign_in_trial_code'.tr()));
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });
}
