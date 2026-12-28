import 'package:englizia/features/me/domain/entities/medals.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:equatable/equatable.dart';

/// A moment that gets the whole screen: something the learner won or kept.
sealed class Celebration extends Equatable {
  const Celebration({this.kids = false});

  final bool kids;
}

/// The day's goal made the streak one day longer.
final class StreakGrew extends Celebration {
  const StreakGrew({
    required this.from,
    required this.to,
    this.week,
    super.kids,
  });

  final int from;
  final int to;

  /// Null when it isn't known: the days aren't drawn.
  final StudyWeek? week;

  @override
  List<Object?> get props => [from, to, week, kids];
}

/// A freeze kept the streak through a day missed.
final class StreakFrozen extends Celebration {
  const StreakFrozen({
    required this.days,
    required this.left,
    required this.max,
    this.week,
  });

  /// The streak kept.
  final int days;
  final int left;
  final int max;
  final StudyWeek? week;

  @override
  List<Object?> get props => [days, left, max, week, kids];
}

/// A new medal: the highest step of [line] just won.
final class MedalWon extends Celebration {
  const MedalWon({required this.line, required this.step, super.kids});

  final MedalLine line;
  final int step;

  @override
  List<Object?> get props => [line, step, kids];
}
