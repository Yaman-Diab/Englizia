import 'dart:math' as math;

import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/material.dart';

/// A track's units as a chain of islands on its blue card: those reached in
/// green, a flag and a pulsing ring at the current one, the rest faint. It
/// fits any number of units, smaller as there are more.
class IslandChain extends StatefulWidget {
  const IslandChain({required this.unit, required this.units, super.key});

  final int unit;
  final int units;

  static const height = 82.0;

  @override
  State<IslandChain> createState() => _IslandChainState();
}

class _IslandChainState extends State<IslandChain>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.meIslandPulse,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotion(context)) {
      _pulse.value = 0;
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: IslandChain.height,
    child: AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) => CustomPaint(
        size: Size.infinite,
        painter: _ChainPainter(
          unit: widget.unit,
          units: widget.units,
          line: context.colors.onPrimaryStrong,
          pulse: _pulse.value,
          fromRight: Directionality.of(context) == TextDirection.rtl,
        ),
      ),
    ),
  );
}

class _ChainPainter extends CustomPainter {
  const _ChainPainter({
    required this.unit,
    required this.units,
    required this.line,
    required this.pulse,
    required this.fromRight,
  });

  final int unit;
  final int units;
  final Color line;
  final double pulse;
  final bool fromRight;

  static const _pad = 26.0;

  /// The islands are at their full size this far apart.
  static const _apart = 40.0;
  static const _dot = 2.0;
  static const _dotGap = 11.0;
  static const _widest = 520.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (units < 1) return;
    // The card is blue in the dark too: the islands keep their daylight.
    const land = LandPalette.light;
    final width = math.min(size.width, _widest);
    final step = units == 1 ? 0.0 : (width - _pad * 2) / (units - 1);
    final z = units == 1 ? 1.0 : (step / _apart).clamp(.35, 1.0);
    final sway = 7 * z;
    final points = [
      for (var i = 0; i < units; i++)
        Offset(
          fromRight ? size.width - _pad - i * step : _pad + i * step,
          54 + (i.isOdd ? -sway : sway),
        ),
    ];
    final dots = Paint()..color = line.withValues(alpha: .6);
    for (var i = 1; i < units; i++) {
      final (a, b) = (points[i - 1], points[i]);
      final mid = (a.dx + b.dx) / 2;
      final way = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
      for (final metric in way.computeMetrics()) {
        for (var at = 0.0; at <= metric.length; at += _dotGap * z) {
          final point = metric.getTangentForOffset(at)?.position;
          if (point != null) canvas.drawCircle(point, _dot * z, dots);
        }
      }
    }
    void isle(Offset at, double width, double height, Color color) =>
        canvas.drawOval(
          Rect.fromCenter(center: at, width: width, height: height),
          Paint()..color = color,
        );
    for (final (i, at) in points.indexed) {
      if (i >= unit) {
        isle(
          at + Offset(0, 5 * z),
          30 * z,
          14 * z,
          // Faint, and still seen over the blue.
          Color.lerp(line.withValues(alpha: 0), line, .38)!,
        );
        continue;
      }
      final current = i == unit - 1;
      final (sandWide, sandHigh) = current ? (48.0, 20.0) : (30.0, 14.0);
      final (grassWide, grassHigh) = current ? (36.0, 14.0) : (22.0, 9.0);
      if (current && pulse > 0) {
        final grow = 1 + .5 * pulse;
        canvas.drawOval(
          Rect.fromCenter(
            center: at + Offset(0, 5 * z),
            width: sandWide * z * grow,
            height: sandHigh * z * grow,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = line.withValues(alpha: .9 * (1 - pulse)),
        );
      }
      isle(at + Offset(0, 5 * z), sandWide * z, sandHigh * z, land.trail);
      isle(at + Offset(0, 2 * z), grassWide * z, grassHigh * z, land.hills.$2);
      if (!current) continue;
      // The flag keeps its size however many units there are.
      final m = math.max(.75, z);
      final top = at.dy - 34 * m;
      canvas
        ..drawLine(
          Offset(at.dx, at.dy + z),
          Offset(at.dx, top),
          Paint()
            ..color = line
            ..strokeWidth = 3.5 * m
            ..strokeCap = StrokeCap.round,
        )
        ..drawPath(
          Path()
            ..moveTo(at.dx, top)
            ..relativeLineTo(22 * m, 0)
            ..relativeLineTo(-6 * m, 7 * m)
            ..relativeLineTo(6 * m, 7 * m)
            ..relativeLineTo(-22 * m, 0)
            ..close(),
          Paint()
            ..color = LandPalette.flag
            ..strokeJoin = StrokeJoin.round,
        );
    }
  }

  @override
  bool shouldRepaint(_ChainPainter old) =>
      old.pulse != pulse ||
      old.unit != unit ||
      old.units != units ||
      old.line != line ||
      old.fromRight != fromRight;
}
