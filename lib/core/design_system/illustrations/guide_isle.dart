import 'package:flutter/widgets.dart';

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
