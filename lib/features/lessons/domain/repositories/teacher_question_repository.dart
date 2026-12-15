import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';

abstract interface class TeacherQuestionRepository {
  /// The learner's own questions on this lesson, newest first. The server sends
  /// no one else's (ADR 14).
  Future<Result<LessonQuestions>> list(String lessonId);

  /// A new id for a message about to be sent.
  String newMessageId();

  /// A new question on [lessonId], or one more message on the question it
  /// names. Safe to repeat under the same [OutgoingMessage.id]. Answers with
  /// the whole question.
  Future<Result<TeacherQuestion>> send(
    String lessonId,
    OutgoingMessage message,
  );

  /// The learner opened the lesson's questions, with the replies in them.
  Future<Result<void>> seen(String lessonId);

  /// All the learner's questions, whatever the lesson; [page] from 1.
  Future<Result<AskedQuestions>> mine({int page = 1});
}
