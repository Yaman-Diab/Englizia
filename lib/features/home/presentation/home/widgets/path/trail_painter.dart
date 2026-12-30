import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:flutter/rendering.dart';

/// The ribbon through a unit's lessons, dashes along its middle: whole where
/// the learner has been, faint ahead. It comes in from the unit before and
/// goes out to the next in the middle of the land's width, so the units' own
/// pieces make one path.
class TrailPainter extends CustomPainter {
  const TrailPainter({
    required this.geometry,
    required this.drawn,
    required this.trail,
    required this.dashes,
    required this.direction,
    this.from = 0,
    this.reached = false,
    this.left = false,
  });

  final UnitPathGeometry geometry;

  /// How much of each stretch is behind the learner, 0 to 1; stretch `i`
  /// leaves stop `i`.
  final List<double> drawn;
  final Color trail;
  final Color dashes;
  final TextDirection direction;

  /// Where it starts, down from the top: the first unit's at its sign.
  final double from;

  /// The learner has come in, and has gone on to the next unit.
  final bool reached;
  final bool left;

  static const _ribbon = 38.0;
  static const _dash = 4.0;
  static const _long = 7.0;
  static const _gap = 18.0;
  static const _ahead = .7;

  @override
  void paint(Canvas canvas, Size size) {
    final rtl = direction == TextDirection.rtl;
    Offset at(Offset stop) =>
        rtl ? Offset(size.width - stop.dx, stop.dy) : stop;
    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width
      ..color = color;

    final whole = Path();
    final behind = Path();
    final marks = Path();
    void stretch(Offset a, Offset b, double drawn) {
      final middle = (a.dy + b.dy) / 2;
      final piece = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, middle, b.dx, middle, b.dx, b.dy);
      whole.cubicTo(a.dx, middle, b.dx, middle, b.dx, b.dy);
      final metric = piece.computeMetrics().first;
      if (drawn > 0) {
        behind.addPath(
          metric.extractPath(0, metric.length * drawn),
          Offset.zero,
        );
      }
      for (var d = _gap; d < metric.length - _gap; d += _gap) {
        marks.addPath(metric.extractPath(d, d + _long), Offset.zero);
      }
    }

    final points = [
      Offset(size.width / 2, from),
      // Straight behind the sign, then off to the first stop.
      if (geometry.top > from) Offset(size.width / 2, geometry.top),
      ...geometry.stops.map(at),
      Offset(size.width / 2, size.height),
    ];
    final first = points.length - geometry.stops.length - 1;
    whole.moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i + 1 < points.length; i++) {
      stretch(
        points[i],
        points[i + 1],
        i < first
            ? (reached ? 1 : 0)
            : i + 2 == points.length
            ? (left ? 1 : 0)
            : drawn[i - first],
      );
    }
    canvas
      ..save()
      // Where the next unit's piece takes it on, both end square.
      ..clipRect(Rect.fromLTRB(-_ribbon, 0, size.width + _ribbon, size.height));
    canvas
      ..drawPath(
        whole,
        line(trail.withValues(alpha: trail.a * _ahead), _ribbon),
      )
      ..drawPath(behind, line(trail, _ribbon))
      ..drawPath(marks, line(dashes, _dash))
      ..restore();
  }

  @override
  bool shouldRepaint(TrailPainter old) =>
      old.geometry != geometry ||
      old.drawn != drawn ||
      old.trail != trail ||
      old.dashes != dashes ||
      old.direction != direction ||
      old.from != from ||
      old.reached != reached ||
      old.left != left;
}
