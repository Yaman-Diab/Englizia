import 'dart:async';

/// Counts how long a learner has been still at a question, and calls [onStill]
/// with 0 the first time and 1 the second: after that it leaves them be until
/// the next question.
// ASSUMPTION(design): the times are the app's own proposal (owner's brief of
// 2026-12-29 leaves them open); the panel has no setting for them.
class IdleWatch {
  IdleWatch({required this.onStill});

  final void Function(int time) onStill;

  static const _after = [Duration(seconds: 20), Duration(seconds: 25)];

  Timer? _timer;
  int _time = 0;
  bool _on = false;

  /// A new question: both times are ahead again.
  void start() {
    _time = 0;
    _on = true;
    _arm();
  }

  /// The learner did something, or something is going on that they wait for:
  /// the time still ahead counts from now.
  void stir() {
    if (_on) _arm();
  }

  void stop() {
    _on = false;
    _timer?.cancel();
  }

  void _arm() {
    _timer?.cancel();
    if (_time >= _after.length) return;
    _timer = Timer(_after[_time], () => onStill(_time));
  }

  /// It was said, so the next time is what comes.
  void said() {
    _time++;
    _arm();
  }
}
