import 'package:flutter/foundation.dart';

/// What is due for review today, as «تدرّب»'s badge shows it on every tab: the
/// last count home or «تدرّب» came to, whichever was open.
final class PracticeDue extends ValueNotifier<int> {
  PracticeDue() : super(0);

  /// Takes each of a tab's [counts] until its page closes; null is none yet.
  void follow(Stream<int?> counts) => counts.listen((count) {
    if (count != null) value = count;
  });
}
