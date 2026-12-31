import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/progress/learner_day.dart';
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
/// (the summary's `lastActiveOn`) is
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

/// [summary], the last one asked, moved on to the [today] and [streak] a
/// later reply said (a sync's, a word review's, a unit test's result), so
/// home needn't ask it again: today's day of the week takes the reply's
/// numbers, and the points grow by what today's did.
///
/// Null when the reply can't stand for a summary, which is then asked:
/// another day than the summary's, or a streak's notice that changed (a
/// freeze used, given back, or the streak broken), as the week's days may
/// have changed with it.
Map<String, Object?>? summaryAfter(
  Map<String, Object?> summary, {
  required ServerDay today,
  required Map<String, Object?>? streak,
}) {
  final was = summary.readMap('today');
  final week = summary.readMap('week');
  final days = [
    for (final day in week?.readList('days') ?? const <Object?>[])
      if (day is Map) day.cast<String, Object?>(),
  ];
  final earned = today.xp - (was?.readInt('xp') ?? 0);
  if (streak == null ||
      week == null ||
      was?.readString('localDate') != today.localDate ||
      earned < 0 ||
      !days.any((day) => day.readString('localDate') == today.localDate) ||
      _notice(summary.readMap('streak')) != _notice(streak)) {
    return null;
  }
  final day = {
    'localDate': today.localDate,
    'learningSeconds': today.learningSeconds,
    'goalMinutes': today.goalMinutes,
    'goalMet': today.goalMet,
    'xp': today.xp,
  };
  final points = summary.readMap('points');
  return {
    ...summary,
    'today': day,
    'week': {
      ...week,
      // A day that met its goal is one more of the week's.
      if (week.readInt('goalMetDays') case final met?)
        'goalMetDays':
            met +
            (today.goalMet ? 1 : 0) -
            ((was?.readBool('goalMet') ?? false) ? 1 : 0),
      'days': [
        for (final other in days)
          other.readString('localDate') == today.localDate
              ? {...other, ...day}
              : other,
      ],
    },
    'streak': streak,
    if (points != null)
      'points': {
        ...points,
        for (final sum in const ['total', 'week'])
          if (points.readInt(sum) case final had?) sum: had + earned,
      },
  };
}

/// A streak's one-time notice, by its kind and its day.
String? _notice(Map<String, Object?>? streak) {
  final event = streak?.readMap('lastEvent');
  return event == null
      ? null
      : '${event.readString('type')}:${event.readString('localDate')}';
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
/// they came. [past] are the maps of the levels before, as `LevelMaps` keeps
/// them.
Map<String, Object?> homeFromServer({
  required Map<String, Object?> me,
  required List<Map<String, Object?>> enrollments,
  required Map<String, Object?> map,
  Map<String, Object?>? placement,
  Map<String, Object?>? review,
  Map<String, Object?>? summary,
  Map<String, Object?>? profile,
  List<Map<String, Object?>> past = const [],
  bool? aiOn,
  int? streakRiskHours,
}) {
  final trackId = map.readString('trackId');
  final active = enrollments
      .where((enrollment) => enrollment.readString('trackId') == trackId)
      .firstOrNull;
  final units = mapUnits(map);
  final level = map.readMap('level');
  final next = map.readMap('nextLevel');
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
      ..._levelRef(level),
      'completed': completed,
      // The first level published after this one; none after the last.
      if (next?.readString('id') != null) 'next': _levelRef(next),
    },
    'units': _units(map, current: current, ordered: ordered, aiOn: aiOn),
    // A child's home is the islands of one level.
    if (!kids && past.isNotEmpty)
      'past': [
        for (final before in past)
          {
            ..._levelRef(before.readMap('level')),
            'units': _units(before, current: -1, ordered: false, aiOn: aiOn),
          },
      ],
    'week': ?weekFromServer(
      summary?.readMap('week'),
      today: summary?.readMap('today')?.readString('localDate'),
    ),
    'streak': ?streakFromServer(streak),
    'streakRiskHours': ?streakRiskHours,
    'events': streakEventsFromServer(streak),
    'review': ?_review(review, kids: kids),
    'cards': {
      'placement': ?_placementCard(active, placement),
      // The server's own shape: `{id, direction, percent, level, suggestedLevel}`.
      'levelSuggestion': ?map.readMap('levelCheck'),
    },
  };
}

Map<String, Object?> _levelRef(Map<String, Object?>? level) {
  final names = levelNames(level);
  return {
    'id': level?.readString('id'),
    'label': names.label,
    'name': names.name,
    'cefr': ?_cefr[level?.readString('cefrCode')],
  };
}

/// The units of [map], [current] the one being learned.
List<Map<String, Object?>> _units(
  Map<String, Object?> map, {
  required int current,
  required bool ordered,
  bool? aiOn,
}) {
  final units = mapUnits(map);
  final kids = map.readBool('kidsMode') ?? false;
  final ai = aiConversations(map, on: aiOn);
  return [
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
        if (kids) 'starHalves': unitHalves(unit),
        // Said aloud by the guide, in kids' tracks only (N-32).
        if (kids) 'titleAudio': ?unit.readString('nameAudioUrl'),
        'lockedBy': ?(ordered ? lockedByFromMap(units, i) : null),
        // A grown learner's path draws every unit's (ADR 34); a child's
        // islands only the one they are on.
        if (i == current || !kids)
          'lessons': lessonsFromMap(unit, ai: ai, kids: kids),
        if (i != current && unit.readString('state') == 'locked')
          'preview': {
            'goal': [
              for (final goal
                  in unit.readList('objectives') ?? const <Object?>[])
                if (goal is Map) ?goal.cast<String, Object?>().readString('ar'),
            ].firstOrNull,
            'lessons': lessonsFromMap(unit, test: false, ai: ai),
          },
      },
  ];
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
