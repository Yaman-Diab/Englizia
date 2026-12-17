import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';

/// A lesson's preview (N-8). While one is open, its lesson opens from it,
/// and nothing of that lesson is kept or sent (`PreviewingLessonRepository`).
abstract interface class LessonPreviewRepository {
  /// The lesson [externalId] names, as last saved in the panel, then open.
  /// An account that isn't the panel's is refused (`ForbiddenFailure`), and
  /// an id of no lesson is `NotFoundFailure`.
  Future<Result<LessonPreview>> open(String externalId);

  /// The preview open now.
  LessonPreview? get current;

  /// [current], each time it changes.
  Stream<LessonPreview?> get changes;

  /// Ends [preview], when it is still the one open: its lesson is the
  /// learner's own again.
  void close(LessonPreview preview);
}
