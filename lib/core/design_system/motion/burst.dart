import 'dart:math' as math;

import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/widgets.dart';

/// A few small sparks leave [child]'s edges and fade, once, when [on] turns
/// true. Never on the first build, and not at all under reduce motion.
class Burst extends StatefulWidget {
  const Burst({
    required this.on,
    required this.color,
    required this.child,
    super.key,
  });

  final bool on;
  final Color color;
  final Widget child;

  @override
  State<Burst> createState() => _BurstState();
}

class _BurstState extends State<Burst> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: AppMotion.burst,
    value: 1,
  );

  @override
  void didUpdateWidget(Burst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.on && !oldWidget.on && !AppMotion.reduceMotion(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _SparksPainter(_controller, widget.color),
    child: widget.child,
  );
}

class _SparksPainter extends CustomPainter {
  _SparksPainter(this.time, this.color) : super(repaint: time);

  final Animation<double> time;
  final Color color;

  /// Where each spark starts, from -1 to 1 across the card's half width and
  /// height, and its size: uneven, so they don't read as a frame.
  static const _sparks = [
    (Offset(-.72, -1), 3.0),
    (Offset(-.18, -1), 2.0),
    (Offset(.46, -1), 3.5),
    (Offset(1, -.35), 2.5),
    (Offset(1, .5), 2.0),
    (Offset(.62, 1), 3.0),
    (Offset(-.05, 1), 2.5),
    (Offset(-.58, 1), 2.0),
    (Offset(-1, .3), 3.5),
    (Offset(-1, -.45), 2.0),
  ];
  static const _reach = 13.0;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    if (t >= 1) return;
    final out = AppMotion.out.transform(t);
    final paint = Paint()..color = color.withValues(alpha: 1 - t * t);
    final half = size.center(Offset.zero);
    for (final (from, radius) in _sparks) {
      final start = half + Offset(from.dx * half.dx, from.dy * half.dy);
      final way = Offset(
        from.dx.abs() == 1 ? from.dx : from.dx * .4,
        from.dy.abs() == 1 ? from.dy : from.dy * .4,
      );
      canvas.drawCircle(
        start + way * (_reach * out),
        radius * math.sin(math.pi * (.25 + .75 * t)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SparksPainter old) => color != old.color;
}
