import 'dart:math' as math;

import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/features/celebrations/presentation/celebration/motion/celebration_timeline.dart';
import 'package:englizia/features/celebrations/presentation/celebration/paint/effects_painter.dart';
import 'package:englizia/features/celebrations/presentation/celebration/paint/morph.dart';
import 'package:flutter/material.dart';

/// A medal's moment: a blank disc that spins up through the air, comes down
/// as a stamp, and opens its rim and ribbons as it lands.
@immutable
final class MedalPose {
  const MedalPose._({
    required this.lift,
    required this.width,
    required this.height,
    required this.color,
    required this.rim,
    required this.ribbons,
    required this.rays,
    required this.shine,
  });

  factory MedalPose.at(
    double ms, {
    double idle = 0,
    double poke = 0,
    double leaving = 0,
  }) {
    double at(double from, double to, [Curve curve = AppMotion.inOut]) =>
        Beat.at(ms, from, to, curve);
    // Blank, it turns a little on its edge as if waiting.
    final waiting = ms < Beat.squash
        ? math.cos(ms / Beat.squash * math.pi * 2) * .06 + .94
        : 1.0;
    final gathered = at(Beat.squash, Beat.charge) * (1 - at(960, 1060));
    final flips = at(Beat.leap, Beat.fall, AppMotion.out) * 3;
    // Towards the eye at the top, then down hard.
    final near = at(Beat.leap, Beat.fall) * .3 * (1 - at(1540, Beat.land));
    final flat =
        at(Beat.land - 20, Beat.land + 30) *
        (1 - at(Beat.land + 60, Beat.shoot, AppMotion.overshoot));
    final hop =
        math.sin(math.pi * at(Beat.shoot, Beat.settle, AppMotion.linear)) * .5;
    final turn = poke > 0 ? AppMotion.inOut.transform(poke) : 0.0;
    final spin = math.cos((flips * 2 + turn * 2) * math.pi).abs();
    final gone = Beat.at(leaving, .4, .62, AppMotion.easeIn);
    final pressed = Beat.at(leaving, 0, .34, AppMotion.inOut) * (1 - gone);
    final size = (1 + near) * (1 - gone);
    return MedalPose._(
      lift:
          poseAt(ms).lift.clamp(0, 9) * (ms < Beat.land ? 1 : 0) +
          hop +
          math.sin(math.pi * turn) * .5,
      width:
          math.max(.05, waiting * spin) *
          (1 + gathered * .16 + flat * .2 + pressed * .14) *
          size,
      height: (1 - gathered * .4 - flat * .24 - pressed * .34) * size,
      color: at(800, 960, AppMotion.linear),
      rim: at(Beat.land - 30, 1960, AppMotion.overshoot),
      ribbons: at(1780, 2300, AppMotion.overshoot) * (1 - pressed),
      rays: at(Beat.shoot, Beat.rest, AppMotion.out) * (1 - leaving),
      shine: ms < Beat.end ? at(2300, 2950) : Beat.at(idle, .1, .42),
    );
  }

  /// Off the ground, in [SubjectBox.unit]s.
  final double lift;

  /// Its size across and up, 1 at rest.
  final double width;
  final double height;

  /// From blank to its colour.
  final double color;
  final double rim;
  final double ribbons;
  final double rays;
  final double shine;
}

/// The light behind a medal, turning by one ray each round of [idle] so the
/// loop has no seam.
class RaysPainter extends CustomPainter {
  const RaysPainter({
    required this.centre,
    required this.grown,
    required this.idle,
    required this.color,
  });

  final Offset centre;
  final double grown;
  final double idle;
  final Color color;

  static const _rays = 12;
  static const _reach = 138.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (grown <= 0) return;
    const step = math.pi * 2 / _rays;
    final path = Path();
    for (var i = 0; i < _rays; i++) {
      final angle = (i + idle) * step;
      final far = _reach * grown;
      path
        ..moveTo(centre.dx, centre.dy)
        ..lineTo(
          centre.dx + math.cos(angle - step * .22) * far,
          centre.dy + math.sin(angle - step * .22) * far,
        )
        ..lineTo(
          centre.dx + math.cos(angle + step * .22) * far,
          centre.dy + math.sin(angle + step * .22) * far,
        )
        ..close();
    }
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: .4), color.withValues(alpha: 0)],
          stops: const [.4, 1],
        ).createShader(Rect.fromCircle(center: centre, radius: _reach)),
    );
  }

  @override
  bool shouldRepaint(RaysPainter old) =>
      old.grown != grown || old.idle != idle || old.color != color;
}

/// A band of light crossing a medal's round face.
class ShinePainter extends CustomPainter {
  const ShinePainter({required this.at, required this.color});

  final double at;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (at <= 0 || at >= 1) return;
    final face = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide * .4,
    );
    final x = face.left - face.width * .6 + face.width * 2 * at;
    canvas
      ..clipPath(Path()..addOval(face))
      ..drawPath(
        Path()..addPolygon([
          Offset(x, face.bottom),
          Offset(x + face.width * .22, face.bottom),
          Offset(x + face.width * .62, face.top),
          Offset(x + face.width * .4, face.top),
        ], true),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(ShinePainter old) => old.at != at || old.color != color;
}
