import 'dart:async';

import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/app/app.dart';
import 'package:englizia/app/di.dart';
import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/app/shell/foundation_page.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/core/network/connectivity_service.dart';
import 'package:englizia/core/notifications/local_notifications.dart';
import 'package:englizia/core/notifications/push_channel.dart';
import 'package:englizia/core/notifications/push_message.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/account/domain/entities/account_proof.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/account/presentation/forgot_password/pages/forgot_password_page.dart';
import 'package:englizia/features/account/presentation/new_password/pages/new_password_page.dart';
import 'package:englizia/features/account/presentation/password_changed/pages/password_changed_page.dart';
import 'package:englizia/features/account/presentation/sign_in/pages/sign_in_page.dart';
import 'package:englizia/features/account/presentation/sign_up/pages/sign_up_page.dart';
import 'package:englizia/features/account/presentation/verify_email/widgets/verify_email_sheet.dart';
import 'package:englizia/features/celebrations/domain/entities/celebration.dart';
import 'package:englizia/features/celebrations/presentation/celebration/pages/celebration_page.dart';
import 'package:englizia/features/home/domain/repositories/home_repository.dart';
import 'package:englizia/features/home/presentation/home/pages/home_page.dart';
import 'package:englizia/features/launch/presentation/splash/pages/splash_page.dart';
import 'package:englizia/features/lessons/data/datasources/learning_time_remote_data_source.dart';
import 'package:englizia/features/lessons/data/repositories/learning_time_repository_impl.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/repositories/learning_time_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_repository.dart';
import 'package:englizia/features/lessons/presentation/exercise/pages/exercise_page.dart';
import 'package:englizia/features/lessons/presentation/explain/widgets/explain_sheet.dart';
import 'package:englizia/features/lessons/presentation/grammar/pages/grammar_lesson_page.dart';
import 'package:englizia/features/me/domain/entities/account_deletion.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/me/presentation/settings/pages/account_pages.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/preparing/pages/preparing_page.dart';
import 'package:englizia/features/onboarding/presentation/preparing/preparing_args.dart';
import 'package:englizia/features/onboarding/presentation/welcome/pages/welcome_page.dart';
import 'package:englizia/features/placement/domain/repositories/placement_repository.dart';
import 'package:englizia/features/placement/presentation/intro/pages/placement_intro_page.dart';
import 'package:englizia/features/placement/presentation/result/pages/placement_result_page.dart';
import 'package:englizia/features/placement/presentation/test/pages/placement_test_page.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:englizia/features/tracks/domain/entities/track_join.dart';
import 'package:englizia/features/tracks/domain/repositories/track_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../helpers/fake_accounts.dart';
import '../helpers/fake_home_repository.dart';
import '../helpers/fake_http_adapter.dart';
import '../helpers/fake_lesson_repository.dart';
import '../helpers/fake_placement_repository.dart';
import '../helpers/fake_profile_repository.dart';
import '../helpers/fake_settings_repository.dart';
import '../helpers/fake_track_repository.dart';
import '../helpers/fakes.dart';
import '../helpers/home_harness.dart';
import '../helpers/open_app.dart';
import '../helpers/platform_mocks.dart';
import '../helpers/pump_app.dart';

/// The phone's own reminders, tapped by the test.
class _Reminders extends SilentLocalNotifications {
  // The test closes it.
  // ignore: close_sinks
  final tapped = StreamController<PushMessage>.broadcast();
  final channels = <PushKind>{};

  @override
  Future<void> nameChannels(Map<PushKind, String> names) async =>
      channels.addAll(names.keys);

  @override
  Stream<PushMessage> get opened => tapped.stream;
}

void main() {
  setUpAll(initLocalizationForTests);

  setUp(() async {
    // A phone held upright, as the app only turns that way.
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .implicitView!;
    view
      ..physicalSize = defaultViewport
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
    mockPlatformPlugins();
    await configureDependencies();
    // The app listens to it from the start, and the plugin has no test side.
    // Home answers with the bundled general track.
    sl
      ..unregister<ConnectivityService>()
      ..registerLazySingleton<ConnectivityService>(FakeConnectivityService.new)
      ..unregister<HomeRepository>()
      ..registerLazySingleton<HomeRepository>(
        () => FakeHomeRepository(mockHome()),
      )
      // The splash asks for the server's versions.
      ..unregister<SettingsRepository>()
      ..registerLazySingleton<SettingsRepository>(FakeSettingsRepository.new);
  });
  tearDown(() => sl.reset());

  /// The dev page, pushed over home as its long press does in mock mode.
  Future<void> openDevPage(WidgetTester tester) async {
    unawaited(
      GoRouter.of(
        tester.element(find.byType(HomePage)),
      ).push<void>(AppRoutes.foundation),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(FoundationPage), findsOneWidget);
  }

  for (final locale in AppLocales.supported) {
    for (final size in [defaultViewport, narrowViewport]) {
      testWidgets(
        'a new visitor boots from splash to welcome (${locale.languageCode}, ${size.width.toInt()}dp)',
        (tester) async {
          tester.setViewport(size);
          await tester.pumpWidget(
            localizedTestRoot(locale: locale, child: const App()),
          );
          await tester.pumpUntilLocalized();
          expect(find.byType(SplashPage), findsOneWidget);

          await tester.openApp();
          await tester.pumpUntilLocalized();
          // Let the page transition finish so the splash leaves the tree.
          await tester.pump(const Duration(seconds: 1));

          expect(find.byType(SplashPage), findsNothing);
          expect(find.byType(WelcomePage), findsOneWidget);
          final expectedName = locale == AppLocales.arabic
              ? 'إنجليزيا'
              : 'Engleazia';
          expect(find.text(expectedName), findsOneWidget);
          expect(
            Directionality.of(tester.element(find.byType(WelcomePage))),
            locale == AppLocales.arabic ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('a band belongs to its page: the next one opens without it', (
    tester,
  ) async {
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));

    final welcome = tester.element(find.byType(WelcomePage));
    showFailureSnackBar(welcome, const NetworkFailure(), onRetry: () {});
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('common_retry'.tr()), findsOneWidget);

    unawaited(GoRouter.of(welcome).push<void>(AppRoutes.signIn));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('common_retry'.tr()), findsNothing);
  });

  const tokens = AuthTokens(accessToken: 'a', refreshToken: 'r');

  group('the link in a recovery email', () {
    late FakeAccountRepository accounts;

    setUp(() {
      accounts = FakeAccountRepository();
      sl
        ..unregister<AccountRepository>()
        ..registerLazySingleton<AccountRepository>(() => accounts);
    });

    testWidgets('opens the app on its screen, through the session check', (
      tester,
    ) async {
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/reset-password?token=t-1&email=user@example.com';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      expect(find.byType(SplashPage), findsNothing);
      expect(find.byType(NewPasswordPage), findsOneWidget);

      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(NewPasswordPage), findsOneWidget);
      expect(find.byType(WelcomePage), findsNothing);
      expect(find.text('user@example.com'), findsOneWidget);
      expect(accounts.linkChecks, ['t-1']);
    });

    testWidgets('reaches the app when it is already open', (tester) async {
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.navigation.name,
        SystemChannels.navigation.codec.encodeMethodCall(
          const MethodCall('pushRouteInformation', {
            'location': 'https://engleazia.com/reset-password?token=t-2',
            'state': null,
          }),
        ),
        (_) {},
      );
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(NewPasswordPage), findsOneWidget);
      expect(accounts.linkChecks, ['t-2']);
    });

    testWidgets('closing goes where the session belongs', (tester) async {
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/reset-password?token=t-1';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.byTooltip('common_close'.tr()));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(WelcomePage), findsOneWidget);
    });

    testWidgets('expired: a new link starts from its email, and Google is '
        'on sign-in', (tester) async {
      accounts = FakeAccountRepository(
        linkResults: const [Err(LinkExpiredFailure())],
      );
      tester.view.physicalSize = const Size(1080, 2400);
      addTearDown(tester.view.resetPhysicalSize);
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/reset-password?token=t-1&email=user@example.com';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.text('new_password_new_link'.tr()));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ForgotPasswordPage), findsOneWidget);
      expect(find.text('user@example.com'), findsOneWidget);

      await tester.tap(find.text('forgot_google'.tr()));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SignInPage), findsOneWidget);
    });

    testWidgets('saving goes on to the next step', (tester) async {
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/reset-password?token=t-1';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      await tester.enterText(find.byType(TextField), 'password1');
      await tester.pump();
      await tester.tap(find.text('new_password_submit'.tr()));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(NewPasswordPage), findsNothing);
      expect(find.byType(PasswordChangedPage), findsOneWidget);
      expect(find.text('password_changed_signed_in'.tr()), findsOneWidget);
      expect(sl<AppSessionController>().status, SessionStatus.member);

      await tester.tap(find.text('password_changed_continue'.tr()));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('no session: sign in by hand, with the email there', (
      tester,
    ) async {
      accounts = FakeAccountRepository(newPasswordResults: const [Ok(null)]);
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/reset-password?token=t-1&email=user@example.com';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      await tester.enterText(find.byType(TextField), 'password1');
      await tester.pump();
      await tester.tap(find.text('new_password_submit'.tr()));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 2));

      expect(find.byType(PasswordChangedPage), findsOneWidget);
      expect(find.text('password_changed_sign_in'.tr()), findsOneWidget);
      expect(sl<AppSessionController>().status, SessionStatus.signedOut);

      await tester.tap(find.byType(AppButton));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SignInPage), findsOneWidget);
      expect(find.text('user@example.com'), findsOneWidget);
    });

    testWidgets('no session ends this phone\'s member session', (tester) async {
      accounts = FakeAccountRepository(newPasswordResults: const [Ok(null)]);
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/reset-password?token=t-1';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await sl<AppSessionController>().signIn(tokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      await tester.enterText(find.byType(TextField), 'password1');
      await tester.pump();
      await tester.tap(find.text('new_password_submit'.tr()));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 2));

      expect(find.byType(PasswordChangedPage), findsOneWidget);
      expect(sl<AppSessionController>().status, SessionStatus.signedOut);
    });

    testWidgets('the system\'s back leaves for home, not the password', (
      tester,
    ) async {
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/reset-password?token=t-1';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      await tester.enterText(find.byType(TextField), 'password1');
      await tester.pump();
      await tester.tap(find.text('new_password_submit'.tr()));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 2));

      await tester.binding.handlePopRoute();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PasswordChangedPage), findsNothing);
      expect(find.byType(NewPasswordPage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  testWidgets('signing in leaves welcome for home', (tester) async {
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(WelcomePage), findsOneWidget);

    await sl<AppSessionController>().signIn(tokens);
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(WelcomePage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('a guest account leaves welcome for home too', (tester) async {
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(WelcomePage), findsOneWidget);

    await sl<AppSessionController>().signIn(
      const AuthTokens(
        accessToken: 'g',
        refreshToken: 'r',
        kind: AccountKind.guest,
      ),
    );
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));

    expect(sl<AppSessionController>().status, SessionStatus.guest);
    expect(find.byType(WelcomePage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets(
    'a new account goes through preparing, which starts its session',
    (tester) async {
      sl
        ..unregister<TrackRepository>()
        ..registerLazySingleton<TrackRepository>(FakeTrackRepository.new)
        ..unregister<SettingsRepository>()
        ..registerLazySingleton<SettingsRepository>(FakeSettingsRepository.new);
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      GoRouter.of(tester.element(find.byType(WelcomePage))).go(
        AppRoutes.onboardingPreparing,
        extra: const PreparingArgs(
          path: OnboardingPath(audience: TrackAudience.self),
          session: tokens,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      // The session started, and preparing stayed open.
      expect(sl<AppSessionController>().status, SessionStatus.member);
      expect(find.byType(PreparingPage), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(HomePage), findsOneWidget);
    },
  );

  group('a lesson\'s exercises', () {
    setUp(() {
      sl
        ..unregister<TrackRepository>()
        ..registerLazySingleton<TrackRepository>(FakeTrackRepository.new)
        ..unregister<SettingsRepository>()
        ..registerLazySingleton<SettingsRepository>(FakeSettingsRepository.new)
        ..unregister<LessonRepository>()
        ..registerLazySingleton<LessonRepository>(FakeLessonRepository.new)
        // A lesson still open at the end says its time as the tree goes,
        // and a send through Dio would leave a timer behind it.
        ..unregister<LearningTimeRepository>()
        ..registerLazySingleton<LearningTimeRepository>(
          () => LearningTimeRepositoryImpl(
            const LearningTimeFakeDataSource(),
            sl(),
          ),
        )
        ..unregister<ConnectivityService>()
        ..registerLazySingleton<ConnectivityService>(
          FakeConnectivityService.new,
        );
    });

    Future<void> boot(WidgetTester tester) async {
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> open(WidgetTester tester) async {
      await sl<AppSessionController>().signIn(guestTokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      unawaited(
        GoRouter.of(
          tester.element(find.byType(HomePage)),
        ).push<void>(AppRoutes.exercisesOf('les')),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('leaving asks, then returns home', (tester) async {
      await boot(tester);
      await open(tester);
      expect(find.byType(ExercisePage), findsOneWidget);

      await tester.tap(find.byTooltip('lesson_exit'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('lesson_exit_leave'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(ExercisePage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('the last answer replaces the lesson with its end', (
      tester,
    ) async {
      (sl<LessonRepository>() as FakeLessonRepository).exercises = [
        sampleExercises().first,
      ];
      await boot(tester);
      await open(tester);

      await tester.tap(find.text('goes'));
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('lesson_next'.tr()));
      await tester.pump();
      // The sheet goes down, then the question moves on, then the route.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1));
      }

      expect(find.byType(ExercisePage), findsNothing);
      expect(find.text('lesson_complete_title'.tr()), findsWidgets);
    });

    testWidgets('«الوحدة التالية» goes home', (tester) async {
      (sl<LessonRepository>() as FakeLessonRepository).completion = const Ok(
        LessonResult(
          xp: 15,
          next: NextStep(kind: NextKind.unit, unitNumber: 4, title: 'Market'),
        ),
      );
      await sl<SettingsStorageService>().setNotificationPromptShown();
      tester.setViewport(defaultViewport);
      await boot(tester);
      await sl<AppSessionController>().signIn(guestTokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      final router = GoRouter.of(tester.element(find.byType(HomePage)));
      unawaited(
        router.push<void>(
          AppRoutes.lessonComplete,
          extra: const LessonSummary(
            lessonId: 'les',
            lessonVersion: 1,
            rightFirstTime: 1,
            counted: 1,
            pending: 0,
            seconds: 60,
            outline: LessonOutline(),
          ),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.tap(find.text('lesson_done_next_unit'.tr()));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }

      expect(find.byType(HomePage), findsOneWidget);
      expect(router.canPop(), isFalse);
    });

    testWidgets('a lesson that made the streak longer celebrates it on the '
        'way out, then goes on', (tester) async {
      (sl<LessonRepository>() as FakeLessonRepository).completion = const Ok(
        LessonResult(
          goal: DailyGoal(before: 4, now: 12, target: 10),
          streak: StreakDays(before: 6, now: 7),
          next: NextStep(kind: NextKind.unit, unitNumber: 4, title: 'Market'),
        ),
      );
      await sl<SettingsStorageService>().setNotificationPromptShown();
      tester.setViewport(defaultViewport);
      await boot(tester);
      await sl<AppSessionController>().signIn(guestTokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      final router = GoRouter.of(tester.element(find.byType(HomePage)));
      unawaited(
        router.push<void>(
          AppRoutes.lessonComplete,
          extra: const LessonSummary(
            lessonId: 'les',
            lessonVersion: 1,
            rightFirstTime: 1,
            counted: 1,
            pending: 0,
            seconds: 60,
            outline: LessonOutline(),
          ),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.tap(find.text('lesson_done_next_unit'.tr()));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(
        tester
            .widget<CelebrationPage>(find.byType(CelebrationPage))
            .celebrations
            .first,
        isA<StreakGrew>().having((s) => (s.from, s.to), 'days', (6, 7)),
      );

      await tester.tap(find.text('common_continue'.tr()));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.byType(CelebrationPage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
      expect(router.canPop(), isFalse);
    });

    testWidgets('«اشرح لي» opens over the lesson, and comes back', (
      tester,
    ) async {
      (sl<LessonRepository>() as FakeLessonRepository).explainEnabled = true;
      tester.setViewport(defaultViewport);
      await boot(tester);
      await open(tester);

      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.tap(find.byType(AppButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('lesson_fb_explain'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(ExplainSheet), findsOneWidget);
      expect(find.byType(ExercisePage), findsOneWidget);

      await tester.tap(find.byTooltip('explain_close'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ExplainSheet), findsNothing);
      expect(find.byType(ExercisePage), findsOneWidget);
    });

    testWidgets('with no session, it sends to welcome', (tester) async {
      await boot(tester);
      GoRouter.of(
        tester.element(find.byType(WelcomePage)),
      ).go(AppRoutes.exercisesOf('les'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(ExercisePage), findsNothing);
      expect(find.byType(WelcomePage), findsOneWidget);
    });
  });

  group('joining another track', () {
    late FakeTrackRepository tracks;

    setUp(() {
      tracks = FakeTrackRepository(
        levels: [
          Ok([fakeGrade(6), fakeGrade(7)]),
        ],
      );
      sl
        ..unregister<TrackRepository>()
        ..registerLazySingleton<TrackRepository>(() => tracks);
    });

    Future<GoRouter> openHome(WidgetTester tester) async {
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await sl<AppSessionController>().signIn(tokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 3));
      return GoRouter.of(tester.element(find.byType(HomePage)));
    }

    testWidgets('its grade, then home afresh', (tester) async {
      final router = await openHome(tester);
      final fetched = (sl<HomeRepository>() as FakeHomeRepository).fetches;
      unawaited(
        router.push<void>(
          AppRoutes.meJoinGrade,
          extra: OnboardingPath.joining(
            fakeTrack(
              'emar',
              TrackAudience.schoolStudent,
              entryMethod: TrackEntryMethod.gradeSelection,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(tracks.levelRequests, ['emar']);

      await tester.tap(find.text('الصف 7'));
      await tester.pump();
      await tester.tap(find.text('common_continue'.tr()));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1));
      }

      expect(tracks.joined, const [TrackJoin(trackId: 'emar', levelId: 'g7')]);
      expect(find.byType(HomePage), findsOneWidget);
      expect(router.canPop(), isFalse);
      // By the joining, then by the home that starts afresh.
      expect(
        (sl<HomeRepository>() as FakeHomeRepository).fetches,
        greaterThanOrEqualTo(fetched + 2),
      );
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('without its path, home stays', (tester) async {
      final router = await openHome(tester);
      router.go(AppRoutes.meJoin);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(HomePage), findsOneWidget);
      expect(tracks.joined, isEmpty);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('the placement test\'s intro', () {
    setUp(() {
      sl
        ..unregister<TrackRepository>()
        ..registerLazySingleton<TrackRepository>(FakeTrackRepository.new)
        ..unregister<SettingsRepository>()
        ..registerLazySingleton<SettingsRepository>(FakeSettingsRepository.new)
        ..unregister<PlacementRepository>()
        ..registerLazySingleton<PlacementRepository>(
          FakePlacementRepository.new,
        )
        ..unregister<ConnectivityService>()
        ..registerLazySingleton<ConnectivityService>(
          FakeConnectivityService.new,
        );
    });

    Future<void> boot(WidgetTester tester) async {
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('opens for a guest, who has a session', (tester) async {
      await boot(tester);
      await sl<AppSessionController>().signIn(guestTokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      GoRouter.of(
        tester.element(find.byType(HomePage)),
      ).go(AppRoutes.onboardingPlacement);
      await tester.pump();
      await tester.settleEntrance(const Duration(seconds: 2));
      expect(find.byType(PlacementIntroPage), findsOneWidget);
      expect(find.text('preparing_start_test'.tr()), findsOneWidget);
    });

    testWidgets('a guest reaches it from preparing', (tester) async {
      await boot(tester);
      GoRouter.of(tester.element(find.byType(WelcomePage))).go(
        AppRoutes.onboardingPreparing,
        extra: const PreparingArgs(
          path: OnboardingPath(
            audience: TrackAudience.self,
            placementTest: true,
          ),
          session: guestTokens,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      expect(sl<AppSessionController>().status, SessionStatus.guest);

      await tester.tap(find.text('preparing_start_test'.tr()));
      await tester.pump();
      await tester.settleEntrance(const Duration(seconds: 2));
      expect(find.byType(PlacementIntroPage), findsOneWidget);
      expect(find.byType(WelcomePage), findsNothing);
    });

    testWidgets('a guest\'s skip goes home', (tester) async {
      await boot(tester);
      await sl<AppSessionController>().signIn(guestTokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      GoRouter.of(
        tester.element(find.byType(HomePage)),
      ).go(AppRoutes.onboardingPlacement);
      await tester.pump();
      await tester.settleEntrance(const Duration(seconds: 2));

      await tester.tap(find.text('placement_skip_plain'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('a whole test: questions, then the result, then home', (
      tester,
    ) async {
      await boot(tester);
      await sl<AppSessionController>().signIn(guestTokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      GoRouter.of(
        tester.element(find.byType(HomePage)),
      ).go(AppRoutes.placementQuestions);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PlacementTestPage), findsOneWidget);

      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('placement_dont_know'.tr()));
        await tester.pump();
        await tester.tap(find.text('placement_next'.tr()));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      // The test is gone from the stack.
      expect(find.byType(PlacementTestPage), findsNothing);
      expect(find.byType(PlacementResultPage), findsOneWidget);

      await tester.tap(find.byType(AppButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(PlacementResultPage), findsNothing);
    });

    testWidgets('the result with no attempt to show goes home', (tester) async {
      await boot(tester);
      await sl<AppSessionController>().signIn(guestTokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      GoRouter.of(
        tester.element(find.byType(HomePage)),
      ).go(AppRoutes.placementResult);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PlacementResultPage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('with no session, it sends to welcome', (tester) async {
      await boot(tester);
      GoRouter.of(
        tester.element(find.byType(WelcomePage)),
      ).go(AppRoutes.onboardingPlacement);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PlacementIntroPage), findsNothing);
      expect(find.byType(WelcomePage), findsOneWidget);
    });
  });

  group('the link that confirms an email', () {
    late FakeAccountRepository accounts;

    setUp(() {
      accounts = FakeAccountRepository();
      sl
        ..unregister<AccountRepository>()
        ..registerLazySingleton<AccountRepository>(() => accounts);
    });

    Future<void> open(WidgetTester tester, String location) async {
      tester.binding.platformDispatcher.defaultRouteNameTestValue = location;
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('confirms, and goes on where the session belongs', (
      tester,
    ) async {
      await open(tester, '/verify-email?token=t-1');
      expect(accounts.verifiedTokens, ['t-1']);
      expect(find.text('verify_done'.tr()), findsOneWidget);

      await tester.tap(find.byType(AppButton));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(WelcomePage), findsOneWidget);
    });

    testWidgets('expired with no session: a new link needs signing in', (
      tester,
    ) async {
      accounts = FakeAccountRepository(
        verifyResults: const [Err(LinkExpiredFailure())],
      );
      await open(tester, '/verify-email?token=t-1');
      expect(find.text('verify_expired'.tr()), findsOneWidget);

      await tester.tap(find.byType(AppButton));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SignInPage), findsOneWidget);
    });

    testWidgets('expired for a member: home opens the sheet and sends', (
      tester,
    ) async {
      accounts = FakeAccountRepository(
        verifyResults: const [Err(LinkExpiredFailure())],
      );
      await open(tester, '/verify-email?token=t-1');
      await sl<AppSessionController>().signIn(tokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.byType(AppButton));
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(VerifyEmailSheet), findsOneWidget);
      expect(accounts.linkResends, 1);
      // Ends what the sent link started.
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('home shows a member the reminder and the row', (tester) async {
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await sl<AppSessionController>().signIn(tokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      // Home's top slot, as the learner has done a lesson.
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('verify_reminder'.tr()), findsOneWidget);
      // The row sits low on the dev page.
      await openDevPage(tester);
      await tester.scrollUntilVisible(
        find.text('account_email_unverified'.tr()),
        200,
      );
      expect(find.text('account_email_unverified'.tr()), findsOneWidget);
    });

    testWidgets('home shows a guest neither', (tester) async {
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await sl<AppSessionController>().signIn(guestTokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('verify_reminder'.tr()), findsNothing);
      expect(accounts.emailReads, 0);
    });
  });

  testWidgets('a guest who creates an account keeps it and stays home', (
    tester,
  ) async {
    final accounts = FakeAccountRepository();
    sl
      ..unregister<AccountRepository>()
      ..registerLazySingleton<AccountRepository>(() => accounts);
    tester.setViewport(const Size(400, 1400));
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await sl<AppSessionController>().signIn(guestTokens);
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));
    await openDevPage(tester);
    await tester.scrollUntilVisible(
      find.text('account_guest_create'.tr()),
      300,
    );

    await tester.tap(find.text('account_guest_create'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SignUpPage), findsOneWidget);
    expect(find.text('account_upgrade_subtitle'.tr()), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Learner');
    await tester.enterText(fields.at(1), 'user@example.com');
    await tester.enterText(fields.at(2), 'password1');
    await tester.pump();
    await tester.tap(find.text('account_create_submit'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(accounts.upgrades, hasLength(1));
    expect(accounts.accounts, isEmpty);
    expect(sl<AppSessionController>().status, SessionStatus.member);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(PreparingPage), findsNothing);
  });

  group('a guest signing in to an account that exists', () {
    const account = AuthTokens(
      accessToken: 'm2',
      refreshToken: 'r2',
      userId: 'u2',
    );

    Future<FakeAccountRepository> signInAsGuest(WidgetTester tester) async {
      final accounts = FakeAccountRepository(
        signInResults: const [Ok(account)],
      );
      sl
        ..unregister<AccountRepository>()
        ..registerLazySingleton<AccountRepository>(() => accounts);
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await sl<AppSessionController>().signIn(guestTokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      unawaited(
        GoRouter.of(
          tester.element(find.byType(HomePage)),
        ).push<void>(AppRoutes.signIn),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'user@example.com');
      await tester.enterText(fields.at(1), 'password1');
      await tester.pump();
      await tester.tap(find.text('sign_in_submit'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('guest_leaves_title'.tr()), findsOneWidget);
      return accounts;
    }

    testWidgets('is asked first; staying keeps the guest and ends the other', (
      tester,
    ) async {
      final accounts = await signInAsGuest(tester);
      await tester.tap(find.text('guest_leaves_stay'.tr()));
      await tester.settleFrames();

      expect(sl<AppSessionController>().status, SessionStatus.guest);
      expect(accounts.endedSessions, ['r2']);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('entering ends the guest\'s session on the server', (
      tester,
    ) async {
      final accounts = await signInAsGuest(tester);
      await tester.tap(find.text('guest_leaves_go'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      expect(sl<AppSessionController>().status, SessionStatus.member);
      expect(accounts.endedSessions, [guestTokens.refreshToken]);
      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  testWidgets('signing in from welcome goes home as a member', (tester) async {
    final accounts = FakeAccountRepository();
    sl
      ..unregister<AccountRepository>()
      ..registerLazySingleton<AccountRepository>(() => accounts);
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('welcome_have_account'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SignInPage), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'user@example.com');
    await tester.enterText(fields.at(1), 'password1');
    await tester.pump();
    await tester.tap(find.text('sign_in_submit'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(accounts.signIns.single, ('user@example.com', 'password1'));
    expect(sl<AppSessionController>().status, SessionStatus.member);
    expect(sl<SettingsStorageService>().lastSignInMethod, 'email');
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('a sign-in that cancelled the account\u2019s deletion says so '
      'on home', (tester) async {
    final accounts = FakeAccountRepository(
      signInResults: const [
        Ok(
          AuthTokens(
            accessToken: 'a',
            refreshToken: 'r',
            deletionCancelled: true,
          ),
        ),
      ],
    );
    sl
      ..unregister<AccountRepository>()
      ..registerLazySingleton<AccountRepository>(() => accounts);
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('account_deletion_cancelled'.tr()), findsNothing);

    await tester.tap(find.text('welcome_have_account'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'user@example.com');
    await tester.enterText(fields.at(1), 'password1');
    await tester.pump();
    await tester.tap(find.text('sign_in_submit'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('account_deletion_cancelled'.tr()), findsOneWidget);
    expect(sl<AppSessionController>().takeDeletionCancelled(), isFalse);
  });

  testWidgets('deleting the account ends the session on the page that says '
      'when, then goes to welcome', (tester) async {
    final deletesAt = DateTime.utc(2026, 12, 10, 12);
    final profiles = FakeProfileRepository(mockProfile())
      ..deletionResults = [Ok(AccountDeletion(deletesAt: deletesAt))];
    sl
      ..unregister<ProfileRepository>()
      ..registerLazySingleton<ProfileRepository>(() => profiles);
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));
    await sl<AppSessionController>().signIn(tokens);
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));

    unawaited(
      GoRouter.of(
        tester.element(find.byType(HomePage)),
      ).push<void>(AppRoutes.meSettingsDelete),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('settings_delete_continue'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), 'password1');
    await tester.pump();
    await tester.tap(find.text('settings_delete_button'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(profiles.deletions.single, isA<PasswordProof>());
    expect(sl<AppSessionController>().status, SessionStatus.signedOut);
    expect(find.byType(AccountDeletedPage), findsOneWidget);
    expect(
      find.text(
        'settings_delete_scheduled'.tr(
          args: [formatDay(deletesAt.toLocal(), 'ar')],
        ),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('settings_delete_start'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(find.byType(AccountDeletedPage), findsNothing);
  });

  testWidgets('Google from sign-in goes home, and is the last way used', (
    tester,
  ) async {
    final accounts = FakeAccountRepository();
    sl
      ..unregister<AccountRepository>()
      ..registerLazySingleton<AccountRepository>(() => accounts);
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('welcome_have_account'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('sign_in_google'.tr()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(accounts.googleSignIns, 1);
    expect(sl<AppSessionController>().status, SessionStatus.member);
    expect(sl<SettingsStorageService>().lastSignInMethod, 'google');
    expect(find.byType(HomePage), findsOneWidget);
  });

  group('Google from "save progress"', () {
    Future<void> saveWithGoogle(
      WidgetTester tester,
      FakeAccountRepository accounts,
    ) async {
      sl
        ..unregister<AccountRepository>()
        ..registerLazySingleton<AccountRepository>(() => accounts)
        ..unregister<TrackRepository>()
        ..registerLazySingleton<TrackRepository>(FakeTrackRepository.new);
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));
      unawaited(
        GoRouter.of(tester.element(find.byType(WelcomePage))).push<void>(
          AppRoutes.onboardingSaveProgress,
          extra: const OnboardingPath(audience: TrackAudience.self),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      await tester.tap(find.text('onboarding_save_google'.tr()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(sl<SettingsStorageService>().lastSignInMethod, 'google');
    }

    testWidgets('a new account goes on to preparing', (tester) async {
      await saveWithGoogle(
        tester,
        FakeAccountRepository(googleResults: const [Ok(newGoogleSession)]),
      );

      expect(find.byType(PreparingPage), findsOneWidget);
      expect(sl<AppSessionController>().status, SessionStatus.member);
      // Preparing's steps, each at least half a second.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('an account that existed signs in and goes home', (
      tester,
    ) async {
      await saveWithGoogle(tester, FakeAccountRepository());

      expect(find.byType(PreparingPage), findsNothing);
      expect(sl<AppSessionController>().status, SessionStatus.member);
      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  testWidgets('preparing without its arguments goes elsewhere', (tester) async {
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));

    GoRouter.of(
      tester.element(find.byType(WelcomePage)),
    ).go(AppRoutes.onboardingPreparing);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PreparingPage), findsNothing);
    expect(find.byType(WelcomePage), findsOneWidget);
  });

  testWidgets('switching the language updates Accept-Language', (tester) async {
    // The reminders ask for the account's preferences.
    sl
      ..unregister<ProfileRepository>()
      ..registerLazySingleton<ProfileRepository>(
        () => FakeProfileRepository(mockProfile()),
      );

    /// Accept-Language as sent by the app's own Dio (DI-registered interceptors).
    Future<Object?> sentLanguage() async {
      final adapter = FakeHttpAdapter((_) => const FakeResponse(200));
      sl<Dio>().httpClientAdapter = adapter;
      await tester.runAsync(
        () => sl<Dio>().get<Object?>('https://api.test/ping'),
      );
      return adapter.requests.single.headers['Accept-Language'];
    }

    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await sl<AppSessionController>().signIn(tokens);
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));
    expect(await sentLanguage(), 'ar');
    await openDevPage(tester);

    await tester.tap(find.text('English'));
    await tester.pumpUntilLocalized();

    expect(find.text('Engleazia'), findsOneWidget);
    expect(sl<CurrentLanguage>().code, 'en');
    expect(await sentLanguage(), 'en');
  });

  group('notifications while the app is open', () {
    late MockPushChannel push;
    late _Reminders reminders;

    setUp(() {
      push = MockPushChannel();
      reminders = _Reminders();
      addTearDown(reminders.tapped.close);
      sl
        ..unregister<LocalNotifications>()
        ..registerLazySingleton<LocalNotifications>(() => reminders)
        ..unregister<PushChannel>()
        ..registerLazySingleton<PushChannel>(() => push);
    });

    Future<void> openHome(WidgetTester tester) async {
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await sl<AppSessionController>().signIn(tokens);
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(HomePage), findsOneWidget);
    }

    testWidgets('a reply shows over home; its tap opens its lesson', (
      tester,
    ) async {
      await openHome(tester);
      push.arrive(
        const PushMessage(
          kind: PushKind.teacherReply,
          questionId: 'q1',
          lessonId: 'les_gv',
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('notification_teacher_title'.tr()), findsOneWidget);

      await tester.tap(find.text('notification_teacher_body'.tr()));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(GrammarLessonPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('in a lesson there is no banner: the reply waits on «أنا»', (
      tester,
    ) async {
      await openHome(tester);
      unawaited(
        GoRouter.of(
          tester.element(find.byType(HomePage)),
        ).push<void>(AppRoutes.grammarOf('les_gv')),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      push.arrive(
        const PushMessage(kind: PushKind.teacherReply, lessonId: 'les_gv'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('notification_teacher_title'.tr()), findsNothing);
      expect(sl<SettingsStorageService>().meDot, isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a reminder tapped on the phone opens the next lesson', (
      tester,
    ) async {
      await openHome(tester);
      expect(reminders.channels, PushKind.values.toSet());
      reminders.tapped.add(const PushMessage(kind: PushKind.dailyGoal));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(HomePage, skipOffstage: false), findsOneWidget);
      final location = GoRouter.of(
        tester.element(find.byType(HomePage, skipOffstage: false)),
      ).state.uri.path;
      expect(location, startsWith('/lessons/'));
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a tap with no account waits for a sign-in', (tester) async {
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 1));

      push.open(const PushMessage(kind: PushKind.dailyGoal));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SignInPage), findsOneWidget);

      // As the sign-in screen does: the session, then home.
      await sl<AppSessionController>().signIn(tokens);
      GoRouter.of(tester.element(find.byType(SignInPage))).go(AppRoutes.home);
      await tester.pump();
      await tester.pump();
      await tester.pumpUntilLocalized();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(SignInPage), findsNothing);
      // The reminder still opens the next lesson, after home.
      expect(
        GoRouter.of(
          tester.element(find.byType(HomePage, skipOffstage: false)),
        ).state.uri.path,
        startsWith('/lessons/'),
      );
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('home has no undersized or unlabeled tap targets', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpHome(tester, mockHome(now: homeMorning), size: narrowViewport);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
