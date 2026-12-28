import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/entities/level_end.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/pages/archipelago_page.dart';
import 'package:englizia/features/home/presentation/home/pages/home_page.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_home_repository.dart';
import 'fake_lesson_repository.dart';
import 'fake_profile_repository.dart';
import 'fakes.dart';
import 'pump_app.dart';

/// The design's morning: greeting, risk and the week read this clock.
final homeMorning = DateTime(2026, 11, 5, 10);

/// What home's taps did, for the tests to check.
final class RecordedActions {
  final lessons = <String>[];
  final units = <String>[];
  var reviews = 0;
  var placements = 0;
  var me = 0;

  /// «أكملت المستوى» opened, and what the learner chooses there.
  final levelEnds = <LevelEnd>[];
  LevelEndChoice? levelEndChoice;

  /// The freezes told on a screen of their own; null for a home without one.
  List<String>? freezes;

  HomeActions get actions => HomeActions(
    openLesson: (UnitLesson lesson, {required bool kids}) =>
        lessons.add(lesson.id),
    openUnit: units.add,
    openReview: () => reviews++,
    openPlacement: () => placements++,
    openMe: () => me++,
    joinTrack: (_) {},
    openLevelEnd: (end) async {
      levelEnds.add(end);
      return levelEndChoice;
    },
    celebrateFreeze: freezes == null
        ? null
        : (event, home) async => freezes!.add(event.id),
  );
}

/// Home's cubit over [home], loaded without its clock or connection
/// listener (no timers left behind).
Future<HomeCubit> loadedHomeCubit(
  HomeSnapshot home, {
  FakeHomeRepository? repository,
  DateTime? now,
}) async {
  final cubit = HomeCubit(
    repository ?? FakeHomeRepository(home),
    FakeProfileRepository(mockProfile()),
    FakeLessonRepository(),
    FakeConnectivityService(),
    FakeSoundPlayer(),
    now: () => now ?? homeMorning,
  );
  await cubit.refresh();
  return cubit;
}

/// [home] on the «تعلّم» tab, as the route shows it (its tab bar left out),
/// told of the pages over it as the router does.
Future<HomeCubit> pumpHome(
  WidgetTester tester,
  HomeSnapshot home, {
  Locale locale = const Locale('ar'),
  ThemeMode themeMode = ThemeMode.light,
  Size size = defaultViewport,
  RecordedActions? actions,
  FakeHomeRepository? repository,
  bool islands = false,
  DateTime? now,
}) async {
  final cubit = await loadedHomeCubit(home, repository: repository, now: now);
  addTearDown(cubit.close);
  final pages = RouteObserver<PageRoute<dynamic>>();
  await tester.pumpLocalized(
    BlocProvider.value(
      value: cubit,
      child: Scaffold(
        body: islands
            ? ArchipelagoPage(
                actions: (actions ?? RecordedActions()).actions,
                pages: pages,
              )
            : HomePage(
                actions: (actions ?? RecordedActions()).actions,
                pages: pages,
              ),
      ),
    ),
    locale: locale,
    themeMode: themeMode,
    size: size,
    navigatorObservers: [pages],
  );
  await settleHome(tester);
  return cubit;
}

/// [pumpHome] on the islands whoever learns: a grown learner's too, which the
/// page still draws (STATUS D-184).
Future<HomeCubit> pumpIslands(
  WidgetTester tester,
  HomeSnapshot home, {
  Locale locale = const Locale('ar'),
  ThemeMode themeMode = ThemeMode.light,
  Size size = defaultViewport,
  RecordedActions? actions,
  FakeHomeRepository? repository,
}) => pumpHome(
  tester,
  home,
  locale: locale,
  themeMode: themeMode,
  size: size,
  actions: actions,
  repository: repository,
  islands: true,
);

/// Lets the first layout anchor the map and the header measure itself.
Future<void> settleHome(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}
