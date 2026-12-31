import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/lesson_result_model.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/data/models/server_unit.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';

/// A lesson's preview as the server sends it (`LessonPreviewDto`): the
/// lesson's shape with `preview {savedAt, skippedQuestions}`. [config] is
/// `system/config`, for the numbers its questions are marked by. Neither
/// «اشرح لي» nor «أبلغ عن مشكلة» is offered: a draft has no version for them.
LessonPreview lessonPreviewFromJson(
  Map<String, Object?> json, {
  required String seed,
  Map<String, Object?>? config,
}) {
  final info = json.readMap('preview');
  final savedAt = DateTime.tryParse(info?.readString('savedAt') ?? '');
  if (savedAt == null) throw const FormatException('Preview: no savedAt');
  final server = json['questions'] is List;
  final lesson = LessonModel({
    ...json,
    if (server) ...{
      // A preview never has a version; it sends nothing, so none is needed
      // (docs/api/lessons.md).
      'versionId': json.readString('versionId') ?? '',
      'versionNo': json.readInt('versionNo') ?? 0,
      ...lessonMarking(config, video: serverVideoId(json) != null),
    },
  }).toEntity(seed, reports: false, explains: false);
  return LessonPreview(
    lesson: lesson,
    kind: lessonKindFrom(appLessonKind(json.readString('type'))),
    savedAt: savedAt.toLocal(),
    kids: json.readBool('kidsMode') ?? false,
    skipped: [
      for (final question
          in info?.readList('skippedQuestions') ?? const <Object?>[])
        // `position` is the question's number in the lesson, from 1, as the
        // panel shows it (docs/api/lessons.md).
        if (question is Map)
          ?question.cast<String, Object?>().readInt('position'),
    ]..sort(),
  );
}
