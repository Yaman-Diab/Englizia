import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/app/app.dart';
import 'package:englizia/app/di.dart';
import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/app/shell/kid_tab_shell.dart';
import 'package:englizia/app/shell/tab_shell.dart';
import 'package:englizia/core/di/service_locator.dart';
import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/core/network/connectivity_service.dart';
import 'package:englizia/core/notifications/notification_permission.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/home/domain/repositories/home_repository.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/notifications/presentation/banner/cubit/in_app_notifications_cubit.dart';
import 'package:englizia/features/settings/domain/repositories/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../helpers/fake_home_repository.dart';
import '../helpers/fake_profile_repository.dart';
import '../helpers/fake_settings_repository.dart';
import '../helpers/fakes.dart';
import '../helpers/open_app.dart';
import '../helpers/platform_mocks.dart';
import '../helpers/pump_app.dart';

const _tick = 'HapticFeedbackType.selectionClick';

void main() {
  late List<Object?> haptics;

  setUpAll(initLocalizationForTests);

  setUp(() async {
    haptics = [];
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add(call.arguments);
            }
            return null;
          });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    addTearDown(() => AppHaptics.enabled = true);
    mockPlatformPlugins();
    await configureDependencies();
    sl
      ..unregister<ConnectivityService>()
      ..registerLazySingleton<ConnectivityService>(FakeConnectivityService.new)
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
      ..unregister<SettingsRepository>()
      ..registerLazySingleton<SettingsRepository>(FakeSettingsRepository.new);
  });
  tearDown(() => sl.reset());

  Finder tab(String label) =>
      find.descendant(of: find.byType(InkWell), matching: find.text(label));

  group('a bar', () {
    late List<Object> selected;
    setUp(() => selected = []);

    Future<void> pumpTabs(WidgetTester tester, {int badge = 0}) =>
        tester.pumpLocalized(
          BlocProvider(
            create: (_) => sl<InAppNotificationsCubit>(),
            child: TabShell(
              current: AppTab.learn,
              badges: {AppTab.practice: badge},
              onSelect: selected.add,
              child: const SizedBox.expand(),
            ),
          ),
        );

    testWidgets('ticks once, at once, for each other tab', (tester) async {
      await pumpTabs(tester);
      for (final (i, label) in ['tab_practice', 'tab_talk', 'tab_me'].indexed) {
        // No frame after the tap: the tick doesn't wait for one.
        await tester.tap(tab(label.tr()));
        expect(haptics, List.filled(i + 1, _tick));
      }
      expect(selected, [AppTab.practice, AppTab.talk, AppTab.me]);
    });

    testWidgets('is still on the open tab, and still says it was tapped', (
      tester,
    ) async {
      await pumpTabs(tester);
      await tester.tap(tab('tab_learn'.tr()));
      expect(haptics, isEmpty);
      expect(selected, [AppTab.learn]);
    });

    testWidgets('is still when drawn again', (tester) async {
      await pumpTabs(tester);
      await pumpTabs(tester, badge: 3);
      expect(find.text('3'), findsOneWidget);
      expect(haptics, isEmpty);
    });

    testWidgets('is still when a finger slides off it', (tester) async {
      await pumpTabs(tester);
      final finger = await tester.startGesture(
        tester.getCenter(tab('tab_me'.tr())),
      );
      await finger.moveBy(const Offset(0, -200));
      await finger.up();
      expect(haptics, isEmpty);
      expect(selected, isEmpty);
    });

    testWidgets('follows «الاهتزاز» in the settings', (tester) async {
      AppHaptics.enabled = false;
      await pumpTabs(tester);
      await tester.tap(tab('tab_me'.tr()));
      expect(haptics, isEmpty);
      expect(selected, [AppTab.me]);
    });

    testWidgets('of a child does the same', (tester) async {
      await tester.pumpLocalized(
        KidTabShell(
          current: KidTab.words,
          onSelect: selected.add,
          child: const SizedBox.expand(),
        ),
      );
      await tester.tap(tab('kid_words_title'.tr()));
      expect(haptics, isEmpty);
      await tester.tap(tab('tab_me'.tr()));
      expect(haptics, [_tick]);
      expect(selected, [KidTab.words, KidTab.me]);
    });
  });

  group('in the app', () {
    Future<void> openHome(WidgetTester tester) async {
      tester.setViewport(defaultViewport);
      await tester.pumpWidget(
        localizedTestRoot(locale: AppLocales.arabic, child: const App()),
      );
      await tester.pumpUntilLocalized();
      await tester.openApp();
      await sl<AppSessionController>().signIn(
        const AuthTokens(accessToken: 'a', refreshToken: 'r'),
      );
      await tester.settleFrames();
      haptics.clear();
    }

    AppTab shown(WidgetTester tester) =>
        tester.widget<TabShell>(find.byType(TabShell).last).current;

    testWidgets('a tap ticks once; a tab the app opens doesn’t', (
      tester,
    ) async {
      await openHome(tester);

      await tester.tap(tab('tab_me'.tr()));
      await tester.settleFrames();
      expect(shown(tester), AppTab.me);
      expect(haptics, [_tick]);

      GoRouter.of(
        tester.element(find.byType(TabShell).last),
      ).go(AppRoutes.practice);
      await tester.settleFrames();
      expect(shown(tester), AppTab.practice);
      expect(haptics, [_tick]);
    });

    testWidgets('going fast between tabs ticks once for each', (tester) async {
      await openHome(tester);

      // Each while the one before still slides in.
      for (final (label, now) in [
        ('tab_practice', AppTab.practice),
        ('tab_talk', AppTab.talk),
        ('tab_talk', AppTab.talk),
        ('tab_me', AppTab.me),
        ('tab_learn', AppTab.learn),
      ]) {
        await tester.tap(tab(label.tr()).last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(shown(tester), now);
      }
      expect(haptics, List.filled(4, _tick));
      await tester.settleFrames();
      expect(tester.takeException(), isNull);
    });
  });
}
