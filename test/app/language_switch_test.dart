import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/app/app.dart';
import 'package:englizia/app/di.dart';
import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/core/network/connectivity_service.dart';
import 'package:englizia/core/notifications/local_notifications.dart';
import 'package:englizia/core/notifications/notification_permission.dart';
import 'package:englizia/core/notifications/push_message.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/settings/settings_cubit.dart';
import 'package:englizia/features/account/presentation/sign_in/pages/sign_in_page.dart';
import 'package:englizia/features/home/domain/repositories/home_repository.dart';
import 'package:englizia/features/home/presentation/home/pages/archipelago_page.dart';
import 'package:englizia/features/lessons/data/datasources/learning_time_remote_data_source.dart';
import 'package:englizia/features/lessons/data/repositories/learning_time_repository_impl.dart';
import 'package:englizia/features/lessons/domain/repositories/learning_time_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_repository.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/exercise_top_bar.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/me/presentation/settings/pages/settings_page.dart';
import 'package:englizia/features/onboarding/presentation/language/pages/language_page.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../helpers/fake_home_repository.dart';
import '../helpers/fake_lesson_repository.dart';
import '../helpers/fake_profile_repository.dart';
import '../helpers/fake_settings_repository.dart';
import '../helpers/fakes.dart';
import '../helpers/open_app.dart';
import '../helpers/platform_mocks.dart';
import '../helpers/pump_app.dart';

const _frame = Duration(milliseconds: 16);

/// Each language's strings some frames after they are asked for, as a phone
/// reads them.
class _PhoneLoader extends FileAssetLoader {
  const _PhoneLoader();

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) =>
      Future.delayed(_frame * 3, () => super.load(path, locale));
}

/// The channels' names, as Android's settings would list them.
class _Channels extends SilentLocalNotifications {
  Map<PushKind, String> names = const {};

  @override
  Future<void> nameChannels(Map<PushKind, String> names) async =>
      this.names = names;
}

/// The texts of one language that the other doesn't have, so that one of
/// them on the screen says which language it is in.
Set<String> _only(Locale locale) {
  Set<String> texts(Locale of) => {
    for (final text
        in (jsonDecode(
                  File(
                    'assets/translations/${of.languageCode}.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>)
            .values)
      if (text is String && !text.contains('{')) text,
  };
  final other = AppLocales.supported.firstWhere((l) => l != locale);
  return texts(locale).difference(texts(other));
}

void main() {
  late final only = {for (final l in AppLocales.supported) l: _only(l)};
  late _Channels channels;

  setUpAll(initLocalizationForTests);

  Future<void> register() async {
    await configureDependencies();
    channels = _Channels();
    sl
      ..unregister<ConnectivityService>()
      ..registerLazySingleton<ConnectivityService>(FakeConnectivityService.new)
      ..unregister<LocalNotifications>()
      ..registerLazySingleton<LocalNotifications>(() => channels)
      ..unregister<NotificationPermission>()
      ..registerLazySingleton<NotificationPermission>(
        FakeNotificationPermission.new,
      )
      ..unregister<HomeRepository>()
      ..registerLazySingleton<HomeRepository>(
        () => FakeHomeRepository(mockHome()),
      )
      ..unregister<ProfileRepository>()
      ..registerLazySingleton<ProfileRepository>(
        () => FakeProfileRepository(mockProfile()),
      )
      ..unregister<LessonRepository>()
      ..registerLazySingleton<LessonRepository>(FakeLessonRepository.new)
      ..unregister<LearningTimeRepository>()
      ..registerLazySingleton<LearningTimeRepository>(
        () => LearningTimeRepositoryImpl(
          const LearningTimeFakeDataSource(),
          sl(),
        ),
      )
      ..unregister<SettingsRepository>()
      ..registerLazySingleton<SettingsRepository>(FakeSettingsRepository.new);
  }

  setUp(() async {
    mockPlatformPlugins();
    await register();
  });
  tearDown(() => sl.reset());

  Future<void> boot(
    WidgetTester tester, {
    Locale? locale = AppLocales.arabic,
    Size size = defaultViewport,
    bool member = false,
  }) async {
    tester.setViewport(size);
    await tester.pumpWidget(
      EasyLocalization(
        key: UniqueKey(),
        supportedLocales: AppLocales.supported,
        fallbackLocale: AppLocales.fallback,
        path: AppLocales.translationsPath,
        assetLoader: const _PhoneLoader(),
        // None: the language saved on the phone, as in main.dart.
        startLocale: locale,
        saveLocale: locale == null,
        useOnlyLangCode: true,
        ignorePluralRules: false,
        child: const App(),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(_frame);
    }
    await tester.openApp();
    if (member) {
      await sl<AppSessionController>().signIn(
        const AuthTokens(accessToken: 'a', refreshToken: 'r'),
      );
    }
    await tester.settleFrames();
  }

  BuildContext page(WidgetTester tester) =>
      tester.element(find.byType(Scaffold).last);

  Future<void> push(WidgetTester tester, String route) async {
    unawaited(GoRouter.of(page(tester)).push<void>(route));
    await tester.settleFrames();
  }

  Iterable<String> texts({required bool offstage}) sync* {
    for (final element
        in find.byType(RichText, skipOffstage: !offstage).evaluate()) {
      yield (element.renderObject! as RenderParagraph).text.toPlainText(
        includePlaceholders: false,
      );
    }
  }

  /// Every frame of a switch to [to]: the first with a word of the new
  /// language has the new direction and the new line heights, and no word of
  /// the old one, and so has every frame after it. [content] is what the
  /// server wrote, the same in both.
  Future<void> expectCleanSwitch(
    WidgetTester tester,
    Locale to,
    Future<void> Function() act, {
    Set<String> content = const {},
  }) async {
    final from = AppLocales.supported.firstWhere((l) => l != to);
    TextDirection direction(Locale of) =>
        of == AppLocales.arabic ? TextDirection.rtl : TextDirection.ltr;
    final fromTexts = only[from]!.difference(content);
    final toTexts = only[to]!.difference(content);

    await act();
    var switched = false;
    for (var i = 0; i < 40; i++) {
      await tester.pump(_frame);
      final shown = texts(offstage: false).toList();
      switched =
          switched ||
          shown.any(toTexts.contains) ||
          Directionality.of(page(tester)) == direction(to);
      final at = 'frame $i, ${switched ? 'after' : 'before'} the switch';
      expect(
        shown.where((switched ? fromTexts : toTexts).contains),
        isEmpty,
        reason: at,
      );
      for (final scaffold in find.byType(Scaffold).evaluate()) {
        expect(
          Directionality.of(scaffold),
          direction(switched ? to : from),
          reason: at,
        );
        expect(
          Localizations.localeOf(scaffold),
          switched ? to : from,
          reason: at,
        );
        expect(
          scaffold.texts.runningMinHeight,
          (switched ? to : from) == AppLocales.arabic ? 1.7 : 0,
          reason: at,
        );
      }
    }
    expect(switched, isTrue);
    await tester.settleFrames();
    // The pages under this one, too.
    expect(texts(offstage: true).where(fromTexts.contains), isEmpty);
    expect(tester.takeException(), isNull);
  }

  Finder languageRow() => find.text('settings_app_language'.tr());

  Future<void> openLanguageSheet(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      languageRow(),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(languageRow());
    await tester.settleFrames();
  }

  for (final size in [defaultViewport, narrowViewport, tabletViewport]) {
    final width = '${size.width.toInt()}dp';

    testWidgets('onboarding: both ways ($width)', (tester) async {
      await boot(tester, size: size);
      await push(tester, AppRoutes.onboardingLanguage);

      await expectCleanSwitch(
        tester,
        AppLocales.english,
        () => tester.tap(find.text('English')),
      );
      await expectCleanSwitch(
        tester,
        AppLocales.arabic,
        () => tester.tap(find.text('العربية')),
      );
      expect(find.byType(LanguagePage), findsOneWidget);
    });

    testWidgets('settings: both ways, its sheet closing over the page '
        '($width)', (tester) async {
      await boot(tester, size: size, member: true);
      await push(tester, AppRoutes.meSettings);

      await openLanguageSheet(tester);
      await expectCleanSwitch(
        tester,
        AppLocales.english,
        () => tester.tap(find.text('English')),
      );
      expect(languageRow(), findsOneWidget);
      await openLanguageSheet(tester);
      await expectCleanSwitch(
        tester,
        AppLocales.arabic,
        () => tester.tap(find.text('العربية')),
      );
      expect(find.byType(SettingsPage), findsOneWidget);
    });
  }

  testWidgets('tapping between them fast ends on the last, whole', (
    tester,
  ) async {
    await boot(tester);
    await push(tester, AppRoutes.onboardingLanguage);

    for (final (i, name) in [
      'English',
      'العربية',
      'English',
      'العربية',
      'English',
    ].indexed) {
      await tester.tap(find.text(name));
      // Before the strings are read, as they are, and after.
      await tester.pump(_frame * i);
    }
    await tester.settleFrames();

    final context = page(tester);
    expect(context.locale, AppLocales.english);
    expect(Directionality.of(context), TextDirection.ltr);
    expect(
      texts(offstage: true).where(only[AppLocales.arabic]!.contains),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the app drawn again while the strings are read stays in one '
      'language', (tester) async {
    await boot(tester);
    await push(tester, AppRoutes.onboardingLanguage);

    await expectCleanSwitch(tester, AppLocales.english, () async {
      await tester.tap(find.text('English'));
      await page(tester).read<SettingsCubit>().setThemeMode(ThemeMode.dark);
    });
  });

  testWidgets('light to dark still fades, after a switch too', (tester) async {
    await boot(tester);
    await push(tester, AppRoutes.onboardingLanguage);
    await tester.tap(find.text('English'));
    await tester.settleFrames();

    final light = page(tester).colors.background;
    await page(tester).read<SettingsCubit>().setThemeMode(ThemeMode.dark);
    await tester.pump();
    await tester.pump(kThemeAnimationDuration ~/ 2);
    final between = page(tester).colors.background;
    await tester.settleFrames();
    expect(between, isNot(light));
    expect(between, isNot(page(tester).colors.background));
  });

  testWidgets('while a page slides in', (tester) async {
    await boot(tester, member: true);
    await push(tester, AppRoutes.meSettings);

    await expectCleanSwitch(tester, AppLocales.english, () async {
      unawaited(
        GoRouter.of(page(tester)).push<void>(AppRoutes.meSettingsDownloads),
      );
      await tester.pump();
      await tester.pump(_frame);
      unawaited(page(tester).setLocale(AppLocales.english));
    });
    Navigator.of(page(tester)).pop();
    await tester.settleFrames();
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('home keeps its place, and the tabs seen before follow', (
    tester,
  ) async {
    await boot(tester, member: true);
    for (final tab in [
      AppRoutes.practice,
      AppRoutes.talk,
      AppRoutes.me,
      AppRoutes.home,
    ]) {
      GoRouter.of(page(tester)).go(tab);
      await tester.settleFrames();
    }
    final home = tester.state(find.byType(ArchipelagoPage));

    await expectCleanSwitch(
      tester,
      AppLocales.english,
      () async => unawaited(page(tester).setLocale(AppLocales.english)),
    );
    expect(tester.state(find.byType(ArchipelagoPage)), same(home));
  });

  testWidgets('a lesson’s question and its answer stay', (tester) async {
    await boot(tester, member: true);
    await push(tester, AppRoutes.exercisesOf('les'));
    await tester.tap(find.text('goes'));
    await tester.pump();
    ExerciseCubit cubit() =>
        tester.element(find.byType(ExerciseTopBar)).read<ExerciseCubit>();
    final before = cubit().state;

    await expectCleanSwitch(
      tester,
      AppLocales.english,
      () async => unawaited(page(tester).setLocale(AppLocales.english)),
      content: {before.question!.instruction},
    );
    expect(cubit().state, before);
  });

  testWidgets('what is being typed stays, with the keyboard', (tester) async {
    await boot(tester);
    await push(tester, AppRoutes.signIn);
    final field = find.byType(EditableText).first;
    await tester.tap(field);
    await tester.pump();
    tester.testTextInput.enterText('user@example.com');
    await tester.pump();

    await expectCleanSwitch(
      tester,
      AppLocales.english,
      () async => unawaited(page(tester).setLocale(AppLocales.english)),
    );
    expect(find.byType(SignInPage), findsOneWidget);
    final editable = tester.state<EditableTextState>(field);
    expect(editable.textEditingValue.text, 'user@example.com');
    expect(editable.widget.focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('the phone’s own list of notifications follows', (tester) async {
    await boot(tester);
    expect(only[AppLocales.arabic], containsAll(channels.names.values));
    unawaited(page(tester).setLocale(AppLocales.english));
    await tester.settleFrames();
    expect(only[AppLocales.english], containsAll(channels.names.values));
  });

  testWidgets('the next opening is in the language chosen', (tester) async {
    // The phone's own language first, English in tests.
    await boot(tester, locale: null);
    unawaited(page(tester).setLocale(AppLocales.arabic));
    await tester.settleFrames();

    // Closed, then opened again.
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await sl.reset();
      await register();
      await EasyLocalization.ensureInitialized();
    });
    addTearDown(initLocalizationForTests);
    await boot(tester, locale: null);

    final context = page(tester);
    expect(context.locale, AppLocales.arabic);
    expect(Directionality.of(context), TextDirection.rtl);
    expect(
      texts(offstage: true).where(only[AppLocales.english]!.contains),
      isEmpty,
    );
  });
}
