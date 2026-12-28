import 'dart:math' as math;

import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/subject_ink.dart';
import 'package:englizia/features/celebrations/presentation/celebration/motion/celebration_timeline.dart';
import 'package:englizia/features/celebrations/presentation/celebration/paint/morph.dart';
import 'package:flutter/material.dart';

/// Where a celebration's subject stands in its box, and how big it is.
abstract final class SubjectBox {
  static const width = 360.0;
  static const height = 296.0;
  static const foot = 270.0;

  /// Half the subject's resting width.
  static const unit = 54.0;

  static Offset footOf(Size size) => Offset(size.width / 2, foot);
}

/// What flies around the subject: sparks for a flame, flakes for ice, scraps
/// of paper for a medal.
enum Scatter { sparks, flakes, confetti }

/// Around and under every subject: its light on the ground, the ribbons that
/// wind about it as it leaps, the shock as it lands, and what it throws off.
class EffectsPainter extends CustomPainter {
  EffectsPainter({
    required this.ms,
    required this.ink,
    required this.scatter,
    required this.poke,
    required this.leaving,
    this.middle = 38,
    this.accents = const [],
  });

  final double ms;
  final SubjectInk ink;
  final Scatter scatter;

  /// How far a press's own throw has gone; 0 when there is none.
  final double poke;

  /// How far the subject has gone out, from 0 to 1.
  final double leaving;

  /// How high the subject's own middle is over its foot in the air.
  final double middle;

  /// More colours for [Scatter.confetti].
  final List<Color> accents;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = SubjectBox.footOf(size);
    final pose = poseAt(ms);
    final body = foot.translate(0, -pose.lift * SubjectBox.unit);
    _shock(canvas, foot);
    _ground(canvas, foot, pose);
    _ribbons(canvas, body.translate(0, -middle));
    // The charge let go, the landing, and the settling.
    _throw(canvas, foot, Beat.at(ms, 990, 1560), reach: 70, seed: 3);
    _throw(canvas, foot, Beat.at(ms, Beat.land, 2250), reach: 120, seed: 11);
    _throw(
      canvas,
      foot.translate(0, -100),
      Beat.at(ms, 2440, 3250),
      reach: 104,
      seed: 23,
    );
    if (poke > 0) {
      _throw(canvas, foot.translate(0, -60), poke, reach: 96, seed: 41);
    }
    if (leaving > .55) _goneOut(canvas, foot, (leaving - .55) / .45);
  }

  void _ground(Canvas canvas, Offset foot, Pose pose) {
    final lit = Beat.at(ms, 800, 960);
    final near = 1 / (1 + pose.lift * .55);
    final wide = pose.shape[2].dx * SubjectBox.unit * .92 * pose.size;
    canvas.drawOval(
      Rect.fromCenter(
        center: foot.translate(0, 1),
        width: math.max(22, wide * 2 * near) * (1 - leaving),
        height: 15 * near * (1 - leaving),
      ),
      Paint()
        ..color = Color.lerp(ink.off.withValues(alpha: .3), ink.glow, lit)!,
    );
  }

  /// A half ring opening over the ground, thinner as it goes.
  void _shock(Canvas canvas, Offset foot) {
    final t = Beat.at(ms, Beat.land, 2120, AppMotion.smoothOut);
    if (t <= 0 || t >= 1) return;
    canvas.drawArc(
      Rect.fromCircle(center: foot.translate(0, -8), radius: 64 + 84 * t),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = ink.glow
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 17 * (1 - t) + .8,
    );
  }

  /// Crescents winding about [centre] through the leap, tapered at both ends.
  void _ribbons(Canvas canvas, Offset centre) {
    final t = Beat.at(ms, Beat.leap, Beat.land);
    if (t <= 0 || t >= 1) return;
    final shown = math.sin(math.pi * math.min(1, t * 1.05));
    final turn = -math.pi * .6 + math.pi * 3.4 * AppMotion.out.transform(t);
    for (final (phase, radius, sweep, width) in const [
      (0.0, 58.0, 2.1, 17.0),
      (2.5, 71.0, 1.5, 9.0),
      (4.3, 48.0, 1.2, 11.0),
      (5.4, 84.0, .8, 5.0),
    ]) {
      final path = Path();
      final inner = <Offset>[];
      const steps = 14;
      for (var i = 0; i <= steps; i++) {
        final along = i / steps;
        final angle = turn + phase + sweep * shown * along;
        final half = width / 2 * shown * math.sin(math.pi * along);
        final way = Offset(math.cos(angle), math.sin(angle) * .86);
        final outer = centre + way * (radius + half);
        i == 0
            ? path.moveTo(outer.dx, outer.dy)
            : path.lineTo(outer.dx, outer.dy);
        inner.add(centre + way * (radius - half));
      }
      for (final point in inner.reversed) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path..close(), Paint()..color = ink.outer);
    }
  }

  void _throw(
    Canvas canvas,
    Offset from,
    double t, {
    required double reach,
    required int seed,
  }) {
    if (t <= 0 || t >= 1) return;
    final random = math.Random(seed);
    final out = AppMotion.out.transform(t);
    final fade = 1 - t * t;
    const count = 13;
    for (var i = 0; i < count; i++) {
      final angle =
          -math.pi * (.08 + .84 * (i + random.nextDouble() * .8) / count);
      final far = reach * (.55 + random.nextDouble() * .6);
      final size = 2.0 + random.nextDouble() * 3;
      final spin = random.nextDouble() * math.pi * 2 + t * 5;
      final at =
          from +
          Offset(math.cos(angle), math.sin(angle)) * far * out +
          Offset(0, 46 * t * t);
      final color = switch (scatter) {
        Scatter.confetti => [ink.outer, ...accents][i % (accents.length + 1)],
        _ => i.isEven ? ink.outer : ink.middle,
      };
      final paint = Paint()..color = color.withValues(alpha: fade);
      switch (scatter) {
        case Scatter.sparks:
          // A streak along its way, shrinking to a dot.
          final way = Offset(math.cos(angle), math.sin(angle));
          canvas.drawLine(
            at,
            at - way * (size * 3.2 * (1 - t)),
            paint
              ..strokeWidth = size * (1 - t * .5)
              ..strokeCap = StrokeCap.round,
          );
        case Scatter.flakes:
          flake(canvas, at, size * 1.9 * (1 - t * .3), spin, paint);
        case Scatter.confetti:
          canvas
            ..save()
            ..translate(at.dx, at.dy)
            ..rotate(spin)
            ..scale(1, math.cos(spin * 1.7).abs() * .8 + .2)
            ..drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(
                  center: Offset.zero,
                  width: size * 2.4,
                  height: size * 1.5,
                ),
                const Radius.circular(1.5),
              ),
              paint,
            )
            ..restore();
      }
    }
  }

  /// Six arms from [centre].
  static void flake(
    Canvas canvas,
    Offset centre,
    double radius,
    double turn,
    Paint paint,
  ) {
    paint
      ..strokeWidth = math.max(1.2, radius * .28)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final arm = Offset.fromDirection(turn + i * math.pi / 3, radius);
      canvas.drawLine(centre - arm, centre + arm, paint);
    }
  }

  /// The last of it: a star with four points, shrinking between two dots.
  void _goneOut(Canvas canvas, Offset foot, double t) {
    final paint = Paint()..color = ink.outer.withValues(alpha: 1 - t * t);
    final centre = foot.translate(0, -20);
    final r = 17 * math.sin(math.pi * math.min(1, .35 + t * .65));
    final star = Path()..moveTo(centre.dx, centre.dy - r);
    for (final (x, y) in const [
      (1.0, 0.0),
      (0.0, 1.0),
      (-1.0, 0.0),
      (0.0, -1.0),
    ]) {
      star.quadraticBezierTo(
        centre.dx,
        centre.dy,
        centre.dx + x * r,
        centre.dy + y * r,
      );
    }
    canvas.drawPath(star, paint);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawCircle(
        centre.translate(side * (18 + 16 * t), 2),
        2.4 * (1 - t),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(EffectsPainter old) =>
      old.ms != ms ||
      old.poke != poke ||
      old.leaving != leaving ||
      old.ink != ink;
}
