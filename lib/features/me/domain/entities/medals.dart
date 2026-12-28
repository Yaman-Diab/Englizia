import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/settings/domain/entities/effective_settings.dart';
import 'package:equatable/equatable.dart';

/// What a medal is won for.
enum MedalKind { streak, lessons, words, points }

/// One kind's medals: where each stands ([steps], lowest first) and how far
/// the learner is ([value]).
final class MedalLine extends Equatable {
  const MedalLine({
    required this.kind,
    required this.value,
    required this.steps,
  });

  final MedalKind kind;
  final int value;
  final List<int> steps;

  /// The learner's lines, from what the profile has: a number the server
  /// leaves out has none. The streak counts by its longest, so a day missed
  /// takes no medal back. A child's words are the kids' tracks' own.
  static List<MedalLine> of(
    Profile profile,
    MedalSettings settings, {
    bool kids = false,
  }) => [
    if ((profile.streak, settings.streakDays) case (
      final streak?,
      final steps,
    ) when steps.isNotEmpty)
      MedalLine(kind: MedalKind.streak, value: streak.longest, steps: steps),
    if (settings.lessons.isNotEmpty)
      MedalLine(
        kind: MedalKind.lessons,
        value: profile.lessonsDone,
        steps: settings.lessons,
      ),
    if ((
          kids
              ? profile.wordBank?.kidsWords ?? profile.wordsSaved
              : profile.wordsSaved,
          settings.words,
        )
        case (final words?, final steps) when steps.isNotEmpty)
      MedalLine(kind: MedalKind.words, value: words, steps: steps),
    if ((profile.points, settings.points) case (
      final points?,
      final steps,
    ) when steps.isNotEmpty)
      MedalLine(kind: MedalKind.points, value: points.total, steps: steps),
  ];

  bool won(int step) => value >= step;

  int get wonCount => steps.where(won).length;

  /// The last one won, if any.
  int? get last => steps.where(won).lastOrNull;

  /// The next to win; null once they are all won.
  int? get next => steps.where((step) => !won(step)).firstOrNull;

  /// How near the next one is, from 0 to 1.
  double get share => switch (next) {
    null => 1,
    final next => value / next,
  };

  @override
  List<Object?> get props => [kind, value, steps];
}
