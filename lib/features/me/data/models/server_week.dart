import 'package:englizia/core/network/json_reader.dart';

/// The server's week (`WeekDto` of `GET /app/progress/summary` and of the
/// profile, docs/api/progress.md) in the shape `ProfileModel.weekOf` reads.
/// Null for anything else, as a week already in the app's shape.
///
/// [today] is the learner's day (`yyyy-mm-dd`): the server's own where it
/// says it, else the phone's.
Map<String, Object?>? weekFromServer(
  Map<String, Object?>? week, {
  required String? today,
}) {
  if (week == null || week.readString('weekStart') == null) return null;
  final days = [
    for (final day in week.readList('days') ?? const <Object?>[])
      if (day is Map) day.cast<String, Object?>(),
  ];
  final dates = [for (final day in days) day.readString('localDate') ?? ''];
  final at = today == null ? -1 : dates.indexOf(today);
  return {
    'goalMinutes': week.readInt('goalMinutes'),
    'days': [
      for (final (i, day) in days.indexed)
        {
          'date': dates[i],
          // Whole minutes: a goal is met by its seconds, never rounded up.
          'minutes':
              (day.readInt('learningSeconds') ?? 0) ~/
              Duration.secondsPerMinute,
          'frozen': day.readBool('frozen') ?? false,
        },
    ],
    // A day outside the week is its nearest end.
    'today': at >= 0
        ? at
        : today != null && dates.isNotEmpty && today.compareTo(dates.last) > 0
        ? dates.length - 1
        : 0,
  };
}

/// The server's streak (`StreakDto`, in the summary, the profile and each
/// reply that moves it) in the shape `ProfileModel.streakOf` reads. Null for
/// anything else, as a streak already in the app's shape.
Map<String, Object?>? streakFromServer(Map<String, Object?>? streak) {
  final freezes = streak?.readMap('freezes');
  if (streak == null || freezes == null) return null;
  final next = DateTime.tryParse(freezes.readString('nextGrantOn') ?? '');
  return {
    'current': streak.readInt('current'),
    'longest': streak.readInt('longest'),
    'freezes': freezes.readInt('available'),
    'maxFreezes': freezes.readInt('max'),
    // 1 Monday to 7 Sunday, as the app's shape has it.
    'nextFreezeWeekday': ?next?.weekday,
  };
}

/// The streak's last one-time notice (`lastEvent`), as home's `events`: a
/// freeze used or the streak broken, known by its kind and its day, so one
/// shown isn't shown again.
List<Map<String, Object?>> streakEventsFromServer(
  Map<String, Object?>? streak,
) {
  final event = streak?.readMap('lastEvent');
  final type = event?.readString('type');
  final on = event?.readString('localDate');
  final kind = switch (type) {
    'freeze_used' => 'freezeUsed',
    'broken' => 'streakBroken',
    _ => null,
  };
  if (event == null || kind == null || on == null) return const [];
  return [
    {
      'id': '$type:$on',
      'kind': kind,
      'on': on,
      // The streak lost, or the one a freeze kept, which is the streak as
      // it stands (`count` is the frozen days in a row, not its length).
      'streak':
          (kind == 'streakBroken'
              ? event.readInt('brokenLength')
              : streak?.readInt('current')) ??
          0,
      'freezesLeft': ?streak?.readMap('freezes')?.readInt('available'),
    },
  ];
}
