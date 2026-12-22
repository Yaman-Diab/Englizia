import 'package:equatable/equatable.dart';

/// What a notification is about (S §20). Its data names it as `type`.
///
/// `teacher_reply` and `report_fixed` are the server's
/// (docs/api/notifications.md); the others the phone schedules itself
/// (`LocalNotifications`), their ids by the order here: a new kind goes last.
enum PushKind {
  /// A teacher answered one of the learner's questions.
  teacherReply('teacher_reply'),

  /// The daily goal's reminder, at the learner's time.
  dailyGoal('daily_goal'),

  /// The streak will break today without a lesson.
  streak('streak'),

  /// A question the learner reported was fixed.
  reportFixed('report_fixed');

  const PushKind(this.type);

  /// Its name in a notification's data, and its channel's on Android.
  final String type;
}

/// A notification from the server or the phone's own, as the app reads it.
/// Its words are the panel's (S §20): never a question's or a reply's text.
final class PushMessage extends Equatable {
  const PushMessage({
    required this.kind,
    this.title,
    this.body,
    this.questionId,
    this.lessonId,
  });

  final PushKind kind;

  /// The notification's own title and text, when it has them; the app has
  /// its own per kind otherwise.
  final String? title;
  final String? body;

  /// A teacher's reply: the question, and the lesson it was asked in. A
  /// fix: the question's lesson, or none when it was a review's.
  final String? questionId;
  final String? lessonId;

  /// Reads a notification's data, or null for a kind this app doesn't know.
  static PushMessage? fromData(
    Map<String, Object?> data, {
    String? title,
    String? body,
  }) {
    final kind = PushKind.values
        .where((kind) => kind.type == data['type'])
        .firstOrNull;
    if (kind == null) return null;
    String? text(Object? value) =>
        value is String && value.trim().isNotEmpty ? value : null;
    return PushMessage(
      kind: kind,
      title: text(title),
      body: text(body),
      questionId: text(data['questionId']),
      lessonId: text(data['lessonId']),
    );
  }

  @override
  List<Object?> get props => [kind, title, body, questionId, lessonId];
}
