import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/features/home/data/datasources/home_mock_scenarios.dart';
import 'package:englizia/features/home/data/models/home_model.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/entities/home_moment.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/pages/archipelago_page.dart';
import 'package:englizia/features/home/presentation/home/pages/path_page.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/day_header.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/day_notice.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/back_to_lesson_button.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/stone.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/day_lines.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/level_gate.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/level_sign.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/next_bubble.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/path_lesson_card.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/path_stop.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/unit_bar.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/unit_path.dart';
import 'package:englizia/features/home/presentation/home/widgets/states/connection_strip.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_home_repository.dart';
import '../../helpers/fake_lesson_repository.dart';
import '../../helpers/fake_profile_repository.dart';
import '../../helpers/fakes.dart';
import '../../helpers/home_harness.dart';
import '../../helpers/pump_app.dart';

HomeSnapshot _home({
  HomeMockScenario scenario = HomeMockScenario.general,
  bool kids = false,
  bool emar = false,
}) => mockHome(scenario: scenario, kids: kids, emar: emar, now: homeMorning);

/// Home on unit [unit] (from 0), every lesson but its last done unless
/// [fresh].
HomeSnapshot _unitAt(int unit, {bool fresh = false}) {
  final json = mockHomeJson(now: homeMorning);
  moveCurrentUnit(json, unit);
  if (!fresh) {
    final lessons = ((json['units']! as List)[unit] as Map)['lessons'] as List;
    for (final lesson in lessons.take(lessons.length - 1)) {
      (lesson as Map<String, Object?>)['done'] = true;
    }
  }
  return HomeModel(json).toEntity();
}

Future<void> _steps(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

/// Every unit of the level done.
HomeSnapshot _levelDone() {
  final json = mockHomeJson(now: homeMorning);
  moveCurrentUnit(json, (json['units']! as List).length);
  (json['level']! as Map<String, Object?>)['completed'] = true;
  return HomeModel(json).toEntity();
}

const _second = Duration(seconds: 1);

/// Back from a lesson over home, [after] then.
Future<HomeCubit> _return(
  WidgetTester tester,
  HomeSnapshot before,
  HomeSnapshot after, {
  RecordedActions? actions,
}) async {
  final repository = FakeHomeRepository(before);
  final cubit = await pumpHome(
    tester,
    before,
    repository: repository,
    actions: actions,
  );
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  unawaited(
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
    ),
  );
  await _steps(tester, _second);
  repository.home = after;
  navigator.pop();
  await tester.pump();
  return cubit;
}

/// The stops of today's unit, or of the unit [of] (its number).
Finder _stop(int i, {int? of}) => find
    .descendant(
      of: find.byWidgetPredicate(
        (w) =>
            w is UnitPath &&
            (of == null ? w.guide != null : w.plan.unit.number == of),
        skipOffstage: false,
      ),
      matching: find.byType(PathStop, skipOffstage: false),
      skipOffstage: false,
    )
    .at(i);

StoneState _stateOf(WidgetTester tester, int i) =>
    tester.widget<PathStop>(_stop(i)).state;

Future<void> _tapStop(WidgetTester tester, int i) async {
  if (_stop(i).hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(tester.element(_stop(i)), alignment: .4);
    await tester.pump();
  }
  await tester.tap(_stop(i));
  await _steps(tester, _second);
}

BackDirection? _back(WidgetTester tester) {
  final button = find.byType(BackToLessonButton);
  return button.evaluate().isEmpty
      ? null
      : tester.widget<BackToLessonButton>(button).direction;
}

ScrollPosition _scroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

/// The path's very top, which is only guessed until it is drawn.
Future<void> _toTop(WidgetTester tester) async {
  final scroll = _scroll(tester);
  for (var i = 0; i < 20 && scroll.pixels != scroll.minScrollExtent; i++) {
    scroll.jumpTo(scroll.minScrollExtent);
    await tester.pump();
  }
}

/// The sign of the level [label].
Finder _level(String label) => find.byWidgetPredicate(
  (w) => w is LevelSign && w.level.label == label,
  skipOffstage: false,
);

/// Stop [i] of the unit [id], of any level.
Finder _stopOf(String id, int i) => find
    .descendant(
      of: find.byWidgetPredicate((w) => w is UnitPath && w.plan.unit.id == id),
      matching: find.byType(PathStop),
    )
    .at(i);

/// Up the path to stop [i] of the unit [id], which is drawn only near the view.
Future<void> _upTo(WidgetTester tester, String id, int i) async {
  final unit = find.byWidgetPredicate(
    (w) => w is UnitPath && w.plan.unit.id == id,
  );
  bool there() =>
      unit.evaluate().isNotEmpty &&
      _stopOf(id, i).hitTestable().evaluate().isNotEmpty &&
      tester.getCenter(_stopOf(id, i)).dy > 300;
  for (var k = 0; k < 40 && !there(); k++) {
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 150));
    await tester.pump();
  }
  await _steps(tester, _second);
}

void main() {
  setUpAll(initLocalizationForTests);

  testWidgets('a grown learner gets the path, a child the islands', (
    tester,
  ) async {
    await pumpHome(tester, _home());
    expect(find.byType(PathPage), findsOneWidget);
    await pumpHome(tester, _home(kids: true));
    expect(find.byType(PathPage), findsNothing);
    expect(find.byType(ArchipelagoPage), findsOneWidget);
  });

  group('every state fits', () {
    for (final scenario in HomeMockScenario.values) {
      testLayouts('$scenario', (tester, layout) async {
        await pumpHome(
          tester,
          _home(scenario: scenario),
          locale: layout.locale,
          themeMode: layout.themeMode,
          size: layout.size,
        );
        await _steps(tester, _second);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('and large text, with a card open', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpHome(tester, _home(emar: true), size: const Size(320, 568));
      expect(tester.takeException(), isNull);
      await _tapStop(tester, 3);
      expect(find.byType(PathLessonCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the path', () {
    testWidgets('opens on today\'s unit: done, current, locked', (
      tester,
    ) async {
      await pumpHome(tester, _home());
      expect(
        [for (var i = 0; i < 6; i++) _stateOf(tester, i)],
        [
          StoneState.done,
          StoneState.done,
          StoneState.done,
          StoneState.current,
          StoneState.locked,
          StoneState.locked,
        ],
      );
      final bubble = tester.getRect(find.byType(NextBubble));
      final stop = tester.getRect(_stop(3));
      expect(bubble.center.dx, moreOrLessEquals(stop.center.dx, epsilon: 1));
      expect(bubble.bottom, lessThan(stop.center.dy));
      expect(_back(tester), isNull);
    });

    for (final locale in [const Locale('ar'), const Locale('en')]) {
      testWidgets('winds to the start first in $locale', (tester) async {
        await pumpHome(tester, _home(), locale: locale);
        final first = tester.getCenter(_stop(0)).dx;
        final second = tester.getCenter(_stop(1)).dx;
        expect(second > first, locale.languageCode == 'en');
      });
    }

    testWidgets('the unit\'s name stays while its lessons are in view', (
      tester,
    ) async {
      await pumpHome(tester, _home());
      final bar = find.byType(UnitHead);
      expect(tester.widget<UnitHead>(bar).unit.number, 3);
      final top = tester.getTopLeft(bar);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await _steps(tester, _second);
      expect(tester.getTopLeft(bar), top);
    });

    testWidgets('has every unit\'s lessons, one after another', (tester) async {
      final home = _home().copyWith(past: const []);
      await pumpHome(tester, home);
      final signs = tester.widgetList<UnitSign>(
        find.byType(UnitSign, skipOffstage: false),
      );
      expect(
        [for (final sign in signs) sign.unit.number],
        [for (final unit in home.units) unit.number],
      );
      final stops = find.byType(PathStop, skipOffstage: false);
      expect(
        stops,
        findsNWidgets([for (final u in home.units) ...u.lessons].length),
      );
      var y = double.negativeInfinity;
      for (var i = 0; i < stops.evaluate().length; i++) {
        final next = tester.getCenter(stops.at(i)).dy;
        expect(next, greaterThan(y));
        y = next;
      }
      for (var i = 0; i < 6; i++) {
        expect(tester.widget<PathStop>(_stop(i, of: 1)).state, StoneState.done);
        expect(
          tester.widget<PathStop>(_stop(i, of: 4)).state,
          StoneState.locked,
        );
      }
    });

    testWidgets('another unit\'s lesson: a done one opens again, a locked one '
        'says its unit', (tester) async {
      final actions = RecordedActions();
      final home = _home();
      await pumpHome(tester, home, actions: actions);
      await Scrollable.ensureVisible(
        tester.element(_stop(1, of: 2)),
        alignment: .3,
      );
      await tester.pump();
      await tester.tap(_stop(1, of: 2));
      await _steps(tester, _second);
      await tester.tap(find.text('أعد'));
      await _steps(tester, _second);
      expect(actions.lessons, [home.units[1].lessons[1].id]);

      await Scrollable.ensureVisible(
        tester.element(_stop(1, of: 5)),
        alignment: .3,
      );
      await tester.pump();
      await tester.tap(_stop(1, of: 5));
      await _steps(tester, _second);
      final card = tester.widget<PathLessonCard>(find.byType(PathLessonCard));
      expect(card.words.action, isNull);
      expect(card.words.lock, contains('4'));
    });

    testWidgets('ends at the next level, locked till this one is done', (
      tester,
    ) async {
      await pumpHome(tester, _home());
      _scroll(tester).jumpTo(_scroll(tester).maxScrollExtent);
      await tester.pump();
      final gate = find.byType(LevelGate);
      expect(gate.hitTestable(), findsOneWidget);
      expect(
        find.descendant(of: gate, matching: find.textContaining('B1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: gate, matching: find.byType(AppButton)),
        findsNothing,
      );
    });

    testWidgets('the levels behind are over today\'s, open to go back to', (
      tester,
    ) async {
      final actions = RecordedActions();
      final home = _home();
      await pumpHome(tester, home, actions: actions);
      expect(home.past.single.level.label, 'A1');
      final last = home.past.single.units.last;
      // Up from today's lesson, over the level's own sign.
      await _upTo(tester, last.id, 3);
      expect(
        tester.widget<PathStop>(_stopOf(last.id, 3)).state,
        StoneState.done,
      );
      expect(
        tester.getCenter(_stopOf(last.id, 3)).dy,
        lessThan(tester.getCenter(_level('A2')).dy),
      );
      await tester.tap(_stopOf(last.id, 3));
      await _steps(tester, _second);
      await tester.tap(find.text('أعد'));
      await _steps(tester, _second);
      expect(actions.lessons, [last.lessons[3].id]);

      await _toTop(tester);
      expect(_level('A1').hitTestable(), findsOneWidget);
      expect(tester.widget<LevelSign>(_level('A1')).place, LevelPlace.done);
      await tester.tap(find.text(home.past.single.units.first.title));
      await _steps(tester, _second);
      expect(actions.units, [home.past.single.units.first.id]);
    });

    testWidgets('a level begun after the ones behind it leaves them open', (
      tester,
    ) async {
      final json = mockHomeJson(now: homeMorning);
      for (final level
          in (json['past']! as List).cast<Map<String, Object?>>()) {
        for (final unit
            in (level['units']! as List).cast<Map<Object?, Object?>>()) {
          unit['status'] = 'locked';
          for (final lesson in unit['lessons']! as List) {
            (lesson as Map)['done'] = false;
          }
        }
      }
      final skipped = HomeModel(json).toEntity();
      await pumpHome(tester, skipped);
      await _toTop(tester);
      expect(tester.widget<LevelSign>(_level('A1')).place, LevelPlace.open);
      final first = skipped.past.single.units.first;
      expect(first.status, UnitLessonStatus.open);
      await tester.tap(_stopOf(first.id, 0));
      await _steps(tester, _second);
      final card = tester.widget<PathLessonCard>(find.byType(PathLessonCard));
      expect(card.words.lock, isNull);
      expect(card.words.action, 'unit_start'.tr());
    });

    testWidgets('a card under a level behind leaves its stop where it is', (
      tester,
    ) async {
      final home = _home();
      await pumpHome(tester, home, size: const Size(390, 1200));
      final last = home.past.single.units.last;
      final stop = _stopOf(last.id, last.lessons.length - 1);
      await _upTo(tester, last.id, last.lessons.length - 1);
      final at = tester.getCenter(stop);
      await tester.tap(stop);
      await _steps(tester, _second);
      expect(find.byType(PathLessonCard), findsOneWidget);
      expect((tester.getCenter(stop) - at).distance, lessThan(1));
    });

    testWidgets('the levels after the next are locked, each by the one '
        'before', (tester) async {
      await pumpHome(tester, _home());
      _scroll(tester).jumpTo(_scroll(tester).maxScrollExtent);
      await tester.pump();
      final sign = _level('B2');
      expect(sign.hitTestable(), findsOneWidget);
      expect(tester.widget<LevelSign>(sign).place, LevelPlace.locked);
      expect(
        find.descendant(
          of: sign,
          matching: find.text('home_gate_locked'.tr(args: ['B1'])),
        ),
        findsOneWidget,
      );
      expect(find.text('home_gate_locked'.tr(args: ['A2'])), findsOneWidget);
    });

    testWidgets('a finished level opens at the way to the next', (
      tester,
    ) async {
      final repository = FakeHomeRepository(_levelDone());
      await pumpHome(tester, _levelDone(), repository: repository);
      await _steps(tester, _second);
      final go = find.descendant(
        of: find.byType(LevelGate),
        matching: find.byType(AppButton),
      );
      expect(go.hitTestable(), findsOneWidget);
      final before = repository.fetches;
      await tester.tap(go);
      await _steps(tester, _second);
      expect(repository.fetches, before + 1);
    });

    testWidgets('the back button returns to today\'s lesson', (tester) async {
      await pumpHome(tester, _home());
      final at = _scroll(tester).pixels;
      _scroll(tester).jumpTo(at + 900);
      await _steps(tester, _second);
      expect(_back(tester), BackDirection.up);
      await tester.tap(find.byType(BackToLessonButton));
      await _steps(tester, _second * 2);
      expect(_scroll(tester).pixels, moreOrLessEquals(at, epsilon: 1));
      expect(_back(tester), isNull);
    });

    testWidgets('a pull asks the server again, and a failure says so', (
      tester,
    ) async {
      final repository = FakeHomeRepository(_home());
      await pumpHome(tester, _home(), repository: repository);
      final before = repository.fetches;
      repository.failure = null;
      await _toTop(tester);
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      await _steps(tester, _second * 2);
      expect(repository.fetches, before + 1);
    });

    testWidgets('offline: the strip, and a cloud on what isn\'t kept', (
      tester,
    ) async {
      final cubit = HomeCubit(
        FakeHomeRepository(
          null,
          failure: const NetworkFailure(),
          kept: _home(),
        ),
        FakeProfileRepository(mockProfile()),
        FakeLessonRepository(),
        FakeConnectivityService(),
        FakeSoundPlayer(),
        now: () => homeMorning,
      );
      await tester.pumpLocalized(
        BlocProvider.value(
          value: cubit,
          child: Scaffold(
            body: PathPage(
              actions: RecordedActions().actions,
              pages: RouteObserver<PageRoute<dynamic>>(),
            ),
          ),
        ),
      );
      unawaited(cubit.start());
      await settleHome(tester);
      await _steps(tester, _second * 2);
      expect(find.byType(ConnectionStrip), findsOneWidget);
      expect(tester.widget<PathStop>(_stop(0)).offline, isTrue);
      expect(tester.widget<PathStop>(_stop(3)).offline, isFalse);
      await tester.pumpWidget(const SizedBox());
      await cubit.close();
    });
  });

  group('its taps', () {
    testWidgets('«تابع» opens today\'s lesson', (tester) async {
      final actions = RecordedActions();
      await pumpHome(tester, _home(), actions: actions);
      await tester.tap(find.byType(NextBubble));
      await _steps(tester, _second);
      expect(actions.lessons, [_home().currentUnit!.lessons[3].id]);
    });

    testWidgets('the current stop opens its card, whose button goes', (
      tester,
    ) async {
      final actions = RecordedActions();
      await pumpHome(
        tester,
        _home(scenario: HomeMockScenario.partial),
        actions: actions,
      );
      await _tapStop(tester, 3);
      expect(actions.lessons, isEmpty);
      expect(find.byType(NextBubble), findsNothing);
      final card = tester.widget<PathLessonCard>(find.byType(PathLessonCard));
      expect(card.strong, isTrue);
      expect(card.words.meta, contains('3'), reason: 'left at question 3');
      expect(
        tester.getRect(find.byType(PathLessonCard)).bottom,
        lessThanOrEqualTo(defaultViewport.height),
      );
      await tester.tap(find.text(card.words.action!));
      await _steps(tester, _second);
      expect(actions.lessons, hasLength(1));
      expect(find.byType(PathLessonCard), findsNothing);
    });

    testWidgets('a done one can be done again, a locked one says when', (
      tester,
    ) async {
      final actions = RecordedActions();
      await pumpHome(tester, _home(), actions: actions);
      await _tapStop(tester, 1);
      await tester.tap(find.text('أعد'));
      await _steps(tester, _second);
      expect(actions.lessons, [_home().currentUnit!.lessons[1].id]);

      await _tapStop(tester, 4);
      final card = tester.widget<PathLessonCard>(find.byType(PathLessonCard));
      expect(card.words.action, isNull);
      expect(card.words.lock, contains(_home().currentUnit!.lessons[3].title));
    });

    testWidgets('a second tap, a tap beside it and Back close a card', (
      tester,
    ) async {
      await pumpHome(tester, _home());
      await _tapStop(tester, 1);
      expect(find.byType(PathLessonCard), findsOneWidget);
      await _tapStop(tester, 1);
      expect(find.byType(PathLessonCard), findsNothing);

      await _tapStop(tester, 1);
      await tester.tapAt(
        tester.getBottomLeft(find.byType(PathLessonCard)) + const Offset(4, 30),
      );
      await _steps(tester, _second);
      expect(find.byType(PathLessonCard), findsNothing);

      await _tapStop(tester, 1);
      await tester.binding.handlePopRoute();
      await _steps(tester, _second);
      expect(find.byType(PathLessonCard), findsNothing);
      expect(find.byType(PathPage), findsOneWidget);
    });

    testWidgets('a review that comes first stands before the lesson', (
      tester,
    ) async {
      final home = _home(scenario: HomeMockScenario.welcomeBack);
      expect(HomeRules.reviewFirst(home), isTrue);
      final actions = RecordedActions();
      await pumpHome(tester, home, actions: actions);
      final current = tester
          .widgetList<PathStop>(find.byType(PathStop))
          .toList()
          .indexWhere((stop) => stop.state == StoneState.current);
      await tester.tap(find.byType(NextBubble));
      await _steps(tester, _second);
      expect(actions.reviews, 1);
      expect(actions.lessons, isEmpty);

      await tester.ensureVisible(_stop(current + 1));
      await tester.pump();
      await _tapStop(tester, current + 1);
      final card = tester.widget<PathLessonCard>(find.byType(PathLessonCard));
      expect(card.words.action, isNull, reason: 'the review first');
      expect(card.words.lock, isNotNull);
    });

    testWidgets('a unit\'s bar opens it; its end lists the units', (
      tester,
    ) async {
      final actions = RecordedActions();
      await pumpHome(tester, _home(), actions: actions);
      await tester.tap(
        find.descendant(
          of: find.byType(UnitHead),
          matching: find.text(_home().currentUnit!.title),
        ),
      );
      await _steps(tester, _second);
      expect(actions.units, [_home().currentUnit!.id]);

      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is AppIconView && w.icon == AppIcon.list,
        ),
      );
      await _steps(tester, _second);
      expect(find.byType(BottomSheet), findsOneWidget);
    });

    testWidgets('a locked unit previews', (tester) async {
      await pumpHome(tester, _home(), size: const Size(375, 1400));
      await tester.tap(
        find.byWidgetPredicate((w) => w is UnitSign && w.unit.number == 4),
      );
      await _steps(tester, _second);
      expect(find.byType(BottomSheet), findsOneWidget);
    });
  });

  group('the day', () {
    testWidgets('an ordinary day has the review and no greeting', (
      tester,
    ) async {
      final actions = RecordedActions();
      await pumpHome(tester, _home(), actions: actions);
      expect(find.byType(DayStatusLine), findsNothing);
      await tester.tap(find.byType(ReviewLine));
      expect(actions.reviews, 1);
    });

    testWidgets('the first day greets, a notice takes the greeting\'s place', (
      tester,
    ) async {
      await pumpHome(tester, _home(scenario: HomeMockScenario.firstDay));
      expect(find.byType(DayStatusLine), findsOneWidget);
      await pumpHome(tester, _home(scenario: HomeMockScenario.levelCheck));
      expect(find.byType(DayNotice), findsOneWidget);
      expect(find.byType(DayStatusLine), findsNothing);
    });
  });

  testWidgets('an evening with the streak still open warns', (tester) async {
    final evening = homeMorning.add(const Duration(hours: 11));
    await pumpHome(
      tester,
      mockHome(scenario: HomeMockScenario.atRisk, now: evening),
      now: evening,
    );
    expect(find.byType(RiskLine), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('back from a lesson', () {
    testWidgets('it turns done and the next takes its place', (tester) async {
      final cubit = await _return(
        tester,
        _home(),
        mockHomeAfterLesson(now: homeMorning),
      );
      await _steps(tester, const Duration(milliseconds: 100));
      expect(cubit.state.moment, isA<LessonDoneMoment>());
      expect(_stateOf(tester, 3), StoneState.current, reason: 'not yet');
      await _steps(tester, _second * 4);
      expect(cubit.state.moment, isNull, reason: 'played');
      expect(_stateOf(tester, 3), StoneState.done);
      expect(_stateOf(tester, 4), StoneState.current);
      final bubble = tester.getRect(find.byType(NextBubble));
      expect(bubble.top, greaterThan(0));
      expect(bubble.bottom, lessThan(defaultViewport.height));
    });

    testWidgets('the unit\'s last one: the next unit opens', (tester) async {
      final cubit = await _return(tester, _unitAt(2), _unitAt(3, fresh: true));
      await _steps(tester, const Duration(milliseconds: 100));
      expect(cubit.state.moment, isA<UnitDoneMoment>());
      final bar = find.byType(UnitHead);
      expect(tester.widget<UnitHead>(bar).unit.number, 3, reason: 'not yet');
      await _steps(tester, _second * 5);
      expect(cubit.state.moment, isNull);
      expect(tester.widget<UnitHead>(bar).unit.number, 4);
      expect(_stateOf(tester, 0), StoneState.current);
      expect(find.byType(NextBubble).hitTestable(), findsOneWidget);
    });

    testWidgets('leaving while it plays breaks nothing', (tester) async {
      await _return(tester, _home(), mockHomeAfterLesson(now: homeMorning));
      await _steps(tester, const Duration(milliseconds: 700));
      await tester.pumpWidget(const SizedBox());
      await _steps(tester, _second * 3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('under reduce motion it is there at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final cubit = await _return(
        tester,
        _home(),
        mockHomeAfterLesson(now: homeMorning),
      );
      await _steps(tester, const Duration(milliseconds: 200));
      expect(cubit.state.moment, isNull);
      expect(_stateOf(tester, 4), StoneState.current);
    });
  });

  testWidgets('meets the tap target and label guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpHome(tester, _home(emar: true));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await _tapStop(tester, 3);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });
}
