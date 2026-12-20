import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// The learner's day as the server counts it (`TodayDto`,
/// docs/api/progress.md).
final class ServerDay extends Equatable {
  const ServerDay({
    required this.localDate,
    required this.learningSeconds,
    required this.goalMinutes,
    required this.goalMet,
    required this.xp,
  });

  /// The learner's own date (`yyyy-mm-dd`).
  final String localDate;
  final int learningSeconds;
  final int goalMinutes;
  final bool goalMet;
  final int xp;

  /// Whole minutes: a goal is met by its seconds, never rounded up.
  int get minutes => learningSeconds ~/ Duration.secondsPerMinute;

  @override
  List<Object?> get props => [
    localDate,
    learningSeconds,
    goalMinutes,
    goalMet,
    xp,
  ];
}

/// The learner's day and streak as the server last said them. Every reply
/// that moves them carries both (a sync's, a word review's, a unit test's
/// result, the summary), so what a screen shows of them needs no call of its
/// own. The phone computes neither: it keeps the server's last word, and its
/// listeners hear each new one.
final class LearnerDay extends ChangeNotifier {
  ServerDay? _today;
  Map<String, Object?>? _streak;
  var _said = 0;
  var _epoch = 0;

  ServerDay? get today => _today;

  /// The streak as it came (`StreakDto`).
  Map<String, Object?>? get streak => _streak;

  /// How many times the server's word changed what is kept here.
  int get said => _said;

  /// The account's turn: an answer to a request made in an earlier one
  /// isn't this account's.
  int get epoch => _epoch;

  /// A reply said [today], with [streak] beside it. Two replies may arrive
  /// in the other order than the server made them, and a day's seconds and
  /// points only grow: one that is behind what is kept is the older, and is
  /// left out.
  void read(ServerDay today, {Map<String, Object?>? streak}) {
    final last = _today;
    if (last != null) {
      final order = today.localDate.compareTo(last.localDate);
      if (order < 0 ||
          order == 0 &&
              (today.learningSeconds < last.learningSeconds ||
                  today.xp < last.xp)) {
        return;
      }
    }
    final next = streak ?? _streak;
    if (today == last && jsonEncode(next) == jsonEncode(_streak)) return;
    _today = today;
    _streak = next;
    _said++;
    notifyListeners();
  }

  /// The account left: nothing of its day stays.
  void forget() {
    _today = null;
    _streak = null;
    _epoch++;
  }
}
