import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:englizia/features/lessons/domain/repositories/teacher_question_repository.dart';

/// A question asked on 1 January 2026, with [replies] after it.
TeacherQuestion askedQuestion({
  String id = 'q1',
  String text = 'my own question',
  Duration? videoPosition,
  List<QuestionMessage> replies = const [],
  QuestionStatus? status,
  bool unread = false,
  bool canFollowUp = false,
}) => TeacherQuestion(
  id: id,
  messages: [
    QuestionMessage(
      id: '$id-m0',
      from: QuestionAuthor.student,
      text: text,
      sentAt: DateTime(2026),
    ),
    ...replies,
  ],
  askedAt: DateTime(2026),
  status:
      status ??
      (replies.isEmpty ? QuestionStatus.waiting : QuestionStatus.answered),
  videoPosition: videoPosition,
  unread: unread,
  canFollowUp: canFollowUp,
);

QuestionMessage teacherReply({
  String id = 'r1',
  String text = 'the answer',
  String? name = 'The teacher',
  QuestionAuthor from = QuestionAuthor.teacher,
}) => QuestionMessage(
  id: id,
  from: from,
  authorName: name,
  text: text,
  sentAt: DateTime(2026, 1, 2),
);

/// Keeps what is sent as the server would, unless [refuses] says why not.
class FakeTeacherQuestions implements TeacherQuestionRepository {
  LessonQuestions lesson = const LessonQuestions(maxLength: 500);
  Failure? refuses;
  Failure? listFails;
  final sent = <OutgoingMessage>[];
  var lists = 0;
  var seens = 0;
  var _ids = 0;

  /// The pages of «أسئلتي», the first at 0.
  List<Result<AskedQuestions>> pages = const [Ok(AskedQuestions())];
  final pagesAsked = <int>[];

  @override
  Future<Result<LessonQuestions>> list(String lessonId) async {
    lists++;
    return switch (listFails) {
      final failure? => Err(failure),
      null => Ok(lesson),
    };
  }

  @override
  String newMessageId() => 'id${_ids++}';

  @override
  Future<Result<TeacherQuestion>> send(
    String lessonId,
    OutgoingMessage message,
  ) async {
    sent.add(message);
    if (refuses case final failure?) return Err(failure);
    final said = QuestionMessage(
      id: 'm-${message.id}',
      from: QuestionAuthor.student,
      text: message.text,
      sentAt: message.writtenAt,
    );
    final before = lesson.items
        .where((question) => question.id == message.questionId)
        .firstOrNull;
    final question = TeacherQuestion(
      id: before?.id ?? 'server-${message.id}',
      messages: [...?before?.messages, said],
      askedAt: before?.askedAt ?? message.writtenAt,
      videoPosition: before?.videoPosition ?? message.videoPosition,
    );
    lesson = lesson.copyWith(
      items: [
        question,
        for (final other in lesson.items)
          if (other.id != question.id) other,
      ],
    );
    return Ok(question);
  }

  @override
  Future<Result<void>> seen(String lessonId) async {
    seens++;
    return const Ok(null);
  }

  @override
  Future<Result<AskedQuestions>> mine({int page = 1}) async {
    pagesAsked.add(page);
    return pages[page - 1];
  }
}
