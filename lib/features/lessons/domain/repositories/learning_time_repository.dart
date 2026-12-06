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

/// How long a learning page counts with no touch on it, unless a video or
/// a sound plays or the microphone records: the backend's rule (2026-12-04),
/// which no setting carries.
const learningIdleLimit = Duration(seconds: 60);

/// The time spent learning, which the server adds up for the day's goal and
/// the week. Kept on the phone and sent when it can be; never fails.
abstract interface class LearningTimeRepository {
  /// [time] just spent on [kind]. Less than a second is nothing.
  Future<void> add(LearningKind kind, Duration time);

  /// Sends what is waiting, after whatever is still being kept.
  Future<void> sendPending();

  /// Some of it hasn't reached the server: its day doesn't count it yet.
  bool get waiting;
}
