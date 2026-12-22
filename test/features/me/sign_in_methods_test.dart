import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/account/domain/entities/telegram_sign_in.dart';
import 'package:englizia/features/me/domain/entities/account_ways.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/owner_proof/cubit/owner_proof_cubit.dart';
import 'package:englizia/features/me/presentation/sign_in_methods/cubit/sign_in_methods_cubit.dart';
import 'package:englizia/features/me/presentation/sign_in_methods/pages/sign_in_methods_page.dart';
import 'package:englizia/features/settings/domain/entities/sign_in_ways.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_accounts.dart';
import '../../helpers/fake_profile_repository.dart';
import '../../helpers/fake_settings_repository.dart';
import '../../helpers/pump_app.dart';

/// Every way on in the panel.
const _allOn = SignInWays(emailCode: true, telegram: true);

const _passwordAndGoogle = AccountWays(
  methods: {SignInMethod.password, SignInMethod.google},
  email: 'user@example.com',
);

void main() {
  setUpAll(initLocalizationForTests);

  late FakeProfileRepository profiles;
  late FakeAccountRepository accounts;
  late FakeSettingsRepository settings;

  setUp(() {
    profiles = FakeProfileRepository(mockProfile())..ways = _passwordAndGoogle;
    accounts = FakeAccountRepository();
    settings = FakeSettingsRepository()..ways = const [Ok(_allOn)];
  });

  SignInMethodsCubit make() => SignInMethodsCubit(profiles, accounts, settings);

  Future<SignInMethodsCubit> cubit() async {
    final subject = make();
    addTearDown(subject.close);
    await subject.start();
    return subject;
  }

  group('the cubit', () {
    test('the ways are read with the panel’s', () async {
      final subject = await cubit();
      expect(subject.state.ways, _passwordAndGoogle);
      expect(subject.state.signInWays, _allOn);
      expect(subject.state.loading, isFalse);
    });

    test('a failed read is said, and tried again', () async {
      profiles.waysFailure = const NetworkFailure();
      final subject = await cubit();
      expect(subject.state.failure, const NetworkFailure());

      profiles.waysFailure = null;
      await subject.start();
      expect(subject.state.failure, isNull);
      expect(subject.state.ways, _passwordAndGoogle);
    });

    test('what each way offers', () async {
      final state = (await cubit()).state;
      expect(state.canUnlink(SignInMethod.google), isTrue);
      expect(state.canLink(SignInMethod.google), isFalse, reason: 'linked');
      expect(state.canLink(SignInMethod.telegram), isTrue);
      expect(state.canLink(SignInMethod.apple), isFalse, reason: 'D-031');
      expect(state.canAddPassword, isFalse, reason: 'it has one');
    });

    test('a way the panel has off isn’t offered to link', () async {
      settings.ways = const [Ok(SignInWays(google: false))];
      profiles.ways = const AccountWays(methods: {SignInMethod.password});
      final state = (await cubit()).state;
      expect(state.canLink(SignInMethod.google), isFalse);
      expect(state.canLink(SignInMethod.telegram), isFalse);
    });

    test(
      'the last way can’t go; a password is added only with an email',
      () async {
        profiles.ways = const AccountWays(methods: {SignInMethod.google});
        final noEmail = (await cubit()).state;
        expect(noEmail.canUnlink(SignInMethod.google), isFalse);
        expect(noEmail.canAddPassword, isFalse);

        profiles.ways = const AccountWays(
          methods: {SignInMethod.google},
          email: 'user@example.com',
        );
        expect((await cubit()).state.canAddPassword, isTrue);
      },
    );

    test(
      'Google picked, then linked with its token and the owner’s proof',
      () async {
        profiles.ways = const AccountWays(
          methods: {SignInMethod.password},
          email: 'user@example.com',
        );
        final subject = await cubit();
        expect(await subject.pickGoogle(), (true, null));
        expect(await subject.linkGoogle(const PasswordProof('secret')), isNull);

        final (change, proof) = profiles.changes.single;
        expect(change, 'google:fresh-id-token');
        expect(proof, isA<PasswordProof>());
        expect(subject.state.ways?.google, isTrue);
        expect(subject.state.changes, 1);

        expect(await subject.linkGoogle(const PasswordProof('secret')), isNull);
        expect(profiles.changes, hasLength(1), reason: 'the token is spent');
      },
    );

    test('Google’s sheet closed picks none; its failure is said', () async {
      accounts.freshTokenResults = const [Ok(null), Err(ProviderFailure())];
      final subject = await cubit();
      expect(await subject.pickGoogle(), (false, null));
      expect(await subject.pickGoogle(), (false, const ProviderFailure()));
      expect(await subject.linkGoogle(const PasswordProof('x')), isNull);
      expect(profiles.changes, isEmpty);
    });

    test('Telegram’s number shared, then linked with its secret', () async {
      final subject = await cubit();
      expect(subject.telegramShared(), isFalse, reason: 'nothing shared');

      accounts.telegramProof = const TelegramProof('the-secret');
      expect(subject.telegramShared(), isTrue);
      expect(
        await subject.linkTelegram(const EmailCodeProof('123456')),
        isNull,
      );
      expect(profiles.changes.single.$1, 'telegram:the-secret');
      expect(subject.state.ways?.telegram, isTrue);
    });

    test('a refused change keeps the ways, and answers why', () async {
      const taken = ConflictFailure(code: ApiErrorCodes.externalLoginConflict);
      profiles.changeFailure = taken;
      final subject = await cubit();
      expect(
        await subject.unlink(SignInMethod.google, const PasswordProof('x')),
        taken,
      );
      expect(subject.state.ways, _passwordAndGoogle);
      expect(subject.state.changes, 0);
    });

    test('a password is added', () async {
      profiles.ways = const AccountWays(
        methods: {SignInMethod.google},
        email: 'user@example.com',
      );
      final subject = await cubit();
      expect(
        await subject.addPassword('new-pass', const GoogleProof('t')),
        isNull,
      );
      expect(profiles.changes.single.$1, 'password:new-pass');
      expect(subject.state.ways?.password, isTrue);
    });
  });

  group('the page', () {
    late List<TelegramAim> telegrams;

    Future<void> pump(WidgetTester tester, {LayoutCase? layout}) async {
      telegrams = [];
      final ways = make();
      final proofs = OwnerProofCubit(accounts, settings);
      await ways.start();
      await proofs.start();
      await tester.pumpLocalized(
        // The tree closes them as it goes, once.
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => ways),
            BlocProvider(create: (_) => proofs),
          ],
          child: SignInMethodsPage(
            onBack: () {},
            onTelegram: (aim) async {
              telegrams.add(aim);
              accounts.telegramProof = const TelegramProof('the-secret');
              return true;
            },
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        size: layout?.size ?? defaultViewport,
        themeMode: layout?.themeMode ?? ThemeMode.light,
      );
      await tester.settleFrames();
    }

    TextButton button(WidgetTester tester, String label) =>
        tester.widget<TextButton>(find.widgetWithText(TextButton, label));

    testLayouts('every way lays out without overflow', (tester, layout) async {
      profiles.ways = const AccountWays(
        methods: {
          SignInMethod.password,
          SignInMethod.google,
          SignInMethod.apple,
          SignInMethod.telegram,
          SignInMethod.emailCode,
        },
        email: 'learner.with.a.long.address@example.com',
      );
      await pump(tester, layout: layout);

      expect(find.text('settings_sign_in_email'.tr()), findsOneWidget);
      expect(find.text('settings_telegram'.tr()), findsOneWidget);
      expect(find.text('settings_email_code'.tr()), findsOneWidget);
      expect(find.text('ways_unlink'.tr()), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the rows: linked with «افصل», the others with «اربط»; the '
        'email’s code with none', (tester) async {
      profiles.ways = const AccountWays(
        methods: {SignInMethod.password, SignInMethod.emailCode},
        email: 'user@example.com',
      );
      await pump(tester);

      expect(find.text('ways_link'.tr()), findsNWidgets(2));
      expect(find.text('ways_unlink'.tr()), findsNothing);
      expect(find.text('ways_added'.tr()), findsNWidgets(2));
      expect(find.text('settings_apple'.tr()), findsNothing);
    });

    testWidgets('the last way: «افصل» off, and the line says why', (
      tester,
    ) async {
      profiles.ways = const AccountWays(methods: {SignInMethod.google});
      await pump(tester);

      expect(button(tester, 'ways_unlink'.tr()).onPressed, isNull);
      expect(find.text('ways_last'.tr()), findsOneWidget);
      expect(
        find.text('ways_add_password'.tr()),
        findsNothing,
        reason: 'no email',
      );
    });

    testWidgets('a password alone has no «افصل», and no line about it', (
      tester,
    ) async {
      profiles.ways = const AccountWays(
        methods: {SignInMethod.password},
        email: 'user@example.com',
      );
      await pump(tester);

      expect(find.text('ways_unlink'.tr()), findsNothing);
      expect(find.text('ways_last'.tr()), findsNothing);
      expect(find.text('ways_lead'.tr()), findsOneWidget);
    });

    testWidgets('«افصل» asks the owner first, then says the alert went', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('ways_unlink'.tr()));
      await tester.settleFrames();
      expect(find.text('owner_title'.tr()), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'secret');
      await tester.pump();
      await tester.tap(find.text('owner_confirm'.tr()));
      await tester.settleFrames();

      final (change, proof) = profiles.changes.single;
      expect(change, 'unlink:google');
      expect(proof, isA<PasswordProof>());
      expect(find.text('owner_title'.tr()), findsNothing);
      expect(find.text('ways_alert'.tr()), findsOneWidget);
      expect(find.text('ways_link'.tr()), findsNWidgets(2));
    });

    testWidgets('a Google account another learner has is said as the design '
        'words it, in the sheet', (tester) async {
      profiles
        ..ways = const AccountWays(
          methods: {SignInMethod.password},
          email: 'user@example.com',
        )
        ..changeFailure = const ConflictFailure(
          code: ApiErrorCodes.externalLoginConflict,
        );
      await pump(tester);
      await tester.tap(find.text('ways_link'.tr()).first);
      await tester.settleFrames();
      expect(accounts.freshTokens, 1);

      await tester.enterText(find.byType(TextField), 'secret');
      await tester.pump();
      await tester.tap(find.text('owner_confirm'.tr()));
      await tester.settleFrames();

      expect(find.text('ways_taken'.tr()), findsOneWidget);
      expect(find.text('owner_title'.tr()), findsOneWidget);
    });

    testWidgets('Telegram: the number shared first, then the owner confirms', (
      tester,
    ) async {
      profiles.ways = const AccountWays(
        methods: {SignInMethod.password, SignInMethod.google},
        email: 'user@example.com',
      );
      await pump(tester);
      await tester.tap(find.text('ways_link'.tr()));
      await tester.settleFrames();
      expect(telegrams, [TelegramAim.link]);

      await tester.enterText(find.byType(TextField), 'secret');
      await tester.pump();
      await tester.tap(find.text('owner_confirm'.tr()));
      await tester.settleFrames();

      expect(profiles.changes.single.$1, 'telegram:the-secret');
    });

    testWidgets('«أضف كلمة مرور»: the owner confirms, then the new password '
        'twice', (tester) async {
      profiles.ways = const AccountWays(
        methods: {SignInMethod.google},
        email: 'user@example.com',
      );
      await pump(tester);
      await tester.tap(find.text('ways_add_password'.tr()));
      await tester.settleFrames();
      await tester.tap(
        find.text('settings_delete_with'.tr(args: ['settings_google'.tr()])),
      );
      await tester.settleFrames();
      await tester.tap(find.text('owner_confirm'.tr()));
      await tester.settleFrames();
      expect(profiles.changes, isEmpty, reason: 'nothing sent yet');

      final fields = find.byType(TextField);
      await tester.enterText(fields.first, 'new-password');
      await tester.enterText(fields.last, 'new-passwor');
      await tester.pump();
      expect(find.text('ways_password_differs'.tr()), findsOneWidget);
      await tester.enterText(fields.last, 'new-password');
      await tester.pump();
      await tester.tap(find.text('common_save'.tr()));
      await tester.settleFrames();

      final (change, proof) = profiles.changes.single;
      expect(change, 'password:new-password');
      expect(proof, isA<GoogleProof>());
      expect(find.text('ways_alert'.tr()), findsOneWidget);
    });
  });
}
