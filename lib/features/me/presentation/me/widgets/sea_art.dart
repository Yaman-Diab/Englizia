import 'dart:math' as math;

import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/material.dart';

/// «أنا»'s head: a blue sea under clouds, and the guide on a small island
/// with a barn and a tree.
class SeaBand extends StatefulWidget {
  const SeaBand({
    required this.height,
    required this.islandEnd,
    this.guide,
    this.guideSize = 0,
    this.drift = false,
    super.key,
  });

  final double height;

  /// From the page's end to the island's middle.
  final double islandEnd;

  /// Who stands on it, [guideSize] high.
  final Widget? guide;
  final double guideSize;

  /// The waves drift once: the day's first view.
  final bool drift;

  /// The island's middle on a phone.
  static const island = 96.0;

  /// The island's grass over the band's foot, clear of the sheet's shoulders.
  static const _ground = 52.0;

  @override
  State<SeaBand> createState() => _SeaBandState();
}

class _SeaBandState extends State<SeaBand> with SingleTickerProviderStateMixin {
  late final _waves = AnimationController(
    vsync: this,
    duration: AppMotion.meWaves,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.drift &&
        !AppMotion.reduceMotion(context) &&
        !_waves.isAnimating) {
      _waves.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _waves.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final land = LandPalette.of(context);
    final guide = widget.guide;
    const ground = SeaBand._ground;
    // Its place is by the middle; a drawing is placed by its own edge.
    Widget on(Drawing drawing, double height, double aside) =>
        PositionedDirectional(
          bottom: ground,
          end: widget.islandEnd + aside - height * drawing.ratio / 2,
          child: DrawingView(drawing, height: height),
        );
    return ExcludeSemantics(
      child: SizedBox(
        height: widget.height,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _waves,
                builder: (context, _) => CustomPaint(
                  painter: _SeaPainter(
                    tone: colors.primary,
                    cloud: colors.onPrimaryStrong,
                    sand: land.trail,
                    grass: land.hills.$2,
                    dark: Theme.of(context).brightness == Brightness.dark,
                    islandEnd: widget.islandEnd,
                    drift: AppMotion.meWavesCurve.transform(_waves.value),
                    fromLeft: Directionality.of(context) == TextDirection.rtl,
                  ),
                ),
              ),
            ),
            on(Drawing.tree, 46, -56),
            on(Drawing.barn, 44, -22),
            if (guide != null)
              PositionedDirectional(
                bottom: ground - 8,
                end: widget.islandEnd + 14 - widget.guideSize / 2,
                child: guide,
              ),
          ],
        ),
      ),
    );
  }
}

class _SeaPainter extends CustomPainter {
  const _SeaPainter({
    required this.tone,
    required this.cloud,
    required this.sand,
    required this.grass,
    required this.dark,
    required this.islandEnd,
    required this.drift,
    required this.fromLeft,
  });

  final ToneColors tone;
  final Color cloud;
  final Color sand;
  final Color grass;
  final bool dark;
  final double islandEnd;
  final double drift;

  /// The page's end is on the left: Arabic.
  final bool fromLeft;

  static const _wave = 48.0;

  void _waveAt(Canvas canvas, Size size, double y, double shift, Color color) {
    final path = Path()..moveTo(-_wave * 2 + shift, y);
    for (var x = -_wave * 2; x < size.width + _wave * 2; x += _wave * 2) {
      path
        ..relativeQuadraticBezierTo(_wave / 2, -12, _wave, 0)
        ..relativeQuadraticBezierTo(_wave / 2, 12, _wave, 0);
    }
    path
      ..lineTo(size.width + _wave * 4, size.height)
      ..lineTo(-_wave * 4, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _cloudAt(Canvas canvas, Offset at, double scale, double alpha) {
    final paint = Paint()..color = cloud.withValues(alpha: alpha);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale)
      ..saveLayer(null, paint);
    final white = Paint()..color = cloud;
    canvas
      ..drawCircle(const Offset(-20, 4), 13, white)
      ..drawCircle(const Offset(0, -4), 19, white)
      ..drawCircle(const Offset(21, 4), 14, white)
      ..drawRRect(
        RRect.fromLTRBR(-34, 2, 36, 18, const Radius.circular(8)),
        white,
      )
      ..restore()
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final low = size.height;
    double x(double end) => fromLeft ? end : size.width - end;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? [tone.surface, tone.edge]
              // Pale enough for the guide, blue too, to stand out.
              : [
                  Color.lerp(tone.fill, cloud, .3)!,
                  Color.lerp(tone.fill, cloud, .62)!,
                ],
        ).createShader(Offset.zero & size),
    );
    final air = dark ? .3 : 1.0;
    _cloudAt(canvas, Offset(x(islandEnd + 124), low - 146), .8, .85 * air);
    _cloudAt(canvas, Offset(x(islandEnd + 214), low - 116), .6, .7 * air);
    if (size.width > 600) {
      _cloudAt(canvas, Offset(x(islandEnd + 420), low - 150), .9, .8 * air);
    }
    final shift = _wave * 2 * drift;
    _waveAt(
      canvas,
      size,
      low - 66,
      shift - _wave,
      Color.lerp(tone.fill, tone.strong, dark ? 1 : .5)!,
    );
    final middle = x(islandEnd);
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: Offset(middle, low - SeaBand._ground + 7),
          width: 172,
          height: 34,
        ),
        Paint()..color = sand,
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(middle, low - SeaBand._ground + 1),
          width: 144,
          height: 25,
        ),
        Paint()..color = grass,
      );
    _waveAt(
      canvas,
      size,
      low - 34,
      -shift,
      dark ? Color.lerp(tone.strong, tone.edge, .5)! : tone.strong,
    );
  }

  @override
  bool shouldRepaint(_SeaPainter old) =>
      old.drift != drift ||
      old.tone != tone ||
      old.dark != dark ||
      old.sand != sand ||
      old.islandEnd != islandEnd ||
      old.fromLeft != fromLeft;
}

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
