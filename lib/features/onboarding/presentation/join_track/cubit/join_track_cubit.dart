import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/home/domain/repositories/home_repository.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:englizia/features/tracks/domain/entities/track_join.dart';
import 'package:englizia/features/tracks/domain/repositories/track_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class JoinTrackState extends Equatable {
  const JoinTrackState({this.load = LoadStatus.loading, this.failure});

  /// `ready` once the track is joined, and home holds it.
  final LoadStatus load;
  final Failure? failure;

  @override
  List<Object?> get props => [load, failure];
}

/// The end of joining another track (S §19.1): its answers go to the server,
/// which makes it the active one.
class JoinTrackCubit extends Cubit<JoinTrackState> {
  JoinTrackCubit(this._tracks, this._home) : super(const JoinTrackState());

  final TrackRepository _tracks;
  final HomeRepository _home;

  /// Joins [path]'s track; again after a failure.
  Future<void> join(OnboardingPath path) async {
    emit(const JoinTrackState());
    final result = await _tracks.joinTrack(_requestOf(path));
    if (isClosed) return;
    if (result case Err(:final failure)) {
      emit(JoinTrackState(load: LoadStatus.failure, failure: failure));
      return;
    }
    // Home opens on what the phone kept, so the new track's is kept first.
    // One that fails to come is home's own to ask for again.
    await _home.getHome();
    if (!isClosed) emit(const JoinTrackState(load: LoadStatus.ready));
  }

  /// Each kind of track takes only its own answers: the server refuses any
  /// other.
  static TrackJoin _requestOf(OnboardingPath path) => TrackJoin(
    trackId: path.trackId ?? '',
    start: switch (path.entryMethod) {
      TrackEntryMethod.placementTest =>
        path.placementTest ? TrackStart.placement : TrackStart.beginner,
      _ => null,
    },
    levelId: path.entryMethod == TrackEntryMethod.gradeSelection
        ? path.grade?.id
        : null,
    child: switch ((path.childName, path.childAge)) {
      (final name?, final age?) => (name: name, age: age),
      _ => null,
    },
  );
}
