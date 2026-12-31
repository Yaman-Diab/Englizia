import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:equatable/equatable.dart';

/// A lesson as an author last saved it in the panel, opened from its link
/// by a panel account to see it on a phone (N-8). It plays on the lesson's
/// own screens, and nothing of it is kept or sent: no answers, no progress,
/// no points.
final class LessonPreview extends Equatable {
  const LessonPreview({
    required this.lesson,
    required this.kind,
    required this.savedAt,
    this.kids = false,
    this.skipped = const [],
  });

  final Lesson lesson;

  /// Which screens it opens on.
  final LessonKind kind;

  /// Its level is in kids mode: it opens on the kids' screens.
  final bool kids;

  /// When the panel last saved it.
  final DateTime savedAt;

  /// Its questions left out as unfinished, by their number in the lesson.
  final List<int> skipped;

  /// None of its questions is finished, so it has none to answer.
  bool get noneFinished => skipped.isNotEmpty && lesson.exercises.isEmpty;

  @override
  List<Object?> get props => [lesson, kind, savedAt, kids, skipped];
}
