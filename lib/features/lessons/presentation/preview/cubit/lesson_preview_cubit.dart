import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// What a preview's link shows.
enum PreviewView {
  /// Asking the server.
  opening,

  /// No account on the phone: a panel account signs in first.
  signedOut,

  /// The account in use isn't the panel's.
  refused,

  /// No lesson has the link's id.
  missing,

  /// It couldn't be asked: [LessonPreviewState.failure] says why.
  failed,

  /// The lesson opened over the link's page; back on it, it has ended.
  opened,
}

final class LessonPreviewState extends Equatable {
  const LessonPreviewState({
    this.view = PreviewView.opening,
    this.preview,
    this.failure,
  });

  final PreviewView view;

  /// The one opened, while [view] is [PreviewView.opened].
  final LessonPreview? preview;
  final Failure? failure;

  @override
  List<Object?> get props => [view, preview, failure];
}

/// A lesson's preview link, `engleazia.com/open/<id>` (N-8): the lesson as
/// an author last saved it, for a panel account. It stays open while this
/// cubit lives, and opening it again asks for the latest saved version.
class LessonPreviewCubit extends Cubit<LessonPreviewState> {
  LessonPreviewCubit(
    this._previews, {
    required this.externalId,
    required bool Function() signedIn,
  }) : _signedIn = signedIn,
       super(const LessonPreviewState());

  final LessonPreviewRepository _previews;

  /// The lesson's id in the panel, as the link names it.
  final String externalId;
  final bool Function() _signedIn;

  Future<void> open() async {
    if (!_signedIn()) {
      return emit(const LessonPreviewState(view: PreviewView.signedOut));
    }
    _close();
    emit(const LessonPreviewState());
    final result = await _previews.open(externalId);
    if (isClosed) {
      if (result case Ok(:final value)) _previews.close(value);
      return;
    }
    emit(switch (result) {
      Ok(:final value) => LessonPreviewState(
        view: PreviewView.opened,
        preview: value,
      ),
      Err(failure: ForbiddenFailure()) => const LessonPreviewState(
        view: PreviewView.refused,
      ),
      Err(failure: NotFoundFailure()) => const LessonPreviewState(
        view: PreviewView.missing,
      ),
      Err(:final failure) => LessonPreviewState(
        view: PreviewView.failed,
        failure: failure,
      ),
    });
  }

  void _close() {
    if (state.preview case final open?) _previews.close(open);
  }

  @override
  Future<void> close() {
    _close();
    return super.close();
  }
}
