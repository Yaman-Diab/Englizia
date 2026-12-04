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
