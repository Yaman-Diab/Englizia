import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:equatable/equatable.dart';

/// How a level just finished ends (N-14; the designer's batch 2, row 12).
enum LevelEndKind {
  /// The learner is in the next level now: the server moves them once every
  /// unit is done, on any track not chosen by grade.
  moved,

  /// Nothing is published after it yet: the learner stays in the level done
  /// and moves on once the next is published.
  nextSoon,

  /// A school grade (Emar): the grade is the learner's own, so moving to the
  /// next is their choice.
  grade,
}

/// «أكملت المستوى»: the level a return from a lesson or a unit's test found
/// finished, and where the learner can go from it. Its progress stays.
final class LevelEnd extends Equatable {
  const LevelEnd({required this.kind, required this.done, this.next});

  final LevelEndKind kind;

  /// The level finished.
  final HomeLevelRef done;

  /// Where [LevelEndKind.moved] went, and the grade [LevelEndKind.grade] may
  /// move to; null for [LevelEndKind.nextSoon], and after a track's last
  /// grade.
  final HomeLevelRef? next;

  @override
  List<Object?> get props => [kind, done, next];
}

/// What the learner chose on «أكملت المستوى».
enum LevelEndChoice {
  /// «انتقل إلى الصف الثامن»: the next grade.
  nextGrade,
}
