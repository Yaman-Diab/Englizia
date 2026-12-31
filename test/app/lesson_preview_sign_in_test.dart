import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/app/app.dart';
import 'package:englizia/app/di.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/core/network/connectivity_service.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/features/account/presentation/sign_in/pages/sign_in_page.dart';
import 'package:englizia/features/home/domain/repositories/home_repository.dart';
import 'package:englizia/features/home/presentation/home/pages/home_page.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';
import 'package:englizia/features/lessons/presentation/preview/pages/lesson_preview_page.dart';
import 'package:englizia/features/onboarding/presentation/audience/pages/audience_page.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_home_repository.dart';
import '../helpers/fake_settings_repository.dart';
import '../helpers/fakes.dart';
import '../helpers/open_app.dart';
import '../helpers/platform_mocks.dart';
import '../helpers/pump_app.dart';

/// Answers no lesson, and says what was asked for.
class _Previews implements LessonPreviewRepository {
  final opened = <String>[];

  @override
  LessonPreview? get current => null;

  @override
  Stream<LessonPreview?> get changes => const Stream.empty();

  @override
  Future<Result<LessonPreview>> open(String externalId) async {
    opened.add(externalId);
    return const Err(NotFoundFailure());
  }

  @override
  void close(LessonPreview preview) {}
}

/// A lesson's preview link (N-8) through the app's own router: signing in for
/// it ends on it, whatever the account has.
void main() {
  setUpAll(initLocalizationForTests);

  late _Previews previews;

  setUp(() async {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .implicitView!;
    view
      ..physicalSize = defaultViewport
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
    mockPlatformPlugins();
    await configureDependencies();
    previews = _Previews();
    sl
      ..unregister<ConnectivityService>()
      ..registerLazySingleton<ConnectivityService>(FakeConnectivityService.new)
      ..unregister<HomeRepository>()
      ..registerLazySingleton<HomeRepository>(
        () => FakeHomeRepository(mockHome()),
      )
      ..unregister<SettingsRepository>()
      ..registerLazySingleton<SettingsRepository>(FakeSettingsRepository.new)
      ..unregister<LessonPreviewRepository>()
      ..registerLazySingleton<LessonPreviewRepository>(() => previews);
  });
  tearDown(() => sl.reset());

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpUntilLocalized();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> openLink(WidgetTester tester) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue =
        '/open/gen-a1-u03-l02';
    addTearDown(
      tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
    );
    await tester.pumpWidget(
      localizedTestRoot(locale: AppLocales.arabic, child: const App()),
    );
    await tester.pumpUntilLocalized();
    await tester.openApp();
    await settle(tester);
    expect(find.text('lesson_preview_signed_out'.tr()), findsOneWidget);
    expect(previews.opened, isEmpty);
  }

  Future<void> signIn(WidgetTester tester) async {
    tester
        .widget<SignInPage>(find.byType(SignInPage))
        .onSignedIn(
          const AuthTokens(accessToken: 'a', refreshToken: 'r', userId: 'p-1'),
          null,
          false,
        );
    await settle(tester);
  }

  testWidgets('the panel’s account comes back to the lesson by itself', (
    tester,
  ) async {
    await openLink(tester);
    await tester.tap(find.text('lesson_preview_sign_in'.tr()));
    await settle(tester);
    await signIn(tester);

    expect(find.byType(LessonPreviewPage), findsOneWidget);
    expect(previews.opened, ['gen-a1-u03-l02']);
    expect(find.byType(HomePage), findsNothing);
    expect(find.byType(AudiencePage), findsNothing);

    // Left, the app is its own again.
    await tester.tap(find.byTooltip('common_close'.tr()));
    await settle(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(LessonPreviewPage), findsNothing);
  });

  testWidgets('the link left, a later sign-in goes home', (tester) async {
    await openLink(tester);
    await tester.tap(find.text('lesson_preview_sign_in'.tr()));
    await settle(tester);
    Navigator.of(tester.element(find.byType(SignInPage))).pop();
    await settle(tester);
    await tester.tap(find.byTooltip('common_close'.tr()));
    await settle(tester);

    unawaited(
      sl<AppSessionController>().signIn(
        const AuthTokens(accessToken: 'a', refreshToken: 'r', userId: 'p-1'),
      ),
    );
    await settle(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(previews.opened, isEmpty);
  });
}
