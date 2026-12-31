import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/launch/presentation/splash/cubit/splash_cubit.dart';
import 'package:englizia/features/launch/presentation/splash/cubit/splash_state.dart';
import 'package:englizia/features/launch/presentation/splash/widgets/store_link_field.dart';
import 'package:englizia/features/launch/presentation/update_reminder/update_reminder.dart';
import 'package:englizia/features/settings/domain/entities/app_version.dart';
import 'package:englizia/features/settings/domain/entities/version_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

const _newest = AppVersion(1, 3);

class _Splash extends MockCubit<SplashState> implements SplashCubit {}

void main() {
  setUpAll(initLocalizationForTests);

  late _Splash splash;
  late UpdateReminder reminder;
  var today = DateTime(2026, 11, 10, 9);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    reminder = UpdateReminder(
      SettingsStorageService(await SharedPreferences.getInstance()),
      now: () => today,
    );
    splash = _Splash();
    when(splash.openStore).thenAnswer((_) async {});
  });

  test('once a day, from the day it showed', () async {
    today = DateTime(2026, 11, 10, 9);
    expect(reminder.dueFor(_newest), isTrue);
    await reminder.shownFor(_newest);
    expect(reminder.dueFor(_newest), isFalse);

    today = DateTime(2026, 11, 10, 23, 59);
    expect(reminder.dueFor(_newest), isFalse);
    today = DateTime(2026, 11, 11, 0, 1);
    expect(reminder.dueFor(_newest), isTrue);
  });

  test(
    'a version newer than the one put off is offered the same day',
    () async {
      today = DateTime(2026, 11, 10, 9);
      await reminder.shownFor(_newest);
      expect(reminder.dueFor(const AppVersion(1, 4)), isTrue);
    },
  );

  Future<void> pumpHome(WidgetTester tester, UpdateNeed need) async {
    whenListen(
      splash,
      const Stream<SplashState>.empty(),
      initialState: SplashState(mode: SplashMode.done, need: need),
    );
    await _openHome(tester, splash, reminder);
  }

  testWidgets('a newer version: the sheet, and «تحديث» opens the store', (
    tester,
  ) async {
    today = DateTime(2026, 11, 10, 9);
    await pumpHome(tester, UpdateNeed.suggested);

    expect(find.text('نسخة أحدث متاحة'), findsOneWidget);
    expect(
      find.text('حدّث Engleazia لتحصل على آخر التحسينات. تقدّمك محفوظ.'),
      findsOneWidget,
    );
    await tester.tap(find.text('تحديث'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    verify(splash.openStore).called(1);
    expect(find.text('نسخة أحدث متاحة'), findsNothing);
  });

  testWidgets('«لاحقًا» puts it off until the next day', (tester) async {
    today = DateTime(2026, 11, 10, 9);
    await pumpHome(tester, UpdateNeed.suggested);
    await tester.tap(find.text('لاحقًا'));
    await tester.pump(const Duration(milliseconds: 400));
    verifyNever(splash.openStore);

    await tester.tap(find.text('home settled'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('نسخة أحدث متاحة'), findsNothing);
  });

  testWidgets('nothing newer recommended: no sheet', (tester) async {
    await pumpHome(tester, UpdateNeed.none);
    expect(find.text('نسخة أحدث متاحة'), findsNothing);
  });

  testWidgets('no store opened: the page to copy, not a dead button', (
    tester,
  ) async {
    today = DateTime(2026, 11, 10, 9);
    await pumpHome(tester, UpdateNeed.suggested);
    when(() => splash.state).thenReturn(
      SplashState(
        mode: SplashMode.done,
        need: UpdateNeed.suggested,
        storeFailed: true,
        storePage: Uri.parse('https://apps.example.com/engleazia'),
      ),
    );
    await tester.tap(find.text('تحديث'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.byType(StoreLinkField), findsOneWidget);
  });

  group('over home', () {
    late StreamController<SplashState> states;
    late ValueNotifier<bool> settled;
    late GlobalKey<NavigatorState> navigator;

    setUp(() {
      today = DateTime(2026, 11, 10, 9);
      states = StreamController<SplashState>.broadcast();
      settled = ValueNotifier(true);
      navigator = GlobalKey();
      addTearDown(states.close);
    });

    const suggested = SplashState(
      mode: SplashMode.done,
      need: UpdateNeed.suggested,
      newest: _newest,
    );

    Future<void> pumpHost(WidgetTester tester, SplashState initial) async {
      whenListen(splash, states.stream, initialState: initial);
      await tester.pumpLocalized(
        BlocProvider<SplashCubit>.value(
          value: splash,
          child: Navigator(
            key: navigator,
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => ValueListenableBuilder(
                valueListenable: settled,
                builder: (_, settled, _) => UpdateReminderHost(
                  reminder: reminder,
                  settled: settled,
                  child: const Scaffold(body: Text('home')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Finder sheet() => find.text('نسخة أحدث متاحة');

    Future<void> later(WidgetTester tester, [int ms = 400]) async {
      await tester.pump(Duration(milliseconds: ms));
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('a version recommended while the app is open is offered', (
      tester,
    ) async {
      await pumpHost(tester, const SplashState(mode: SplashMode.done));
      expect(sheet(), findsNothing);

      states.add(suggested);
      await tester.pump();
      await later(tester);
      expect(sheet(), findsOneWidget);
    });

    testWidgets('it waits for home to settle', (tester) async {
      settled.value = false;
      await pumpHost(tester, suggested);
      expect(sheet(), findsNothing);

      settled.value = true;
      await tester.pump();
      await later(tester);
      expect(sheet(), findsOneWidget);
    });

    testWidgets('covered then, it is offered on the way back', (tester) async {
      await pumpHost(tester, const SplashState(mode: SplashMode.done));
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const Text('lesson')),
        ),
      );
      await later(tester);
      states.add(suggested);
      await later(tester);
      expect(sheet(), findsNothing);

      navigator.currentState!.pop();
      await later(tester);
      // What the return celebrates comes first.
      expect(sheet(), findsNothing);
      await later(tester, 1500);
      expect(sheet(), findsOneWidget);
    });
  });

  testLayouts('the sheet fits', (tester, layout) async {
    whenListen(
      splash,
      const Stream<SplashState>.empty(),
      initialState: const SplashState(
        mode: SplashMode.done,
        need: UpdateNeed.suggested,
      ),
    );
    await _openHome(tester, splash, reminder, layout: layout);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// A settled home that asks for the reminder when tapped.
Future<void> _openHome(
  WidgetTester tester,
  SplashCubit splash,
  UpdateReminder reminder, {
  LayoutCase? layout,
}) async {
  await tester.pumpLocalized(
    BlocProvider<SplashCubit>.value(
      value: splash,
      child: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => remindToUpdate(context, reminder),
            child: const Text('home settled'),
          ),
        ),
      ),
    ),
    locale: layout?.locale ?? const Locale('ar'),
    size: layout?.size ?? defaultViewport,
    themeMode: layout?.themeMode ?? ThemeMode.light,
  );
  await tester.tap(find.text('home settled'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}
