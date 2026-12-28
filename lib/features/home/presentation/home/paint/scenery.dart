import 'package:englizia/features/home/presentation/home/paint/island_colors.dart';
import 'package:flutter/widgets.dart';

// ASSUMPTION(design): the design draws tufts alone; what grows on an island is
// after the owner's reference, in the island's own shades.

/// What stands on an island and tells it from its neighbours.
enum Landmark {
  palm,
  hut,
  hills,
  palms;

  /// The one of unit [index], so a level's islands differ in turn.
  static Landmark of(int index) => values[index % values.length];
}

/// Draws what grows and stands on an island, each on its foot, in [shades]:
/// it greys with its island.
final class Scenery {
  Scenery(this._canvas, this.shades, {required this.snow});

  final Canvas _canvas;
  final IslandShades shades;

  /// The hills' caps.
  final Color snow;

  Paint _fill(Color color) => Paint()..color = color;

  Paint _line(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void landmark(Landmark mark, Offset foot) {
    switch (mark) {
      case Landmark.palm:
        palm(foot);
      case Landmark.hut:
        hut(foot);
      case Landmark.hills:
        hills(foot);
      case Landmark.palms:
        palm(foot + const Offset(9, -4), size: .75, lean: -1);
        palm(foot - const Offset(5, 0));
    }
  }

  /// About 40 high at [size] 1, leaning to the right, or the left by [lean] -1.
  void palm(Offset foot, {double size = 1, double lean = 1}) {
    _canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..scale(size * lean, size)
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(1, -16, 6, -29),
        _line(shades.trunk, 4),
      );
    const crown = Offset(6, -30);
    final leaf = _fill(shades.grassDeep);
    for (final (tip, bend) in const [
      (Offset(-17, 5), Offset(-9, -10)),
      (Offset(-11, -9), Offset(-3, -14)),
      (Offset(17, 7), Offset(10, -9)),
      (Offset(12, -8), Offset(5, -13)),
      (Offset(2, 13), Offset(10, 2)),
    ]) {
      _canvas.drawPath(
        Path()
          ..moveTo(crown.dx, crown.dy)
          ..quadraticBezierTo(
            crown.dx + bend.dx,
            crown.dy + bend.dy,
            crown.dx + tip.dx,
            crown.dy + tip.dy,
          )
          ..quadraticBezierTo(
            crown.dx + bend.dx * .55,
            crown.dy + bend.dy * .1 + 1,
            crown.dx,
            crown.dy,
          )
          ..close(),
        leaf,
      );
    }
    _canvas.restore();
  }

  /// A hut 30 wide and 25 high under a thatched roof.
  void hut(Offset foot) {
    _canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..drawRect(const Rect.fromLTRB(-10, -14, 10, 0), _fill(shades.sand))
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          -3,
          -9,
          3,
          0,
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        _fill(shades.trunk),
      )
      ..drawPath(
        Path()
          ..moveTo(-15, -12)
          ..lineTo(0, -26)
          ..lineTo(15, -12)
          ..close(),
        _fill(shades.trunk),
      )
      ..restore();
    bush(foot + const Offset(-14, 1), size: .7);
  }

  /// Two hills, the taller 26 high with a white cap.
  void hills(Offset foot) {
    Path peak(double x, double half, double high) => Path()
      ..moveTo(x - half, 0)
      ..quadraticBezierTo(x - half * .35, -high * .75, x, -high)
      ..quadraticBezierTo(x + half * .35, -high * .75, x + half, 0)
      ..close();
    _canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..drawPath(peak(9, 14, 17), _fill(shades.grassDeep))
      ..drawPath(peak(-5, 17, 27), _fill(shades.grassDeep))
      ..drawPath(
        Path()
          ..moveTo(-10.5, -19)
          ..quadraticBezierTo(-7, -25, -5, -27)
          ..quadraticBezierTo(-3, -25, .5, -19)
          ..lineTo(-3, -21)
          ..lineTo(-5.5, -18)
          ..lineTo(-8, -21)
          ..close(),
        _fill(snow),
      )
      ..restore();
  }

  void bush(Offset foot, {double size = 1}) {
    final leaf = _fill(shades.grassDeep);
    _canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..scale(size)
      ..drawCircle(const Offset(-7, -4), 5, leaf)
      ..drawCircle(const Offset(0, -7), 7, leaf)
      ..drawCircle(const Offset(8, -4), 5, leaf)
      ..drawRRect(
        RRect.fromLTRBR(-12, -5, 13, 1, const Radius.circular(3)),
        leaf,
      )
      ..restore();
  }

  void rocks(Offset foot) {
    _canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..drawPath(
        Path()
          ..moveTo(-9, 0)
          ..lineTo(-5, -8)
          ..lineTo(0, -10)
          ..lineTo(5, 0)
          ..close(),
        _fill(shades.trunk),
      )
      ..drawPath(
        Path()
          ..moveTo(1, 0)
          ..lineTo(5, -6)
          ..lineTo(9, -5)
          ..lineTo(12, 0)
          ..close(),
        _fill(shades.sandEdge),
      )
      ..restore();
  }
}
