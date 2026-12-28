import 'dart:math' as math;
import 'dart:ui';

/// Outlines of one subject that turn into each other: every shape has the same
/// [count] points in the same order, from the middle of its base, up its right
/// side to the tip and down its left. The base is at y 0 and up is negative;
/// one unit is half the resting width.
abstract final class FlameShapes {
  static const count = 12;

  /// At rest: a tongue on the left of the tip, as the app's flame has.
  static const rest = [
    Offset(0, 0),
    Offset(.6, -.1),
    Offset(.98, -.58),
    Offset(.92, -1.12),
    Offset(.58, -1.66),
    Offset(.12, -2.32),
    Offset(-.16, -1.86),
    Offset(-.36, -1.5),
    Offset(-.68, -1.78),
    Offset(-.94, -1.18),
    Offset(-.98, -.58),
    Offset(-.6, -.1),
  ];

  /// Gathered into a pill before the leap.
  static const pill = [
    Offset(0, 0),
    Offset(.72, -.02),
    Offset(1.18, -.3),
    Offset(1.18, -.66),
    Offset(.72, -.94),
    Offset(.2, -.97),
    Offset(-.08, -.97),
    Offset(-.4, -.97),
    Offset(-.72, -.94),
    Offset(-1.18, -.66),
    Offset(-1.18, -.3),
    Offset(-.72, -.02),
  ];

  /// Flat on the ground, its edge thrown up.
  static const splash = [
    Offset(0, 0),
    Offset(.9, -.02),
    Offset(1.55, -.24),
    Offset(1.38, -.5),
    Offset(.78, -.62),
    Offset(.1, -1),
    Offset(-.3, -.74),
    Offset(-.7, -.68),
    Offset(-1.24, -.8),
    Offset(-1.5, -.5),
    Offset(-1.42, -.18),
    Offset(-.8, -.02),
  ];

  /// Shot up, with steps on its sides.
  static const tall = [
    Offset(0, 0),
    Offset(.62, -.08),
    Offset(.94, -.6),
    Offset(.8, -1.5),
    Offset(.5, -2.5),
    Offset(.04, -4.3),
    Offset(-.24, -3.2),
    Offset(-.46, -2.5),
    Offset(-.66, -2.3),
    Offset(-.86, -1.4),
    Offset(-.94, -.6),
    Offset(-.62, -.08),
  ];

  /// A drop falling.
  static const drop = [
    Offset(0, 0),
    Offset(.42, -.1),
    Offset(.62, -.5),
    Offset(.54, -1),
    Offset(.3, -1.6),
    Offset(0, -2.5),
    Offset(-.12, -2),
    Offset(-.24, -1.7),
    Offset(-.36, -1.4),
    Offset(-.54, -1),
    Offset(-.62, -.5),
    Offset(-.42, -.1),
  ];

  /// A little of [rest] swelling to one side: what a press does to it.
  static const puff = [
    Offset(0, 0),
    Offset(.74, -.08),
    Offset(1.2, -.55),
    Offset(1.12, -1.06),
    Offset(.72, -1.5),
    Offset(.2, -1.98),
    Offset(-.2, -1.56),
    Offset(-.46, -1.3),
    Offset(-.84, -1.52),
    Offset(-1.14, -1.04),
    Offset(-1.2, -.55),
    Offset(-.74, -.08),
  ];

  static List<Offset> lerp(List<Offset> a, List<Offset> b, double t) => [
    for (var i = 0; i < count; i++) Offset.lerp(a[i], b[i], t)!,
  ];

  /// [shape] flickering: the higher a point, the further it sways. [turn]
  /// goes round once from 0 to 1.
  static List<Offset> sway(List<Offset> shape, double turn, double amount) => [
    for (final (i, point) in shape.indexed)
      point.translate(
        math.sin(turn * math.pi * 2 + i * .7) * .05 * -point.dy * amount,
        math.sin(turn * math.pi * 4 + i * 1.3) * .03 * -point.dy * amount,
      ),
  ];

  /// How round the outline is at a point: the tips are sharper.
  static double _round(int i) => switch (i) {
    5 || 7 || 8 => .45,
    _ => 1,
  };

  /// [shape] as a closed path, [unit] wide to each side, standing on [foot].
  static Path path(List<Offset> shape, Offset foot, double unit) {
    Offset at(int i) => foot + shape[(i + count) % count] * unit;
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 0; i < count; i++) {
      final next = (i + 1) % count;
      final a = at(i) + (at(i + 1) - at(i - 1)) / 6 * _round(i);
      final b = at(i + 1) - (at(i + 2) - at(i)) / 6 * _round(next);
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, at(i + 1).dx, at(i + 1).dy);
    }
    return path..close();
  }
}

/// One moment of the subject: its outline, how far off the ground its foot is
/// (in units), its size and its turn.
typedef Pose = ({List<Offset> shape, double lift, double size, double turn});

/// The poses of a celebration's subject by time, the same for every kind.
Pose poseAt(double ms) {
  const keys = <(double, List<Offset>, double, double, double)>[
    // at, shape, lift, size, turn
    (0, FlameShapes.rest, 0, 1, 0),
    (620, FlameShapes.rest, 0, 1, 0),
    (740, FlameShapes.pill, 0, 1, 0),
    (960, FlameShapes.pill, 0, 1.06, 0),
    (1040, FlameShapes.rest, .5, .5, -.35),
    (1200, FlameShapes.rest, 2.9, .56, .5),
    (1360, FlameShapes.rest, 3.3, .6, .08),
    (1500, FlameShapes.rest, 3.1, .6, 0),
    (1690, FlameShapes.drop, .1, .7, 0),
    (1720, FlameShapes.splash, 0, 1, 0),
    (2020, FlameShapes.splash, 0, .94, 0),
    (2140, FlameShapes.tall, 0, .84, 0),
    (2400, FlameShapes.tall, 0, .94, 0),
    (2560, FlameShapes.puff, 0, 1, 0),
    (2700, FlameShapes.rest, 0, 1.06, 0),
    (2820, FlameShapes.rest, 0, 1, 0),
  ];
  for (var i = 1; i < keys.length; i++) {
    final (from, shapeA, liftA, sizeA, turnA) = keys[i - 1];
    final (to, shapeB, liftB, sizeB, turnB) = keys[i];
    if (ms > to) continue;
    final t = ((ms - from) / (to - from)).clamp(0.0, 1.0);
    final eased = t * t * (3 - 2 * t);
    return (
      shape: FlameShapes.lerp(shapeA, shapeB, eased),
      lift: lerpDouble(liftA, liftB, eased)!,
      size: lerpDouble(sizeA, sizeB, eased)!,
      turn: lerpDouble(turnA, turnB, eased)!,
    );
  }
  return (shape: FlameShapes.rest, lift: 0, size: 1, turn: 0);
}
