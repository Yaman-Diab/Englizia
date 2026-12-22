import 'dart:async';

/// The lessons a sync's reply says are completed (`lessons[].state`,
/// docs/api/lessons.md), for what a completion changes beyond its lesson: a
/// child's «كلماتي», which the server fills as a vocabulary lesson ends
/// (docs/api/practice.md).
final class CompletedLessons {
  final _completed = StreamController<Set<String>>.broadcast();

  Stream<Set<String>> get stream => _completed.stream;

  void add(Set<String> lessonIds) {
    if (lessonIds.isNotEmpty) _completed.add(lessonIds);
  }
}
