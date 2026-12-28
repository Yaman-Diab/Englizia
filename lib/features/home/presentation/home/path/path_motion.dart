import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/features/home/presentation/home/motion/motion_timeline.dart';
import 'package:equatable/equatable.dart';

/// How a unit's path looks at one moment of a motion.
final class PathFrame extends Equatable {
  const PathFrame({
    this.turning,
    this.filled = false,
    this.pop = 1,
    this.draw = 1,
    this.move = 1,
    this.arrive = 1,
    this.openingMs,
  });

  /// The data as it is.
  static const still = PathFrame();

  /// The lesson turning from the current one to a done one, by its index.
  final int? turning;

  /// It is drawn done.
  final bool filled;

  /// Its pop, 0 to 1.
  final double pop;

  /// How much of the line out of it is drawn.
  final double draw;

  /// How far the words' room has moved to the next lesson.
  final double move;

  /// The current lesson's ring, words and «تابع» coming in.
  final double arrive;

  /// Since the day's opening began.
  final double? openingMs;

  /// How far stop [i] has risen in the opening, counted from [first].
  double riseOf(int i, {required int first}) {
    final ms = openingMs;
    if (ms == null) return 1;
    return phase(
      ms,
      HomeEntrance.isle(i < first ? 0 : i - first),
      AppMotion.homeIsleRise,
      AppMotion.out,
    );
  }

  @override
  List<Object?> get props => [
    turning,
    filled,
    pop,
    draw,
    move,
    arrive,
    openingMs,
  ];
}

/// The path's three motions as pure functions of time, so each beat can be
/// checked without a screen.
enum PathMotion {
  /// Once a day: the lessons rise in turn, then «تابع» pops.
  opening,

  /// Back from a lesson: its stop turns done, the line draws on, and the
  /// words and «تابع» come to the next.
  lessonDone,

  /// The unit's last lesson: its stop turns done and rests.
  unitDone,

  /// The next unit is here: its first lesson's words come in.
  arrival;

  static const _draw = Duration(milliseconds: 240);
  static const _move = Duration(milliseconds: 440);
  static const _arrive = Duration(milliseconds: 640);
  static const _rest = Duration(milliseconds: 420);

  /// When a goal reached is heard and felt: as the next lesson arrives.
  static const goalAt = _arrive;

  Duration get length => switch (this) {
    opening => HomeEntrance.bubble + AppMotion.homeBubblePop,
    lessonDone => _arrive + AppMotion.homeBubblePop,
    unitDone => AppMotion.homeStonePop + _rest,
    arrival => AppMotion.homeBubblePop,
  };

  /// The frame [t] in; [lesson] is the one done.
  PathFrame frameAt(Duration t, {int? lesson}) {
    final ms = msOf(t);
    return switch (this) {
      opening => PathFrame(
        openingMs: ms,
        arrive: phase(ms, HomeEntrance.bubble, AppMotion.homeBubblePop),
      ),
      lessonDone => PathFrame(
        turning: lesson,
        filled: ms > 0,
        pop: phase(ms, Duration.zero, AppMotion.homeStonePop),
        draw: phase(ms, _draw, AppMotion.homeTrailDraw, AppMotion.inOut),
        move: phase(ms, _move, AppMotion.homeRows, AppMotion.homeRowsCurve),
        arrive: phase(ms, _arrive, AppMotion.homeBubblePop),
      ),
      unitDone => PathFrame(
        turning: lesson,
        filled: ms > 0,
        pop: phase(ms, Duration.zero, AppMotion.homeStonePop),
        draw: 0,
        move: 0,
        arrive: 0,
      ),
      arrival => PathFrame(
        arrive: phase(ms, Duration.zero, AppMotion.homeBubblePop),
      ),
    };
  }
}
