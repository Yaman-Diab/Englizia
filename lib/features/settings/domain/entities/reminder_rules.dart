import 'package:equatable/equatable.dart';

/// One of the panel's notifications, in the app's languages. Its places are
/// `{minutes}`, `{hours}` and `{days}` in both.
final class ReminderWords extends Equatable {
  const ReminderWords({
    required this.titleAr,
    required this.bodyAr,
    required this.titleEn,
    required this.bodyEn,
  });

  final String titleAr;
  final String bodyAr;
  final String titleEn;
  final String bodyEn;

  @override
  List<Object?> get props => [titleAr, bodyAr, titleEn, bodyEn];
}

/// The hours with no notification of the system's own, by minutes from
/// midnight; [from] after [to] crosses midnight.
final class QuietHours extends Equatable {
  const QuietHours({required this.from, required this.to});

  final int from;
  final int to;

  bool holds(int minute) => from <= to
      ? minute >= from && minute < to
      : minute >= from || minute < to;

  @override
  List<Object?> get props => [from, to];
}

/// What the panel says of the reminders the phone schedules
/// (`system/config`'s `notifications`, docs/api/notifications.md). One it has
/// off, or with no words, is null.
final class ReminderRules extends Equatable {
  const ReminderRules({
    this.goal,
    this.streak,
    this.streakHoursBefore = 0,
    this.quiet,
  });

  final ReminderWords? goal;
  final ReminderWords? streak;

  /// How long before midnight the streak's is.
  final int streakHoursBefore;
  final QuietHours? quiet;

  @override
  List<Object?> get props => [goal, streak, streakHoursBefore, quiet];
}
