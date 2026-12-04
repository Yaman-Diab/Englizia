import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/server_unit.dart';
import 'package:englizia/features/me/data/models/server_week.dart';

/// Home put together from what the server has (docs/api/home.md): the account
/// (`GET /app/me`), the joined tracks (`GET /app/enrollments`), the active
/// track's map (`GET /app/enrollments/{trackId}/map`), today and the week
/// (`GET /app/progress/summary`) and what is due for review
/// (`GET /app/review/today`), in the shape `HomeModel` reads. What the
/// server doesn't say yet is left out, and home draws without it.

const _cefr = {
  'pre_a1': 'preA1',
  'a1': 'a1',
  'a2': 'a2',
  'b1': 'b1',
  'b2': 'b2',
  'c1': 'c1',
};

/// Whose track it is: the track's own `onboardingAudience`, else what the
/// enrollment carries.
String _audience(Map<String, Object?> enrollment) {
  final track = enrollment.readMap('track');
  if (track?.readString('onboardingAudience') case final audience?) {
    return audience;
  }
  if (enrollment['child'] != null || (track?.readBool('kidsMode') ?? false)) {
    return 'child';
  }
  return track?.readString('levelLabel') == 'grade'
      ? 'school_student'
      : 'adult';
}

/// How the account signs in, as home's email reminder asks: `authMethods`
/// holds `password`, `google` and `apple`, and a guest's is empty.
String _signIn(Map<String, Object?> me) {
  if (me.readString('accountType') == 'guest') return 'guest';
  final methods = [
    for (final method in me.readList('authMethods') ?? const <Object?>[])
      '$method'.toLowerCase(),
  ];
  if (methods.any((m) => m.contains('password') || m.contains('email'))) {
    return 'email';
  }
  if (methods.any((m) => m.contains('google'))) return 'google';
  if (methods.any((m) => m.contains('apple'))) return 'apple';
  return 'email';
}

/// «رجعت بعد غياب»: this many days with no learning (S §6.1).
const _awayDays = 3;

/// Back after a while: the last day with learning before today
/// (`lastActiveOn`, which the backend is adding to the summary) is
/// [_awayDays] or more behind the learner's today. False without it.
bool _back(Map<String, Object?>? summary) {
  final last = DateTime.tryParse(summary?.readString('lastActiveOn') ?? '');
  final today = DateTime.tryParse(
    summary?.readMap('today')?.readString('localDate') ?? '',
  );
  if (last == null || today == null) return false;
  return DateTime.utc(
        today.year,
        today.month,
        today.day,
      ).difference(DateTime.utc(last.year, last.month, last.day)).inDays >=
      _awayDays;
}

/// What is due today, as home's `review`: the word bank's words and the
/// mistake bank's concepts, with the server's minutes for both. Nothing due
/// is no box; a child has none.
Map<String, Object?>? _review(
  Map<String, Object?>? review, {
  required bool kids,
}) {
  final words = review?.readMap('words')?.readInt('due') ?? 0;
  final concepts = review?.readMap('concepts')?.readInt('due') ?? 0;
  if (review == null || kids || words + concepts <= 0) return null;
  return {
    'wordsDue': words,
    'conceptsDue': concepts,
    'minutes': review.readInt('minutes') ?? 0,
  };
}

/// [enrollments] are `GET /app/enrollments`'s items, [map] the active one's,
/// [placement] the test's state when the track still waits for it, and
/// [review], [summary] and [profile] `GET /app/review/today`'s,
/// `GET /app/progress/summary`'s and `GET /app/me/profile`'s answers when
/// they came.
Map<String, Object?> homeFromServer({
  required Map<String, Object?> me,
  required List<Map<String, Object?>> enrollments,
  required Map<String, Object?> map,
  Map<String, Object?>? placement,
  Map<String, Object?>? review,
  Map<String, Object?>? summary,
  Map<String, Object?>? profile,
}) {
  final trackId = map.readString('trackId');
  final active = enrollments
      .where((enrollment) => enrollment.readString('trackId') == trackId)
      .firstOrNull;
  final units = mapUnits(map);
  final level = map.readMap('level');
  final names = levelNames(level);
  final next = map.readMap('nextLevel');
  final nextNames = levelNames(next);
  // The unit the learner is in: the one that holds the next lesson, else the
  // first not finished that is open.
  final nextLesson = map.readString('nextLessonId');
  var current = units.indexWhere(
    (unit) => lessonsFromMap(unit).any((lesson) => lesson['id'] == nextLesson),
  );
  if (current < 0) {
    current = units.indexWhere((u) => u.readString('state') == 'unlocked');
  }
  final ordered = map.readString('unlockMode') != 'all_open';
  final completed =
      units.isNotEmpty &&
      units.every((unit) => unit.readString('state') == 'completed');
  final kids = map.readBool('kidsMode') ?? false;
  final streak = summary?.readMap('streak');
  return {
    'learner': {
      'name': me.readString('displayName'),
      // Every lesson finished, in every level and track; this level's when
      // the profile didn't come.
      'lessonsDone':
          profile?.readInt('lessonsDone') ??
          [
            for (final unit in units)
              ...lessonsFromMap(
                unit,
                test: false,
              ).where((lesson) => lesson['done'] == true),
          ].length,
      'welcomeBack': _back(summary),
      // A child's stars are their points (the backend, 2026-12-04).
      if (kids) 'stars': ?summary?.readMap('points')?.readInt('total'),
      'emailVerified': me.readBool('emailVerified') ?? false,
      'signIn': _signIn(me),
    },
    'enrollment': {
      'id': trackId,
      'trackId': trackId,
      'title': active?.readMap('track')?.readString('nameAr') ?? '',
      'audience': ?(active == null ? null : _audience(active)),
      'kidsMode': kids,
      'ordered': ordered,
      'levelLabel': map.readString('levelLabel'),
    },
    'enrollments': [
      for (final enrollment in enrollments)
        _track(enrollment, current < 0 ? null : units[current]),
    ],
    'level': {
      'id': level?.readString('id'),
      'label': names.label,
      'name': names.name,
      'cefr': ?_cefr[level?.readString('cefrCode')],
      'completed': completed,
      // The first level published after this one; none after the last.
      if (next?.readString('id') case final id?)
        'next': {
          'id': id,
          'label': nextNames.label,
          'name': nextNames.name,
          'cefr': ?_cefr[next?.readString('cefrCode')],
        },
    },
    'units': [
      for (final (i, unit) in units.indexed)
        {
          'id': unit.readString('id'),
          'number': i + 1,
          'title': {
            'ar': unit.readString('titleAr'),
            'en': ?unit.readString('titleEn'),
          },
          'cover': ?unit.readString('coverUrl'),
          'status': switch (unit.readString('state')) {
            'completed' => 'done',
            'unlocked' => i == current ? 'current' : 'open',
            _ => 'locked',
          },
          'bookPages': ?unit.readMap('bookPages'),
          'lockedBy': ?(ordered ? lockedByFromMap(units, i) : null),
          if (i == current)
            'lessons': lessonsFromMap(unit)
          else if (unit.readString('state') == 'locked')
            'preview': {
              'goal': [
                for (final goal
                    in unit.readList('objectives') ?? const <Object?>[])
                  if (goal is Map)
                    ?goal.cast<String, Object?>().readString('ar'),
              ].firstOrNull,
              'lessons': lessonsFromMap(unit, test: false),
            },
        },
    ],
    'week': ?weekFromServer(
      summary?.readMap('week'),
      today: summary?.readMap('today')?.readString('localDate'),
    ),
    'streak': ?streakFromServer(streak),
    'events': streakEventsFromServer(streak),
    'review': ?_review(review, kids: kids),
    'cards': {
      'placement': ?_placementCard(active, placement),
      // The server's own shape: `{id, direction, percent, level, suggestedLevel}`.
      'levelSuggestion': ?map.readMap('levelCheck'),
    },
  };
}

/// A joined track, as `ProfileModel.trackOf` reads it. The server knows an
/// enrollment by its track, so the track's id stands for both.
Map<String, Object?> _track(
  Map<String, Object?> enrollment,
  Map<String, Object?>? currentUnit,
) {
  final track = enrollment.readMap('track');
  final level = enrollment.readMap('level');
  final names = levelNames(level);
  final active = enrollment.readBool('isActive') ?? false;
  return {
    'enrollmentId': enrollment.readString('trackId'),
    'trackId': enrollment.readString('trackId'),
    'title': track?.readString('nameAr'),
    'audience': _audience(enrollment),
    'levelId': level?.readString('id'),
    'levelLabel': names.label,
    'levelName': names.name,
    'unit': ?enrollment.readInt('unitNo'),
    'units': ?enrollment.readInt('unitCount'),
    'unitCover':
        ?(enrollment.readString('unitCoverUrl') ??
        (active ? currentUnit?.readString('coverUrl') : null) ??
        track?.readString('coverUrl')),
    'active': active,
  };
}

/// «اختبر مستواك», while the track's test is put off and can be taken: how
/// long it takes, without and with its deciding stage.
Map<String, Object?>? _placementCard(
  Map<String, Object?>? enrollment,
  Map<String, Object?>? placement,
) {
  if (!(enrollment?.readBool('placementPending') ?? false)) return null;
  final seconds = placement?.readMap('test')?.readMap('estimatedSeconds');
  final short = seconds?.readInt('withoutTiebreak');
  final long = seconds?.readInt('withTiebreak');
  if (placement?.readString('state') == 'unavailable' ||
      short == null ||
      long == null) {
    return null;
  }
  return {
    'estimatedMinutes': {'min': (short / 60).ceil(), 'max': (long / 60).ceil()},
  };
}
