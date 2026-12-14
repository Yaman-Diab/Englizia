import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:englizia/features/lessons/domain/repositories/teacher_question_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class TeacherQuestionsState extends Equatable {
  const TeacherQuestionsState({
    this.load = LoadStatus.loading,
    this.failure,
    this.questions,
    this.outgoing = const [],
  });

  final LoadStatus load;
  final Failure? failure;

  /// As the server last said; null until it did.
  final LessonQuestions? questions;

  /// Written here and not with the server yet, newest first.
  final List<OutgoingMessage> outgoing;

  List<TeacherQuestion> get items => questions?.items ?? const [];

  /// New questions on their way, above those the server has.
  List<OutgoingMessage> get newQuestions => [
    for (final message in outgoing)
      if (message.questionId == null) message,
  ];

  /// What is on its way on [questionId], oldest first as in its thread.
  List<OutgoingMessage> followUpsOf(String questionId) => [
    for (final message in outgoing.reversed)
      if (message.questionId == questionId) message,
  ];

  int get count => items.length + newQuestions.length;
  AskBlock? get block => questions?.block;

  TeacherQuestionsState copyWith({
    LoadStatus? load,
    Failure? Function()? failure,
    LessonQuestions? questions,
    List<OutgoingMessage>? outgoing,
  }) => TeacherQuestionsState(
    load: load ?? this.load,
    failure: failure != null ? failure() : this.failure,
    questions: questions ?? this.questions,
    outgoing: outgoing ?? this.outgoing,
  );

  @override
  List<Object?> get props => [load, failure, questions, outgoing];
}

/// A learner's private conversation with the teacher on a lesson (ADR 14). A
/// message shows at once; one that couldn't go stays, with a way to send it again.
class TeacherQuestionsCubit extends Cubit<TeacherQuestionsState> {
  TeacherQuestionsCubit(this._questions, {required this.lessonId})
    : super(const TeacherQuestionsState());

  final TeacherQuestionRepository _questions;
  final String lessonId;

  /// The sheet with every question is open: its replies are being read.
  var _reading = false;

  Future<void> load() async {
    emit(state.copyWith(load: LoadStatus.loading, failure: () => null));
    final result = await _questions.list(lessonId);
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(state.copyWith(load: LoadStatus.ready, questions: value));
        if (_reading) await _tellSeen();
      case Err(:final failure):
        emit(state.copyWith(load: LoadStatus.failure, failure: () => failure));
    }
  }

  Future<void> ask(String text, {Duration? videoPosition}) =>
      _write(text, videoPosition: videoPosition);

  /// One more message on [question], which its teacher answered.
  Future<void> followUp(TeacherQuestion question, String text) =>
      _write(text, questionId: question.id);

  Future<void> _write(
    String text, {
    Duration? videoPosition,
    String? questionId,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final message = OutgoingMessage(
      id: _questions.newMessageId(),
      text: trimmed,
      writtenAt: DateTime.now(),
      videoPosition: videoPosition,
      questionId: questionId,
    );
    emit(state.copyWith(outgoing: [message, ...state.outgoing]));
    await _send(message);
  }

  /// «أعد الإرسال», under the same id.
  Future<void> resend(OutgoingMessage message) async {
    final again = message.copyWith(failed: false);
    _replace(again);
    await _send(again);
  }

  /// The replies are marked read on the server as the sheet opens, and here as
  /// it closes, so what is new stays marked while it is read.
  Future<void> openAll() async {
    _reading = true;
    if (state.questions != null) await _tellSeen();
  }

  void closeAll() {
    _reading = false;
    final questions = state.questions;
    if (isClosed || questions == null || questions.unread > 0) return;
    emit(
      state.copyWith(
        questions: questions.copyWith(
          items: [
            for (final question in questions.items)
              question.unread ? _read(question) : question,
          ],
        ),
      ),
    );
  }

  Future<void> _tellSeen() async {
    if ((state.questions?.unread ?? 0) == 0) return;
    final result = await _questions.seen(lessonId);
    if (isClosed || result is Err) return;
    emit(state.copyWith(questions: state.questions?.copyWith(unread: 0)));
  }

  Future<void> _send(OutgoingMessage message) async {
    final result = await _questions.send(lessonId, message);
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        final questions = state.questions;
        emit(
          state.copyWith(
            outgoing: [
              for (final other in state.outgoing)
                if (other.id != message.id) other,
            ],
            questions: questions?.copyWith(items: _with(questions, value)),
          ),
        );
        // Each new question counts against the day: its last one closes the
        // field, which the server alone knows.
        if (message.questionId == null) await _refresh();
      case Err(:final failure):
        _replace(message.copyWith(failed: true));
        // Refused, not lost: the server says why asking is closed.
        if (failure is! NetworkFailure) await _refresh();
    }
  }

  List<TeacherQuestion> _with(LessonQuestions before, TeacherQuestion now) {
    if (!before.items.any((other) => other.id == now.id)) {
      return [now, ...before.items];
    }
    return [for (final other in before.items) other.id == now.id ? now : other];
  }

  Future<void> _refresh() async {
    final result = await _questions.list(lessonId);
    if (isClosed) return;
    if (result case Ok(:final value)) {
      emit(state.copyWith(load: LoadStatus.ready, questions: value));
    }
  }

  void _replace(OutgoingMessage message) => emit(
    state.copyWith(
      outgoing: [
        for (final other in state.outgoing)
          other.id == message.id ? message : other,
      ],
    ),
  );

  static TeacherQuestion _read(TeacherQuestion question) => TeacherQuestion(
    id: question.id,
    messages: question.messages,
    askedAt: question.askedAt,
    status: question.status,
    videoPosition: question.videoPosition,
    canFollowUp: question.canFollowUp,
  );
}
