import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:flutter/rendering.dart';

/// The line through a unit's lessons: solid where the learner has been,
/// dotted ahead, stopping short of the words under the current lesson.
class TrailPainter extends CustomPainter {
  const TrailPainter({
    required this.geometry,
    required this.drawn,
    required this.done,
    required this.ahead,
    required this.direction,
  });

  final UnitPathGeometry geometry;

  /// How much of each stretch is behind the learner, 0 to 1; stretch `i`
  /// leaves stop `i`.
  final List<double> drawn;
  final Color done;
  final Color ahead;
  final TextDirection direction;

  static const _solid = 12.0;
  static const _dot = 4.5;
  static const _gap = 18.0;
  static const _clear = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final rtl = direction == TextDirection.rtl;
    Offset at(Offset stop) =>
        rtl ? Offset(size.width - stop.dx, stop.dy) : stop;
    final label = geometry.label;
    final words = label == null
        ? null
        : Rect.fromCenter(
            center: at(label.center),
            width: label.width,
            height: label.height,
          ).inflate(_clear);
    final solid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = _solid
      ..color = done;
    final dots = Paint()..color = ahead;
    for (var i = 0; i + 1 < geometry.stops.length; i++) {
      final a = at(geometry.stops[i]);
      final b = at(geometry.stops[i + 1]);
      final middle = (a.dy + b.dy) / 2;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, middle, b.dx, middle, b.dx, b.dy);
      final metric = path.computeMetrics().first;
      final behind = metric.length * drawn[i];
      if (behind > 0) canvas.drawPath(metric.extractPath(0, behind), solid);
      // The current stop's ring is clear of them too.
      final start = i == geometry.current ? UnitPathGeometry.ring : 0;
      for (var d = _gap; d < metric.length; d += _gap) {
        if (d < start || d < behind + _solid) continue;
        final point = metric.getTangentForOffset(d)!.position;
        if (words != null && words.contains(point)) continue;
        canvas.drawCircle(point, _dot, dots);
      }
    }
  }

  @override
  bool shouldRepaint(TrailPainter old) =>
      old.geometry != geometry ||
      old.drawn != drawn ||
      old.done != done ||
      old.ahead != ahead ||
      old.direction != direction;
}

/// The guide's own little island, flat: a shore, sand and grass.
class GuideIslePainter extends CustomPainter {
  const GuideIslePainter({
    required this.shore,
    required this.edge,
    required this.sand,
    required this.grass,
  });

  final Color shore;
  final Color edge;
  final Color sand;
  final Color grass;

  @override
  void paint(Canvas canvas, Size size) {
    void oval(double inset, double top, double bottom, Color color) {
      final rect = Rect.fromLTRB(
        size.width * inset,
        size.height * top,
        size.width * (1 - inset),
        size.height * bottom,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect,
          Radius.elliptical(rect.width / 2, size.height * .4),
        ),
        Paint()..color = color,
      );
    }

    oval(0, .26, .98, shore);
    oval(.05, .15, .92, edge);
    oval(.05, .05, .82, sand);
    oval(.11, .03, .77, grass);
  }

  @override
  bool shouldRepaint(GuideIslePainter old) =>
      old.shore != shore ||
      old.edge != edge ||
      old.sand != sand ||
      old.grass != grass;
}
