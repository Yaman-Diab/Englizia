import 'package:equatable/equatable.dart';

/// Where a learner starts a track entered by its placement test.
enum TrackStart { beginner, placement }

/// What joining a track takes: [start] for one entered by its test, [levelId]
/// for one entered by a grade, [child] for a kids' one, and nothing more.
final class TrackJoin extends Equatable {
  const TrackJoin({
    required this.trackId,
    this.start,
    this.levelId,
    this.child,
  });

  final String trackId;
  final TrackStart? start;
  final String? levelId;
  final ({String name, int age})? child;

  @override
  List<Object?> get props => [trackId, start, levelId, child];
}
