import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';

/// A report as it is kept and sent (`POST /app/content-reports`), with its
/// stable [reportId]. One of a lesson's question names the lesson's version,
/// one of the mistake bank's names the concept: never both.
Map<String, Object?> contentReportToJson({
  required String reportId,
  required String questionId,
  required ProblemReason reason,
  required Map<String, Object?> answer,
  String? lessonVersionId,
  String? conceptId,
}) => {
  'clientReportId': reportId,
  'reason': reportReasonToJson(reason),
  'questionVersionId': questionId,
  'lessonVersionId': ?lessonVersionId,
  'conceptId': ?conceptId,
  'answer': answer,
};

String reportReasonToJson(ProblemReason reason) => switch (reason) {
  ProblemReason.alsoRight => 'answer_also_correct',
  ProblemReason.audio => 'audio_problem',
  ProblemReason.question => 'question_error',
  ProblemReason.translation => 'translation_inaccurate',
  ProblemReason.other => 'other',
};
