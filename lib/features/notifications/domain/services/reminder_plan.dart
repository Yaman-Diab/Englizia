import 'package:englizia/core/notifications/local_notifications.dart';
import 'package:englizia/core/notifications/push_message.dart';
import 'package:englizia/core/progress/learner_day.dart';
import 'package:englizia/features/settings/domain/entities/reminder_rules.dart';

/// When the phone reminds the learner, and with which words (the backend's
/// R528, docs/api/notifications.md). The phone can't ask at that moment
/// whether the day's goal is reached, so each day has its own notification,
/// and the plan is made again whenever the day, the settings or the language
/// change.
abstract final class ReminderPlan {
  /// The days planned ahead. The phone keeps 64 at most (iOS), and a learner
  /// away for longer is reminded no more until the app opens.
  static const days = 30;

  /// The goal's reminder at [hour]:[minute] every day, today's left out once
  /// [today] has its goal. Quiet hours don't hold it back: the learner chose
  /// the time.
  static List<PlannedReminder> goal({
    required ReminderRules rules,
    required int? hour,
    required int minute,
    required int goalMinutes,
    required ServerDay? today,
    required bool english,
    required DateTime now,
  }) {
    final words = rules.goal;
    if (words == null || hour == null) return const [];
    final (title, body) = _said(words, english, {'minutes': goalMinutes});
    final reached = today != null && today.goalMet ? _date(today) : null;
    final planned = <PlannedReminder>[];
    for (var day = 0; planned.length < days; day++) {
      final at = DateTime(now.year, now.month, now.day + day, hour, minute);
      if (!at.isAfter(now)) continue;
      if (reached != null && _sameDay(at, reached)) continue;
      planned.add(
        PlannedReminder(
          kind: PushKind.dailyGoal,
          at: at,
          title: title,
          body: body,
        ),
      );
    }
    return planned;
  }

  /// The streak at risk, on the first day that could break it: [today], or
  /// tomorrow once today has its goal. Later days aren't known: without
  /// that one the streak is gone.
  static List<PlannedReminder> streak({
    required ReminderRules rules,
    required ServerDay today,
    required int current,
    required bool english,
    required DateTime now,
  }) {
    final words = rules.streak;
    final hours = rules.streakHoursBefore;
    if (words == null || current <= 0 || hours <= 0) return const [];
    final day = _date(today);
    if (day == null) return const [];
    final at = DateTime(
      day.year,
      day.month,
      day.day + (today.goalMet ? 1 : 0),
      Duration.hoursPerDay - hours,
    );
    final minute = at.hour * Duration.minutesPerHour + at.minute;
    if (!at.isAfter(now) || (rules.quiet?.holds(minute) ?? false)) {
      return const [];
    }
    final (title, body) = _said(words, english, {
      'hours': hours,
      'days': current,
    });
    return [
      PlannedReminder(kind: PushKind.streak, at: at, title: title, body: body),
    ];
  }

  static DateTime? _date(ServerDay day) => DateTime.tryParse(day.localDate);

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static (String, String) _said(
    ReminderWords words,
    bool english,
    Map<String, int> places,
  ) {
    String fill(String text) =>
        [
          for (final MapEntry(:key, :value) in places.entries) (key, value),
        ].fold(
          text,
          (said, place) => said.replaceAll('{${place.$1}}', '${place.$2}'),
        );
    return (
      fill(english ? words.titleEn : words.titleAr),
      fill(english ? words.bodyEn : words.bodyAr),
    );
  }
}
