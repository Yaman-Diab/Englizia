import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:englizia/features/lessons/domain/repositories/teacher_question_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class MyQuestionsState extends Equatable {
  const MyQuestionsState({
    this.load = LoadStatus.loading,
    this.failure,
    this.questions = const AskedQuestions(),
    this.more = LoadStatus.ready,
  });

  final LoadStatus load;
  final Failure? failure;

  /// Every page read so far, as one.
  final AskedQuestions questions;

  /// The next page: on its way, or failed and waiting for a press.
  final LoadStatus more;

  MyQuestionsState copyWith({
    LoadStatus? load,
    Failure? Function()? failure,
    AskedQuestions? questions,
    LoadStatus? more,
  }) => MyQuestionsState(
    load: load ?? this.load,
    failure: failure != null ? failure() : this.failure,
    questions: questions ?? this.questions,
    more: more ?? this.more,
  );

  @override
  List<Object?> get props => [load, failure, questions, more];
}

/// «أسئلتي»: every question the learner asked a teacher, whatever the lesson.
class MyQuestionsCubit extends Cubit<MyQuestionsState> {
  MyQuestionsCubit(this._questions) : super(const MyQuestionsState());

  final TeacherQuestionRepository _questions;

  /// The first page again; what is on the screen stays until it comes, and if
  /// it doesn't.
  Future<void> load() async {
    final shown = state.load == LoadStatus.ready;
    if (!shown) {
      emit(state.copyWith(load: LoadStatus.loading, failure: () => null));
    }
    final result = await _questions.mine();
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        emit(MyQuestionsState(load: LoadStatus.ready, questions: value));
      case Err(:final failure):
        if (shown) return;
        emit(state.copyWith(load: LoadStatus.failure, failure: () => failure));
    }
  }

  Future<void> loadMore() async {
    final before = state.questions;
    if (state.load != LoadStatus.ready || !before.hasMore) return;
    if (state.more == LoadStatus.loading) return;
    emit(state.copyWith(more: LoadStatus.loading));
    final result = await _questions.mine(page: before.page + 1);
    if (isClosed) return;
    // Read again from the first page meanwhile: this page goes with the old one.
    if (state.questions != before) return;
    switch (result) {
      case Ok(:final value):
        final known = {for (final question in before.items) question.id};
        emit(
          state.copyWith(
            more: LoadStatus.ready,
            questions: AskedQuestions(
              // A reply since moves a question up, and pushes one seen already
              // onto the next page.
              items: [
                ...before.items,
                for (final question in value.items)
                  if (!known.contains(question.id)) question,
              ],
              unread: value.unread,
              page: value.page,
              pages: value.pages,
            ),
          ),
        );
      case Err():
        emit(state.copyWith(more: LoadStatus.failure));
    }
  }
}
