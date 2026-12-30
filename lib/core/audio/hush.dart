import 'dart:async';

/// Ends a try once the learner has spoken and then been quiet for [silence],
/// whichever engine hears it.
final class Hush {
  Hush({
    required this.silence,
    required void Function() onEnd,
    this.voiced = .3,
    this.quiet = .18,
  }) : _onEnd = onEnd;

  /// A level above which the learner is speaking.
  final double voiced;

  /// A level under which the room is quiet again.
  final double quiet;

  final void Function() _onEnd;
  Duration silence;
  var spoke = false;
  Timer? _timer;

  void hear(double level) {
    if (level >= voiced) {
      spoke = true;
      cancel();
    } else if (spoke && level < quiet) {
      _timer ??= Timer(silence, end);
    }
  }

  /// An engine gave new words: they were said a moment ago, so the quiet is
  /// counted from here, unless the voice still goes on.
  void words() {
    spoke = true;
    cancel();
    _timer = Timer(silence, end);
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void end() {
    cancel();
    _onEnd();
  }
}
