import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_error_codes.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/learner_day_interceptor.dart';
import 'package:englizia/core/progress/learner_day.dart';
import 'package:englizia/core/progress/level_features.dart';
import 'package:englizia/features/home/data/datasources/home_remote_data_source.dart';
import 'package:englizia/features/home/data/models/home_model.dart';
import 'package:englizia/features/home/data/models/server_home.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/lessons/data/datasources/unit_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/server_unit.dart';
import 'package:englizia/features/lessons/data/models/unit_plan_model.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';

/// The dev server's own answers (`test/fixtures/api`).
Object? _body(String name) =>
    jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync());

Map<String, Object?> _data(String name) =>
    asJsonMap(ApiClient.unwrap(_body(name)));

List<Map<String, Object?>> _enrollments() => [
  for (final item in _data('app_enrollments_one').readList('items')!)
    asJsonMap(item),
];

const _track = '01a1f24f-ea3e-7693-b3a7-a60061ac9a53';
const _unit1 = '01a1f24f-eda5-7458-8d96-85170e60ccd1';
const _unit2 = '01a1f24f-f52a-7be8-b2e8-eacf638e789f';
const _lesson1 = '01a1f24f-eec9-7d31-8c4b-624e894c7858';
const _lesson2 = '01a1f24f-f304-732f-bcc9-59276e455482';

/// The kids' map with the first unit's first two lessons played: 7 of 10
/// right the first time (3.5 stars), then all 4 (5 stars).
void _played(Map<String, Object?> map) {
  final lessons =
      (map['units']! as List).cast<Map<String, Object?>>()[0]['lessons']!
          as List;
  for (final (i, best) in [(7, 10), (4, 4)].indexed) {
    (lessons[i] as Map<String, Object?>)
      ..['state'] = 'completed'
      ..['best'] = {'firstTryCorrect': best.$1, 'questionCount': best.$2};
  }
}

HomeSnapshot _home({
  String map = 'app_map_in_progress',
  void Function(Map<String, Object?> map)? change,
  List<Map<String, Object?>>? enrollments,
  Map<String, Object?>? placement,
  Map<String, Object?>? review,
  Map<String, Object?>? summary,
  Map<String, Object?>? profile,
}) {
  final json = _data(map);
  change?.call(json);
  return HomeModel(
    homeFromServer(
      me: _data('app_me_guest'),
      enrollments: enrollments ?? _enrollments(),
      map: json,
      placement: placement,
      review: review,
      summary: summary,
      profile: profile,
    ),
  ).toEntity();
}

void main() {
  group('home from the server’s map', () {
    test(
      'a kids’ map: units say their names, lessons show pictures (N-32)',
      () {
        final home = _home(map: 'app_map_kids');
        final animals = home.currentUnit!;

        expect(
          animals.titleAudioUrl,
          endsWith('/01a277bc-98d7-774f-bab3-9f47e6a156d7.mp3'),
        );
        expect(
          home.units[1].titleAudioUrl,
          endsWith('/01a277bc-9dd6-7f2c-82d5-5d7505e105e2.mp3'),
        );
        expect(
          animals.lessons.map((l) => l.base.imageUrl),
          everyElement(isNotNull),
        );
        // «درسك التالي» is the map's next lesson, with its picture.
        final next = animals.lessons[animals.currentLesson];
        expect(next.id, _data('app_map_kids')['nextLessonId']);
        expect(
          next.base.imageUrl,
          endsWith('/01a277bc-9b35-703e-85e8-323bb241e74e.webp'),
        );
      },
    );

    test('a learner’s map shows neither, though the server sends them', () {
      final home = _home(
        change: (map) {
          for (final unit in mapUnits(map)) {
            unit['nameAudioUrl'] = 'https://example.com/name.mp3';
            for (final lesson in unit['lessons']! as List) {
              (lesson as Map<String, Object?>)['pictureUrl'] =
                  'https://example.com/picture.webp';
            }
          }
        },
      );

      expect(home.units.map((u) => u.titleAudioUrl), everyElement(isNull));
      expect(
        home.currentUnit!.lessons.map((l) => l.base.imageUrl),
        everyElement(isNull),
      );
    });

    test('a kids’ unit’s stars: its lessons’ over all of them (B-36)', () {
      final home = _home(map: 'app_map_kids', change: _played);

      // (7 + 10 + 0) ~/ 3 = 5 halves: two stars and a half.
      expect(home.units.map((u) => u.starHalves), [5, 0]);
      expect(
        _home().units.map((u) => u.starHalves),
        everyElement(isNull),
        reason: 'stars are a child’s only',
      );
    });

    test('the learner, the track and the level', () {
      final home = _home();

      expect(home.learner.name, _data('app_me_guest')['displayName']);
      expect(home.learner.signIn, isNull, reason: 'a guest');
      expect(home.learner.lessonsDone, 1);
      expect(home.enrollment.id, _track);
      expect(home.enrollment.trackId, _track);
      expect(home.enrollment.title, 'الإنجليزية العامة (تجريبي)');
      expect(home.enrollment.audience, TrackAudience.self);
      expect(home.enrollment.kidsMode, isFalse);
      expect(home.enrollment.ordered, isTrue);
      expect(home.enrollment.levelLabel, HomeLevelLabel.level);
      expect(home.level.label, 'A1');
      expect(home.level.name, 'المبتدئ', reason: 'its code isn’t said twice');
      expect(home.level.cefr, HomeCefr.a1);
      expect(home.level.completed, isFalse);
      expect(home.level.next, isNull);
    });

    test('the next level, named before the learner gets there', () {
      final next = _home(map: 'app_map_with_next_level').level.next!;

      expect(next.id, '01a1f24f-ebef-7519-a415-a3b0ad9a3450');
      expect(next.label, 'A2');
      expect(next.name, 'ما قبل المتوسط');
      expect(next.cefr, HomeCefr.a2);
      expect(_home().level.next, isNull, reason: 'none after the last');
    });

    test('what the server doesn’t say yet is left out', () {
      final home = _home();

      expect(home.week, isNull);
      expect(home.streak, isNull);
      expect(home.review, isNull);
      expect(home.events, isEmpty);
      expect(home.cards.placementMinutes, isNull);
      expect(home.cards.levelCheckLessonId, isNull);
      expect(home.v01, isTrue);
    });

    test('the units in order: the one in hand, then the locked one', () {
      final home = _home();

      expect(home.units.map((u) => (u.id, u.number, u.status)), [
        (_unit1, 1, UnitLessonStatus.current),
        (_unit2, 2, UnitLessonStatus.locked),
      ]);
      final first = home.units.first;
      expect(first.title, 'التعريف بالنفس');
      expect(first.titleEn, 'About me');
      expect(first.coverUrl, endsWith('.webp'));
      expect(first.lockedBy, isNull);
      expect(home.units.last.lockedBy?.id, _unit1);
      expect(home.units.last.lockedBy?.number, 1);
    });

    test('the unit in hand has its lessons, done or not', () {
      final lessons = _home().units.first.lessons;

      expect(lessons.map((l) => (l.base.id, l.base.done)), [
        (_lesson1, true),
        (_lesson2, false),
      ]);
      expect(lessons.first.base.kind, LessonKind.grammarVideo);
      expect(lessons.first.base.title, 'الفعل to be: am وis وare');
      expect(lessons.first.base.minutes, 8);
    });

    test('a new learner starts at the first lesson of the first unit', () {
      final home = _home(map: 'app_map_new_learner');

      expect(home.learner.lessonsDone, 0);
      expect(home.units.first.status, UnitLessonStatus.current);
      expect(home.units.first.lessons.every((l) => !l.base.done), isTrue);
    });

    test('a locked unit shows what it holds, without being fetched', () {
      final preview = _home().units.last.preview!;

      expect(preview.lessons.map((l) => l.title), [
        'الجمع بإضافة s',
        'this وthese',
      ]);
      expect(preview.lessons.first.kind, LessonKind.grammarVideo);
      expect(preview.lessons.first.minutes, 8);
    });

    test('every unit finished ends the level', () {
      final home = _home(
        change: (map) {
          map['nextLessonId'] = null;
          for (final unit in map.readList('units')!) {
            asJsonMap(unit)['state'] = 'completed';
          }
        },
      );

      expect(home.level.completed, isTrue);
      expect(
        home.units.every((u) => u.status == UnitLessonStatus.done),
        isTrue,
      );
    });

    test('a track open all at once locks nothing', () {
      final home = _home(
        change: (map) {
          map['unlockMode'] = 'all_open';
          asJsonMap(map.readList('units')!.last)['state'] = 'unlocked';
        },
      );

      expect(home.enrollment.ordered, isFalse);
      expect(home.units.last.status, UnitLessonStatus.open);
      expect(home.units.last.lockedBy, isNull);
    });

    test('the joined tracks, the active one with its unit', () {
      final track = _home().enrollments.single;

      expect(track.enrollmentId, _track);
      expect(track.trackId, _track);
      expect(track.title, 'الإنجليزية العامة (تجريبي)');
      expect(track.levelLabel, 'A1');
      expect(track.levelName, 'المبتدئ');
      expect(track.unit, 1);
      expect(track.units, 2);
      expect(track.active, isTrue);
      expect(track.unitCoverUrl, _home().units.first.coverUrl);
    });

    Map<String, Object?> enrollment(void Function(Map<String, Object?>) to) {
      final one = _enrollments().single;
      to(one);
      return one;
    }

    test('whose track it is, as the track says', () {
      HomeSnapshot as(String audience) => _home(
        enrollments: [
          enrollment(
            (e) => asJsonMap(e['track'])['onboardingAudience'] = audience,
          ),
        ],
      );

      expect(_home().enrollment.audience, TrackAudience.self, reason: 'adult');
      expect(as('child').enrollment.audience, TrackAudience.child);
      expect(
        as('school_student').enrollment.audience,
        TrackAudience.schoolStudent,
      );
    });

    test('a track that doesn\u2019t say: read from what it carries', () {
      void unsaid(Map<String, Object?> e) =>
          asJsonMap(e['track']).remove('onboardingAudience');
      final child = _home(
        enrollments: [
          enrollment((e) {
            unsaid(e);
            e['child'] = {'name': 'Child', 'age': 7};
          }),
        ],
      );
      final school = _home(
        enrollments: [
          enrollment((e) {
            unsaid(e);
            asJsonMap(e['track'])['levelLabel'] = 'grade';
          }),
        ],
      );

      expect(child.enrollment.audience, TrackAudience.child);
      expect(school.enrollment.audience, TrackAudience.schoolStudent);
    });

    test('the active track\u2019s cover is the enrollment\u2019s own', () {
      final track = _home(
        enrollments: [
          enrollment((e) => e['unitCoverUrl'] = 'https://example.com/u.webp'),
        ],
      ).enrollments.single;

      expect(track.unitCoverUrl, 'https://example.com/u.webp');
    });

    test('a test put off shows its card, with how long it takes', () {
      final pending = _enrollments().single..['placementPending'] = true;

      final home = _home(
        enrollments: [pending],
        placement: _data('app_placement_available'),
      );

      // 675 and 875 seconds.
      expect(home.cards.placementMinutes, (min: 12, max: 15));
      expect(
        _home(enrollments: [pending]).cards.placementMinutes,
        isNull,
        reason: 'no state, no card',
      );
    });
  });

  group('today and the week, as the dev server answered (2026-12-03)', () {
    test('the week from Saturday, each day’s whole minutes, today among '
        'them, against the goal', () {
      final week = _home(summary: _data('app_progress_summary')).week!;

      expect(week.goalMinutes, 10);
      expect(week.days, hasLength(7));
      expect(week.days.first.date, DateTime(2026, 11, 28), reason: 'Saturday');
      expect(week.today, 5, reason: '2026-12-03');
      // 40 seconds the day before, 3816 today.
      expect(week.days[4].minutes, 0);
      expect(week.days[5].minutes, 63);
      expect(week.goalDays, 1);
    });

    test('the streak with its freezes, as the dev server answered '
        '(2026-12-04): the flame shows', () {
      final home = _home(summary: _data('app_progress_summary_streak'));

      final streak = home.streak!;
      expect((streak.current, streak.longest), (1, 1));
      expect((streak.freezes, streak.maxFreezes), (1, 3));
      expect(streak.nextFreezeWeekday, DateTime.saturday, reason: '12-05');
      expect(home.events, isEmpty, reason: 'nothing happened to it');
    });

    test('a freeze used, or the streak broken, is a notice known by its '
        'kind and its day, so one shown isn’t shown again', () {
      Map<String, Object?> summary(Map<String, Object?> event) {
        final json = _data('app_progress_summary_streak');
        (json['streak']! as Map<String, Object?>)['lastEvent'] = event;
        return json;
      }

      final used = _home(
        summary: summary({
          'type': 'freeze_used',
          'localDate': '2026-12-03',
          'count': 12,
          'brokenLength': null,
        }),
      ).events.single;
      expect(used.id, 'freeze_used:2026-12-03');
      expect(used.kind, HomeEventKind.freezeUsed);
      expect(used.on, DateTime(2026, 12, 3));
      // `count` is the frozen days in a row: the streak kept is the streak.
      expect((used.streak, used.freezesLeft), (1, 1));

      final broken = _home(
        summary: summary({
          'type': 'broken',
          'localDate': '2026-12-04',
          'count': null,
          'brokenLength': 9,
        }),
      ).events.single;
      expect(broken.id, 'broken:2026-12-04');
      expect(broken.kind, HomeEventKind.streakBroken);
      expect(broken.streak, 9);

      expect(
        _home(
          summary: summary({
            'type': 'something new',
            'localDate': '2026-12-04',
          }),
        ).events,
        isEmpty,
      );
    });

    test('back after a while: three days or more since the last day with '
        'learning, once the summary says it', () {
      Map<String, Object?> summary(String? last) =>
          _data('app_progress_summary_streak')..['lastActiveOn'] = last;

      expect(_home(summary: summary(null)).learner.welcomeBack, isFalse);
      expect(
        _home(summary: summary('2026-12-03')).learner.welcomeBack,
        isFalse,
      );
      expect(
        _home(summary: summary('2026-12-02')).learner.welcomeBack,
        isFalse,
        reason: 'two days',
      );
      expect(_home(summary: summary('2026-12-01')).learner.welcomeBack, isTrue);
      expect(_home().learner.welcomeBack, isFalse);
    });

    test('the dev server’s `lastActiveOn` (2026-12-06): learning yesterday '
        'is no return, and three days before today is', () {
      final summary = _data('app_progress_summary_last_active');
      expect(summary['lastActiveOn'], '2026-12-05');

      expect(_home(summary: summary).learner.welcomeBack, isFalse);
      expect(
        _home(
          summary: {...summary, 'lastActiveOn': '2026-12-03'},
        ).learner.welcomeBack,
        isTrue,
      );
    });

    test('a frozen day of the week is one', () {
      final json = _data('app_progress_summary_streak');
      final days = (json['week']! as Map<String, Object?>)['days']! as List;
      (days[3] as Map<String, Object?>)['frozen'] = true;

      final week = _home(summary: json).week!;

      expect(week.days[3].frozen, isTrue);
      expect(week.days[4].frozen, isFalse);
    });

    test('every lesson done is the profile’s count, in every level; this '
        'level’s without it', () {
      expect(_home().learner.lessonsDone, 1);
      expect(
        _home(profile: _data('app_me_profile_streak')).learner.lessonsDone,
        2,
      );
    });

    test('a child’s stars are their points', () {
      final summary = _data('app_progress_summary_streak');
      (summary['points']! as Map<String, Object?>)['total'] = 37;

      expect(_home(summary: summary).learner.stars, isNull);
      expect(
        _home(
          summary: summary,
          change: (map) => map['kidsMode'] = true,
        ).learner.stars,
        37,
      );
    });

    test('home draws its ring by it, with no flame while the server says '
        'no streak', () {
      final home = _home(summary: _data('app_progress_summary'));

      expect(home.v01, isFalse);
      expect(home.streak, isNull);
      expect(home.todayMinutes, 63);
      expect(HomeRules.status(home).kind, HomeStatusKind.goalReached);
      expect(HomeRules.atRisk(home, DateTime(2026, 12, 3, 20)), isFalse);
    });

    test('nothing learned yet: the minutes left to the goal', () {
      final home = _home(summary: _data('app_progress_summary_empty'));

      expect(home.todayMinutes, 0);
      expect(HomeRules.status(home), (
        kind: HomeStatusKind.minutesLeft,
        minutesLeft: 10,
      ));
    });

    test('without it, the frame with no ring', () {
      expect(_home().v01, isTrue);
    });
  });

  group('what is due for review, as the dev server answered (2026-12-01)', () {
    test('the words and the concepts due today, with the server’s '
        'minutes for both', () {
      final home = _home(review: _data('app_review_today'));

      expect(
        home.review,
        const HomeReview(wordsDue: 4, conceptsDue: 2, minutes: 3),
      );
      expect(home.review!.total, 6);
    });

    test('concepts alone are a review too; nothing due is none', () {
      expect(
        _home(review: _data('app_review_today_concepts')).review,
        const HomeReview(wordsDue: 0, conceptsDue: 2, minutes: 2),
      );
      expect(_home(review: _data('app_review_today_none')).review, isNull);
    });

    test('a child has none', () {
      final home = _home(
        review: _data('app_review_today'),
        change: (map) => map['kidsMode'] = true,
      );

      expect(home.review, isNull);
    });

    test('the box and the badge’s count show in the frame the server '
        'gives, with no week and no streak', () {
      final home = _home(review: _data('app_review_today'));

      expect(home.v01, isTrue);
      expect(HomeRules.reviewBox(home), isTrue);
      expect(HomeRules.reviewFirst(home), isFalse);
    });
  });

  group('a level suggested on the map (the dev server’s maps)', () {
    test('up, after a first try passed well', () {
      final suggestion = _home(
        map: 'app_map_test_passed_level_check',
      ).cards.levelSuggestion!;

      expect(suggestion.up, isTrue);
      expect(suggestion.percent, 100);
      expect(suggestion.level.label, 'A1');
      expect(suggestion.suggested.label, 'A2');
    });

    test('down, after a first try failed badly', () {
      final suggestion = _home(
        map: 'app_map_test_cooldown_level_check',
      ).cards.levelSuggestion!;

      expect(suggestion.up, isFalse);
      expect(suggestion.percent, 16);
      expect(suggestion.level.label, 'A2');
      expect(suggestion.suggested.label, 'A1');
    });

    test('none with no check', () {
      expect(_home(map: 'app_map_test_locked').cards.levelSuggestion, isNull);
    });
  });

  group('a unit from the map', () {
    UnitPlan unit(String id, {String map = 'app_map_in_progress'}) =>
        UnitPlanModel(unitFromMap(_data(map), id)!).toEntity();

    test(
      'a kids’ unit: the dev server’s kids’ track, its lessons in order',
      () {
        final animals = unit(
          '01a1f250-15db-7d0d-a61e-be2b3daf4ac9',
          map: 'app_map_kids',
        );

        expect(animals.kids, isTrue);
        expect(animals.title, 'الحيوانات');
        expect(animals.ordered, isTrue);
        expect(animals.lessons.map((l) => (l.kind, l.done)), [
          (LessonKind.grammarVideo, false),
          (LessonKind.grammarVideo, false),
          (LessonKind.grammarVideo, false),
        ]);
      },
    );

    test('a kids’ unit: each lesson’s stars from its best run', () {
      final map = _data('app_map_kids');
      _played(map);
      final animals = UnitPlanModel(
        unitFromMap(map, '01a1f250-15db-7d0d-a61e-be2b3daf4ac9')!,
      ).toEntity();

      expect(animals.lessons.map((l) => (l.done, l.starHalves)), [
        (true, 7),
        (true, 10),
        (false, 0),
      ]);
    });

    test('a kids’ unit says its name and shows its lessons’ pictures', () {
      final animals = unit(
        '01a1f250-15db-7d0d-a61e-be2b3daf4ac9',
        map: 'app_map_kids',
      );

      expect(
        animals.titleAudioUrl,
        endsWith('/01a277bc-98d7-774f-bab3-9f47e6a156d7.mp3'),
      );
      expect(animals.lessons.map((l) => l.imageUrl?.split('/').last), [
        '01a277bc-9b35-703e-85e8-323bb241e74e.webp',
        '01a277bc-9d10-7739-b9d4-148e0e2334ae.webp',
        '01a277bc-9d63-7de7-aa60-23566d26bd94.webp',
      ]);
      expect(unit(_unit1).titleAudioUrl, isNull);
      expect(unit(_unit1).lessons.map((l) => l.imageUrl), everyElement(isNull));
    });

    test('its place, its grammar and its lessons', () {
      final first = unit(_unit1);

      expect(first.number, 1);
      expect(first.title, 'التعريف بالنفس');
      expect(first.levelLabel, 'A1');
      expect(first.coverUrl, endsWith('.webp'));
      expect(first.ordered, isTrue);
      expect(first.kids, isFalse);
      expect(first.concepts.first, 'الفعل to be: am وis وare');
      expect(first.concepts, hasLength(4));
      expect(first.lessons.map((l) => (l.id, l.done)), [
        (_lesson1, true),
        (_lesson2, false),
      ]);
      expect(first.lockedBy, isNull);
      expect(first.next?.id, _unit2);
      expect(first.next?.number, 2);
    });

    test('its test is its last stone, done once passed (the dev server’s '
        'maps)', () {
      const test = '01a21630-cb90-7442-b2d2-efca81dc5f2b';
      final locked = unit(_unit1, map: 'app_map_test_locked');
      final passed = unit(_unit1, map: 'app_map_test_passed_level_check');
      final waiting = unit(
        '01a1f24f-ffab-77b3-bcf3-ff116434a658',
        map: 'app_map_test_cooldown_level_check',
      );

      expect(locked.lessons.map((l) => (l.id, l.done)), [
        (_lesson1, false),
        (_lesson2, false),
        (test, false),
      ]);
      expect(passed.lessons.last.id, test);
      expect(passed.lessons.every((l) => l.done), isTrue);
      expect(waiting.lessons.map((l) => l.done), [true, true, false]);
      // Home's island has the same stones.
      final island = _home(map: 'app_map_test_locked').currentUnit!;
      expect(island.lessons.last.id, test);
      expect(island.lessons.last.kind, LessonKind.unitReview);
    });

    test('a conversation lesson is its own scenario, with the assistant '
        'where the level has it on', () {
      Map<String, Object?> map({required bool ai}) {
        final map = _data('app_map_in_progress');
        final unit = asJsonMap(map.readList('units')!.first);
        asJsonMap(unit.readList('lessons')!.last)['type'] = 'conversation';
        map['features'] = {'aiConversation': ai};
        return map;
      }

      for (final ai in [true, false]) {
        final lessons = UnitPlanModel(
          unitFromMap(map(ai: ai), _unit1)!,
        ).toEntity().lessons;

        expect(lessons.last.kind, LessonKind.conversation);
        expect(lessons.last.scenarioId, _lesson2);
        expect(lessons.last.ai, ai);
        expect(lessons.first.scenarioId, isNull);
        expect(lessons.first.ai, isFalse);
      }
    });

    test('the panel\'s switch of the assistant\'s conversations off, no '
        'lesson says it is with the assistant', () {
      final map = _data('app_map_in_progress');
      final unit = asJsonMap(map.readList('units')!.first);
      asJsonMap(unit.readList('lessons')!.last)['type'] = 'conversation';
      map['features'] = {'aiConversation': true};
      bool ai({bool? on}) => UnitPlanModel(
        unitFromMap(map, _unit1, aiOn: on)!,
      ).toEntity().lessons.last.ai;

      expect(ai(on: false), isFalse);
      expect(ai(on: true), isTrue);
      // Not known: the map's word stands.
      expect(ai(), isTrue);
    });

    test('a locked unit names the one that opens it', () {
      final second = unit(_unit2);

      expect(second.lockedBy?.id, _unit1);
      expect(second.lockedBy?.number, 1);
      expect(second.next, isNull);
    });

    test('its goals are the unit’s objectives, in Arabic', () {
      final map = _data('app_map_in_progress');
      asJsonMap(map.readList('units')!.first)['objectives'] = [
        {'ar': 'أن تعرّف بنفسك', 'en': 'Introduce yourself'},
      ];

      expect(UnitPlanModel(unitFromMap(map, _unit1)!).toEntity().goals, [
        'أن تعرّف بنفسك',
      ]);
    });

    test('a unit the level doesn’t have is none', () {
      expect(unitFromMap(_data('app_map_in_progress'), 'no-such'), isNull);
    });
  });

  group('the calls', () {
    late FakeHttpAdapter adapter;
    late ApiClient client;
    late Map<String, FakeResponse> answers;

    setUp(() {
      answers = {
        '/api/v1/app/enrollments': FakeResponse(
          200,
          body: _body('app_enrollments_one'),
        ),
        '/api/v1/app/me': FakeResponse(200, body: _body('app_me_guest')),
        '/api/v1/app/enrollments/$_track/map': FakeResponse(
          200,
          body: _body('app_map_in_progress'),
        ),
        '/api/v1/app/placement': FakeResponse(
          200,
          body: _body('app_placement_available'),
        ),
      };
      adapter = FakeHttpAdapter(
        (request) =>
            answers[request.path] ??
            const FakeResponse(
              404,
              body: {
                'statusCode': 404,
                'error': {'code': 'route.not_found'},
              },
            ),
      );
      client = ApiClient(
        Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = adapter,
      );
    });

    List<String> asked() => [for (final r in adapter.requests) r.path];

    /// What was asked but the panel's switches.
    List<String> learnersOwn() => [
      for (final path in asked())
        if (path != '/api/v1/app/system/config') path,
    ];

    /// The first unit's last lesson a conversation, with the assistant as
    /// the map has it, and the panel's own switch [on].
    void conversations({required bool on}) {
      final map = asJsonMap(_body('app_map_in_progress'));
      final data = asJsonMap(map['data'])
        ..['features'] = {'aiConversation': true};
      for (final unit in data.readList('units')!) {
        for (final lesson in asJsonMap(unit).readList('lessons')!) {
          asJsonMap(lesson)['type'] = 'conversation';
        }
      }
      answers
        ..['/api/v1/app/enrollments/$_track/map'] = FakeResponse(200, body: map)
        ..['/api/v1/app/system/config'] = FakeResponse(
          200,
          body: {
            'statusCode': 200,
            'data': {
              'aiEnabled': {'conversation': on},
            },
          },
        );
    }

    test('the panel’s hours before the day ends set when the streak is at '
        'risk, the design’s six with none', () async {
      answers['/api/v1/app/system/config'] = const FakeResponse(
        200,
        body: {
          'statusCode': 200,
          'data': {
            'notifications': {
              'streakRisk': {'enabled': true, 'hoursBefore': 3},
            },
          },
        },
      );
      final home = (await HomeRemoteDataSourceImpl(
        client,
      ).getHome()).toEntity();
      expect(home.streakRiskHours, 3);

      answers['/api/v1/app/system/config'] = const FakeResponse(500);
      final unknown = (await HomeRemoteDataSourceImpl(
        client,
      ).getHome()).toEntity();
      expect(unknown.streakRiskHours, HomeSnapshot.defaultStreakRiskHours);
    });

    test('the panel’s switch of the assistant’s conversations is asked once '
        'a run, and takes it off home’s lessons and a unit’s', () async {
      for (final on in [true, false]) {
        conversations(on: on);
        adapter.requests.clear();
        final home = HomeRemoteDataSourceImpl(client);
        final units = UnitRemoteDataSourceImpl(client);

        await home.getHome();
        final shown = (await home.getHome()).toEntity();
        await units.getUnit(_unit1);
        final unit = (await units.getUnit(_unit1)).toEntity();

        expect(
          shown.units.expand((unit) => unit.lessons).any((lesson) => lesson.ai),
          on,
        );
        expect(unit.lessons.any((lesson) => lesson.ai), on);
        // Once by home, and once by the units.
        expect(
          asked().where((path) => path == '/api/v1/app/system/config'),
          hasLength(2),
        );
      }
    });

    Map<String, Object?> pendingEnrollments() {
      final body = asJsonMap(_body('app_enrollments_one'));
      asJsonMap(
        asJsonMap(body['data']).readList('items')!.single,
      )['placementPending'] = true;
      return body;
    }

    test('home is the account, the tracks and the active one’s map', () async {
      final home = (await HomeRemoteDataSourceImpl(
        client,
      ).getHome()).toEntity();

      expect(asked().first, '/api/v1/app/enrollments');
      expect(asked().toSet(), {
        '/api/v1/app/enrollments',
        '/api/v1/app/me',
        '/api/v1/app/enrollments/$_track/map',
        '/api/v1/app/review/today',
        '/api/v1/app/progress/summary',
        '/api/v1/app/me/profile',
        '/api/v1/app/system/config',
      });
      expect(home.units, hasLength(2));
      expect(home.review, isNull, reason: 'the call failed: home without it');
      expect(home.week, isNull, reason: 'and without the week');
    });

    test('today and the week come with it', () async {
      answers['/api/v1/app/progress/summary'] = FakeResponse(
        200,
        body: _body('app_progress_summary'),
      );

      final home = (await HomeRemoteDataSourceImpl(
        client,
      ).getHome()).toEntity();

      expect(home.todayMinutes, 63);
    });

    group('today and the streak a reply said', () {
      late LearnerDay day;
      late ApiClient heard;
      late HomeRemoteDataSourceImpl source;

      setUp(() {
        day = LearnerDay();
        // The app's client reads every answer's day.
        heard = ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter
            ..interceptors.add(LearnerDayInterceptor(day)),
        );
        answers
          ..['/api/v1/app/progress/summary'] = FakeResponse(
            200,
            body: _body('app_progress_summary_before_goal'),
          )
          ..['/api/v1/app/sync'] = FakeResponse(
            200,
            body: _body('app_sync_goal_met'),
          );
        source = HomeRemoteDataSourceImpl(heard, day: day);
      });

      int summaries() => asked()
          .where((path) => path == '/api/v1/app/progress/summary')
          .length;

      test('stand for the summary, which isn’t asked again', () async {
        final before = (await source.getHome()).toEntity();
        expect(before.todayMinutes, 0);
        expect(before.streak?.current, 0);

        await heard.post('/api/v1/app/sync');
        final home = (await source.getHome()).toEntity();

        expect(summaries(), 1);
        expect(home.todayMinutes, 10);
        expect(home.goalMinutes, 10);
        expect(home.streak?.current, 1);
      });

      test('with nothing said since home last looked, the summary is asked: '
          'another phone may have moved the day', () async {
        await source.getHome();
        await heard.post('/api/v1/app/sync');
        await source.getHome();

        await source.getHome();

        expect(summaries(), 2);
      });

      test('another account’s summary is never moved on', () async {
        await source.getHome();
        day.forget();
        await heard.post('/api/v1/app/sync');

        await source.getHome();

        expect(summaries(), 2);
      });

      test('moved on by the sync’s reply, the summary is the one the dev '
          'server gave after it (2026-12-06)', () {
        final reply = _data('app_sync_goal_met');

        expect(
          summaryAfter(
            _data('app_progress_summary_before_goal'),
            today: dayFromJson(reply.readMap('today'))!,
            streak: reply.readMap('streak'),
          ),
          _data('app_progress_summary_goal_met'),
        );
      });

      test('today’s points join the sums', () {
        final summary = {
          ..._data('app_progress_summary_before_goal'),
          'points': {'total': 40, 'week': 12},
        };

        final after = summaryAfter(
          summary,
          today: const ServerDay(
            localDate: '2026-12-06',
            learningSeconds: 300,
            goalMinutes: 10,
            goalMet: false,
            xp: 7,
          ),
          streak: summary.readMap('streak'),
        );

        expect(after?['points'], {'total': 47, 'week': 19});
      });

      test('a reply of another day, or with a streak’s notice that '
          'changed, can’t stand for it', () {
        final summary = _data('app_progress_summary_before_goal');
        final streak = summary.readMap('streak')!;
        const tomorrow = ServerDay(
          localDate: '2026-12-07',
          learningSeconds: 60,
          goalMinutes: 10,
          goalMet: false,
          xp: 0,
        );
        const today = ServerDay(
          localDate: '2026-12-06',
          learningSeconds: 60,
          goalMinutes: 10,
          goalMet: false,
          xp: 0,
        );

        expect(summaryAfter(summary, today: tomorrow, streak: streak), isNull);
        expect(
          summaryAfter(
            summary,
            today: today,
            streak: {
              ...streak,
              'lastEvent': {
                'type': 'freeze_used',
                'localDate': '2026-12-05',
                'count': 1,
                'brokenLength': null,
              },
            },
          ),
          isNull,
        );
        expect(summaryAfter(summary, today: today, streak: null), isNull);
        expect(summaryAfter(summary, today: today, streak: streak), isNotNull);
      });
    });

    test('what is due for review comes with it', () async {
      answers['/api/v1/app/review/today'] = FakeResponse(
        200,
        body: _body('app_review_today'),
      );

      final home = (await HomeRemoteDataSourceImpl(
        client,
      ).getHome()).toEntity();

      expect(home.review?.total, 6);
    });

    test('its map says what the assistant does in each lesson’s level '
        '(N-42)', () async {
      final features = LevelFeatures();
      final home = (await HomeRemoteDataSourceImpl(
        client,
        features: features,
      ).getHome()).toEntity();
      final id = home.units
          .expand((unit) => unit.lessons)
          .map((lesson) => lesson.id)
          .firstWhere((id) => features.of(id) != null);

      // This map came before the fields: nothing is turned off by it.
      expect(features.of(id), (explain: true, speakAnswer: true));
      tellFeatures(features, {
        'features': {'explain': false, 'speakAnswer': true},
        'units': [
          {
            'lessons': [
              {'id': id},
            ],
          },
        ],
      });
      expect(features.of(id), (explain: false, speakAnswer: true));
      expect(features.of('another'), isNull);
    });

    test('a test put off is asked about, for its card', () async {
      answers['/api/v1/app/enrollments'] = FakeResponse(
        200,
        body: pendingEnrollments(),
      );

      final home = (await HomeRemoteDataSourceImpl(
        client,
      ).getHome()).toEntity();

      expect(adapter.requests.last.path, '/api/v1/app/placement');
      expect(adapter.requests.last.query, {'trackId': _track});
      expect(home.cards.placementMinutes, (min: 12, max: 15));
    });

    test('home shows without the test’s state', () async {
      answers
        ..['/api/v1/app/enrollments'] = FakeResponse(
          200,
          body: pendingEnrollments(),
        )
        ..remove('/api/v1/app/placement');

      final home = (await HomeRemoteDataSourceImpl(
        client,
      ).getHome()).toEntity();

      expect(home.cards.placementMinutes, isNull);
      expect(home.units, hasLength(2));
    });

    test('with no track joined there is no home to draw', () async {
      answers['/api/v1/app/enrollments'] = FakeResponse(
        200,
        body: _body('app_enrollments_empty'),
      );

      // The app's own word for it, which leads the account to onboarding.
      await expectLater(
        HomeRemoteDataSourceImpl(client).getHome(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            ApiErrorCodes.noTrackJoined,
          ),
        ),
      );
      expect(asked(), ['/api/v1/app/enrollments']);
    });

    test(
      'a unit is read from its level’s map, and the track remembered',
      () async {
        final source = UnitRemoteDataSourceImpl(client);

        final first = (await source.getUnit(_unit1)).toEntity();
        final second = (await source.getUnit(_unit2)).toEntity();

        expect(first.id, _unit1);
        expect(second.id, _unit2);
        expect(learnersOwn(), [
          '/api/v1/app/enrollments',
          '/api/v1/app/enrollments/$_track/map',
          '/api/v1/app/enrollments/$_track/map',
        ]);
      },
    );

    test('a unit the level doesn’t have is not found', () async {
      final source = UnitRemoteDataSourceImpl(client);
      await source.getUnit(_unit1);

      await expectLater(
        source.getUnit('no-such'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
      );
    });

    test('a track left is asked for again', () async {
      final source = UnitRemoteDataSourceImpl(client);
      await source.getUnit(_unit1);
      const other = 'other-track';
      final map = asJsonMap(_body('app_map_in_progress'));
      asJsonMap(map['data'])['trackId'] = other;
      final enrollments = asJsonMap(_body('app_enrollments_one'));
      asJsonMap(
        asJsonMap(enrollments['data']).readList('items')!.single,
      )['trackId'] = other;
      answers
        ..remove('/api/v1/app/enrollments/$_track/map')
        ..['/api/v1/app/enrollments'] = FakeResponse(200, body: enrollments)
        ..['/api/v1/app/enrollments/$other/map'] = FakeResponse(200, body: map);
      adapter.requests.clear();

      final unit = (await source.getUnit(_unit2)).toEntity();

      expect(unit.id, _unit2);
      expect(learnersOwn(), [
        '/api/v1/app/enrollments/$_track/map',
        '/api/v1/app/enrollments',
        '/api/v1/app/enrollments/$other/map',
      ]);
    });
  });
}
