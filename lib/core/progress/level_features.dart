/// What the assistant does in a level, as its map says
/// (`GET /app/enrollments/{trackId}/map`, `features`): each map read tells it
/// of its lessons, and a lesson asks as it opens. It only turns off: the
/// panel's own switches (`aiEnabled`) have their say too. A lesson no map
/// named, or named by a map without them, has no answer.
final class LevelFeatures {
  final _byLesson = <String, ({bool explain, bool speakAnswer})>{};

  void tell(
    Iterable<String> lessonIds, {
    required bool? explain,
    required bool? speakAnswer,
  }) {
    for (final id in lessonIds) {
      _byLesson[id] = (
        explain: explain ?? true,
        speakAnswer: speakAnswer ?? true,
      );
    }
  }

  ({bool explain, bool speakAnswer})? of(String lessonId) =>
      _byLesson[lessonId];
}
