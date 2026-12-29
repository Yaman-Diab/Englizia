import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/onboarding/presentation/track_choice/cubit/track_choice_state.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:englizia/features/tracks/domain/repositories/track_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// "Which track?": shown only when the control panel suggests several
/// published tracks for the same audience (FR-A2-03).
class TrackChoiceCubit extends Cubit<TrackChoiceState> {
  TrackChoiceCubit(this._tracks, {required this.audience, String? chosen})
    : _chosen = chosen,
      super(const TrackChoiceState());

  final TrackRepository _tracks;
  final TrackAudience audience;

  /// The track chosen before, when the learner comes back to the step.
  final String? _chosen;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading, failure: () => null));
    final result = await _tracks.getOnboardingTracks();
    if (isClosed) return;
    switch (result) {
      case Ok(:final value):
        final suggested = [
          for (final track in value)
            if (track.audience == audience) track,
        ];
        final keep = state.selected?.id ?? _chosen;
        emit(
          state.copyWith(
            status: LoadStatus.ready,
            tracks: suggested,
            // A choice whose track was hidden meanwhile is dropped.
            selected: () => suggested.where((t) => t.id == keep).firstOrNull,
          ),
        );
      case Err(:final failure):
        emit(
          state.copyWith(status: LoadStatus.failure, failure: () => failure),
        );
    }
  }

  void select(LearningTrack track) {
    if (!state.tracks.contains(track)) return;
    emit(state.copyWith(selected: () => track));
  }
}
