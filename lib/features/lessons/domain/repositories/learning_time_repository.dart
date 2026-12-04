/// What the learner was doing while the time counted, as the server names
/// the kinds it takes (docs/api/progress.md).
enum LearningKind {
  lesson,
  wordReview,
  mistakeBank,
  shadowing,
  unitTest,
  placement,
}

/// The time spent learning, which the server adds up for the day's goal and
/// the week. Kept on the phone and sent when it can be; never fails.
abstract interface class LearningTimeRepository {
  /// [time] just spent on [kind]. Less than a second is nothing.
  Future<void> add(LearningKind kind, Duration time);

  /// Sends what is waiting, after whatever is still being kept.
  Future<void> sendPending();
}
