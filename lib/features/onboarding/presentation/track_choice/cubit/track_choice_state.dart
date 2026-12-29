import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:equatable/equatable.dart';

final class TrackChoiceState extends Equatable {
  const TrackChoiceState({
    this.status = LoadStatus.loading,
    this.tracks = const [],
    this.selected,
    this.failure,
  });

  final LoadStatus status;

  /// The published tracks suggested for the learner's audience, in display
  /// order.
  final List<LearningTrack> tracks;

  /// No default: the learner chooses.
  final LearningTrack? selected;
  final Failure? failure;

  bool get canContinue => status == LoadStatus.ready && selected != null;

  /// Nullable fields take a function so they can be cleared.
  TrackChoiceState copyWith({
    LoadStatus? status,
    List<LearningTrack>? tracks,
    LearningTrack? Function()? selected,
    Failure? Function()? failure,
  }) => TrackChoiceState(
    status: status ?? this.status,
    tracks: tracks ?? this.tracks,
    selected: selected != null ? selected() : this.selected,
    failure: failure != null ? failure() : this.failure,
  );

  @override
  List<Object?> get props => [status, tracks, selected, failure];
}
