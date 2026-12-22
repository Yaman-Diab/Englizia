import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';

/// The learner's questions on a lesson, newest first whatever order they came in.
LessonQuestions lessonQuestionsFromJson(Object? data) {
  final json = asJsonMap(data);
  final items = [
    for (final question in json.readList('items') ?? const <Object?>[])
      teacherQuestionFromJson(question),
  ]..sort((a, b) => b.askedAt.compareTo(a.askedAt));
  return LessonQuestions(
    block: json.readBool('canAsk') ?? false
        ? null
        : _blocks[json.readString('blockedBy')] ?? AskBlock.unavailable,
    bannedUntil: json.readMap('ban')?.readDateTime('until')?.toLocal(),
    leftToday: json.readInt('leftToday'),
    maxLength: _present(json.readInt('maxLength')),
    unread: json.readInt('unreadCount') ?? 0,
    items: items,
  );
}

TeacherQuestion teacherQuestionFromJson(Object? data) {
  final json = asJsonMap(data);
  final messages = [
    for (final message in json.readList('messages') ?? const <Object?>[])
      _message(asJsonMap(message)),
  ];
  if (messages.isEmpty) {
    throw const FormatException('A question has no messages');
  }
  final seconds = json.readInt('positionSeconds');
  return TeacherQuestion(
    id: _present(json.readString('id')),
    messages: messages,
    askedAt: _present(json.readDateTime('createdAt')).toLocal(),
    status: _status(json.readString('status')),
    videoPosition: seconds == null ? null : Duration(seconds: seconds),
    unread: json.readBool('unread') ?? false,
    canFollowUp: json.readBool('canFollowUp') ?? false,
  );
}

/// What a question, or a message on one, is sent as.
Map<String, Object?> outgoingMessageToJson(OutgoingMessage message) =>
    message.questionId == null
    ? {
        'clientQuestionId': message.id,
        'text': message.text,
        'positionSeconds': message.videoPosition?.inSeconds,
      }
    : {'clientMessageId': message.id, 'text': message.text};

AskedQuestions askedQuestionsFromJson(Object? data) {
  final json = asJsonMap(data);
  return AskedQuestions(
    items: [
      for (final question in json.readList('items') ?? const <Object?>[])
        _asked(asJsonMap(question)),
    ],
    unread: json.readInt('unreadCount') ?? 0,
    page: json.readInt('currentPage') ?? 1,
    pages: json.readInt('totalPages') ?? 1,
  );
}

AskedQuestion _asked(Map<String, Object?> json) => AskedQuestion(
  id: _present(json.readString('id')),
  lessonId: _present(json.readString('lessonId')),
  lessonTitle: json.readString('lessonTitleAr') ?? '',
  text: _present(json.readString('text')),
  status: _status(json.readString('status')),
  lastMessageAt: _present(json.readDateTime('lastMessageAt')).toLocal(),
  unread: json.readBool('unread') ?? false,
);

QuestionMessage _message(Map<String, Object?> json) {
  final name = json.readString('authorName')?.trim();
  return QuestionMessage(
    id: _present(json.readString('id')),
    from: switch (json.readString('from')) {
      'student' => QuestionAuthor.student,
      'admin' => QuestionAuthor.admin,
      _ => QuestionAuthor.teacher,
    },
    authorName: name == null || name.isEmpty ? null : name,
    text: _present(json.readString('text')),
    sentAt: _present(json.readDateTime('createdAt')).toLocal(),
  );
}

QuestionStatus _status(String? name) => switch (name) {
  'answered' => QuestionStatus.answered,
  'hidden' => QuestionStatus.hidden,
  _ => QuestionStatus.waiting,
};

const _blocks = {
  'account_not_allowed': AskBlock.account,
  'not_available': AskBlock.unavailable,
  'banned': AskBlock.banned,
  'daily_limit': AskBlock.dailyLimit,
};

T _present<T extends Object>(T? value) =>
    value ?? (throw const FormatException('Questions: a field is missing'));
