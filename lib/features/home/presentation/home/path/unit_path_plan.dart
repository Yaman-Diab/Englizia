import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/path/path_motion.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/bubble_content.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/stone.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:englizia/features/lessons/presentation/complete/widgets/kind_icon.dart';

/// A unit's stops on the path: its lessons, and in the one being
/// learned the review before today's when it comes first (back after a while).
final class UnitPathPlan {
  const UnitPathPlan._({
    required this.unit,
    required this.lessons,
    required this.now,
    required this.content,
    required this.ordered,
  });

  /// The whole path's, unit after unit: the levels behind the learner, then
  /// today's.
  static List<UnitPathPlan> track(HomeState state, HomeSnapshot home) {
    final current = home.currentUnitIndex;
    UnitPathPlan still(HomeUnit unit) => UnitPathPlan._(
      unit: unit,
      lessons: [for (var k = 0; k < unit.lessons.length; k++) k],
      now: null,
      content: null,
      ordered: home.enrollment.ordered,
    );
    return [
      for (final level in home.past) ...level.units.map(still),
      for (final (i, unit) in home.units.indexed)
        (i == current ? of(state, home) : null) ?? still(unit),
    ];
  }

  /// The unit being learned's; null when there is none.
  static UnitPathPlan? of(HomeState state, HomeSnapshot home) {
    final unit = home.currentUnit;
    if (unit == null || unit.lessons.isEmpty) return null;
    final current = unit.currentLesson;
    final n = unit.lessons.length;
    final review = HomeRules.reviewFirst(home);
    final content = BubbleContent.of(
      mode: bubbleModeOf(state.copyWith(home: home)),
      lesson: current < n ? unit.lessons[current] : null,
      home: home,
    );
    return UnitPathPlan._(
      unit: unit,
      lessons: [
        for (var i = 0; i < n; i++) ...[if (review && i == current) null, i],
        if (review && current >= n) null,
      ],
      now: current < n || review ? current : null,
      content: content,
      ordered: home.enrollment.ordered,
    );
  }

  final HomeUnit unit;

  /// Each stop's lesson, by its index in the unit; null is the review.
  final List<int?> lessons;

  /// The stop to do now; null with every lesson done.
  final int? now;

  /// The words of the stop to do now.
  final BubbleContent? content;
  final bool ordered;

  bool get locked => unit.status == UnitLessonStatus.locked;

  /// The learner has come to it.
  bool get reached =>
      unit.status == UnitLessonStatus.done ||
      unit.status == UnitLessonStatus.current;

  bool get reviewFirst => lessons.contains(null);

  HomeLesson? lessonAt(int stop) => switch (lessons[stop]) {
    final index? => unit.lessons[index],
    null => null,
  };

  /// Lesson [index]'s stop.
  int stopOf(int index) => lessons.indexOf(index);

  /// How stop [i] is drawn, while [frame] turns a lesson done.
  StoneState stateOf(int i, PathFrame frame) {
    if (locked) return StoneState.locked;
    final turning = frame.turning;
    if (turning != null) {
      if (lessons[i] == turning) {
        return frame.filled ? StoneState.done : StoneState.current;
      }
      if (i == now && frame.arrive <= 0) return _ahead;
    }
    if (i == now) return StoneState.current;
    return lessonAt(i)?.done ?? false ? StoneState.done : _ahead;
  }

  /// Only the unit being learned opens its lessons one after another.
  StoneState get _ahead => ordered && unit.status == UnitLessonStatus.current
      ? StoneState.locked
      : StoneState.open;

  /// How much of the line out of stop [i] is behind the learner.
  double drawnAfter(int i, PathFrame frame) {
    if (stateOf(i, PathFrame.still) != StoneState.done) return 0;
    final next = stateOf(i + 1, PathFrame.still);
    if (next != StoneState.done && next != StoneState.current) return 0;
    return frame.turning != null && lessons[i] == frame.turning
        ? frame.draw
        : 1;
  }

  /// The lesson to finish before stop [i], for its card's lock line.
  String? lockedAfter(int i) => i == 0
      ? null
      : switch (lessonAt(i - 1)) {
          final before? => shownTitle(before.title, before.kind),
          null => null,
        };
}
