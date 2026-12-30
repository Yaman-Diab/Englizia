import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:flutter/rendering.dart';

/// The ribbon through a unit's lessons, dashes along its middle: whole where
/// the learner has been, faint ahead.
class TrailPainter extends CustomPainter {
  const TrailPainter({
    required this.geometry,
    required this.drawn,
    required this.trail,
    required this.dashes,
    required this.direction,
  });

  final UnitPathGeometry geometry;

  /// How much of each stretch is behind the learner, 0 to 1; stretch `i`
  /// leaves stop `i`.
  final List<double> drawn;
  final Color trail;
  final Color dashes;
  final TextDirection direction;

  static const _ribbon = 38.0;
  static const _dash = 4.0;
  static const _long = 7.0;
  static const _gap = 18.0;
  static const _ahead = .7;

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.stops.length < 2) return;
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
    for (var i = 0; i + 1 < geometry.stops.length; i++) {
      final a = at(geometry.stops[i]);
      final b = at(geometry.stops[i + 1]);
      final middle = (a.dy + b.dy) / 2;
      final stretch = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, middle, b.dx, middle, b.dx, b.dy);
      if (i == 0) whole.moveTo(a.dx, a.dy);
      whole.cubicTo(a.dx, middle, b.dx, middle, b.dx, b.dy);
      final metric = stretch.computeMetrics().first;
      if (drawn[i] > 0) {
        behind.addPath(
          metric.extractPath(0, metric.length * drawn[i]),
          Offset.zero,
        );
      }
      for (var d = _gap; d < metric.length - _gap; d += _gap) {
        marks.addPath(metric.extractPath(d, d + _long), Offset.zero);
      }
    }
    canvas
      ..drawPath(
        whole,
        line(trail.withValues(alpha: trail.a * _ahead), _ribbon),
      )
      ..drawPath(behind, line(trail, _ribbon))
      ..drawPath(marks, line(dashes, _dash));
  }

  @override
  bool shouldRepaint(TrailPainter old) =>
      old.geometry != geometry ||
      old.drawn != drawn ||
      old.trail != trail ||
      old.dashes != dashes ||
      old.direction != direction;
}
