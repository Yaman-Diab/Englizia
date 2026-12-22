import 'package:equatable/equatable.dart';

enum QuestionAuthor { student, teacher, admin }

/// One message of a question's thread: the question itself, a reply, or what
/// the learner asked after it.
final class QuestionMessage extends Equatable {
  const QuestionMessage({
    required this.id,
    required this.from,
    required this.text,
    required this.sentAt,
    this.authorName,
  });

  final String id;
  final QuestionAuthor from;

  /// None: the role stands for it.
  final String? authorName;
  final String text;
  final DateTime sentAt;

  @override
  List<Object?> get props => [id, from, authorName, text, sentAt];
}

/// [hidden] by the team: it stays the learner's to read, and takes no more.
enum QuestionStatus { waiting, answered, hidden }

/// A question the learner asked under a lesson's video, and what was said
/// since. Private: the learner sees only their own (ADR 14).
final class TeacherQuestion extends Equatable {
  const TeacherQuestion({
    required this.id,
    required this.messages,
    required this.askedAt,
    this.status = QuestionStatus.waiting,
    this.videoPosition,
    this.unread = false,
    this.canFollowUp = false,
  });

  final String id;

  /// The first is the question; never empty.
  final List<QuestionMessage> messages;
  final DateTime askedAt;
  final QuestionStatus status;

  /// Where the video was when it was written: «عند 2:14» (S §17).
  final Duration? videoPosition;

  /// A reply the learner hasn't opened yet.
  final bool unread;

  /// The server takes one more message on it, once it was answered.
  final bool canFollowUp;

  String get text => messages.first.text;
  List<QuestionMessage> get replies => messages.sublist(1);

  @override
  List<Object?> get props => [
    id,
    messages,
    askedAt,
    status,
    videoPosition,
    unread,
    canFollowUp,
  ];
}

/// Why the learner can't ask here now.
enum AskBlock {
  /// A guest's or a trial's account: asking is for a full one.
  account,

  /// The track's questions are off, or it isn't a video's lesson.
  unavailable,
  banned,
  dailyLimit,
}

/// The learner's questions on a lesson, newest first, and whether they may ask.
final class LessonQuestions extends Equatable {
  const LessonQuestions({
    required this.maxLength,
    this.block,
    this.bannedUntil,
    this.leftToday,
    this.unread = 0,
    this.items = const [],
  });

  /// Null: they may ask.
  final AskBlock? block;

  /// When a ban ends; none for one with no end.
  final DateTime? bannedUntil;

  /// The new questions the day still takes; none when not said.
  final int? leftToday;

  /// A message's characters, from the server.
  final int maxLength;
  final int unread;
  final List<TeacherQuestion> items;

  LessonQuestions copyWith({int? unread, List<TeacherQuestion>? items}) =>
      LessonQuestions(
        maxLength: maxLength,
        block: block,
        bannedUntil: bannedUntil,
        leftToday: leftToday,
        unread: unread ?? this.unread,
        items: items ?? this.items,
      );

  @override
  List<Object?> get props => [
    block,
    bannedUntil,
    leftToday,
    maxLength,
    unread,
    items,
  ];
}

/// A message written on the phone and not with the server yet.
final class OutgoingMessage extends Equatable {
  const OutgoingMessage({
    required this.id,
    required this.text,
    required this.writtenAt,
    this.videoPosition,
    this.questionId,
    this.failed = false,
  });

  /// Made on the phone, so sending it twice keeps one message.
  final String id;
  final String text;
  final DateTime writtenAt;
  final Duration? videoPosition;

  /// The question it follows up; none for a new question.
  final String? questionId;

  /// It couldn't go, and waits for «أعد الإرسال».
  final bool failed;

  OutgoingMessage copyWith({required bool failed}) => OutgoingMessage(
    id: id,
    text: text,
    writtenAt: writtenAt,
    videoPosition: videoPosition,
    questionId: questionId,
    failed: failed,
  );

  @override
  List<Object?> get props => [
    id,
    text,
    writtenAt,
    videoPosition,
    questionId,
    failed,
  ];
}

/// One of all the learner's questions, as «أسئلتي» lists it.
final class AskedQuestion extends Equatable {
  const AskedQuestion({
    required this.id,
    required this.lessonId,
    required this.lessonTitle,
    required this.text,
    required this.status,
    required this.lastMessageAt,
    this.unread = false,
  });

  final String id;
  final String lessonId;
  final String lessonTitle;
  final String text;
  final QuestionStatus status;
  final DateTime lastMessageAt;
  final bool unread;

  @override
  List<Object?> get props => [
    id,
    lessonId,
    lessonTitle,
    text,
    status,
    lastMessageAt,
    unread,
  ];
}

/// A page of them, in the server's order.
final class AskedQuestions extends Equatable {
  const AskedQuestions({
    this.items = const [],
    this.unread = 0,
    this.page = 1,
    this.pages = 1,
  });

  final List<AskedQuestion> items;

  /// Over all the pages.
  final int unread;
  final int page;
  final int pages;

  bool get hasMore => page < pages;

  @override
  List<Object?> get props => [items, unread, page, pages];
}
