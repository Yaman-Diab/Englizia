import 'package:englizia/core/result/guard.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/datasources/teacher_question_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/teacher_question_model.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:englizia/features/lessons/domain/repositories/teacher_question_repository.dart';

final class TeacherQuestionRepositoryImpl implements TeacherQuestionRepository {
  const TeacherQuestionRepositoryImpl(this._remote);

  final TeacherQuestionRemoteDataSource _remote;

  @override
  Future<Result<LessonQuestions>> list(String lessonId) =>
      guard(() => _remote.list(lessonId));

  @override
  String newMessageId() => SettingsStorageService.randomId();

  @override
  Future<Result<TeacherQuestion>> send(
    String lessonId,
    OutgoingMessage message,
  ) => guard(() {
    final request = outgoingMessageToJson(message);
    return switch (message.questionId) {
      final question? => _remote.followUp(question, request),
      null => _remote.ask(lessonId, request),
    };
  });

  @override
  Future<Result<void>> seen(String lessonId) =>
      guard(() => _remote.seen(lessonId));

  @override
  Future<Result<AskedQuestions>> mine({int page = 1}) =>
      guard(() => _remote.mine(page: page));
}
