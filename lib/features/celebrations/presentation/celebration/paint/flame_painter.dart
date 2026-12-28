import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/subject_ink.dart';
import 'package:englizia/features/celebrations/presentation/celebration/motion/celebration_timeline.dart';
import 'package:englizia/features/celebrations/presentation/celebration/paint/effects_painter.dart';
import 'package:englizia/features/celebrations/presentation/celebration/paint/morph.dart';
import 'package:flutter/material.dart';

/// The streak's flame through the whole celebration. [frozen], ice closes over
/// it as it shoots up, and it burns on inside.
class FlamePainter extends CustomPainter {
  FlamePainter({
    required this.ms,
    required this.idle,
    required this.poke,
    required this.leaving,
    required this.ink,
    this.frozen = false,
    this.flame,
  });

  final double ms;

  /// Where the flicker is in its round.
  final double idle;
  final double poke;
  final double leaving;
  final SubjectInk ink;
  final bool frozen;

  /// The flame's own colours inside the ice.
  final SubjectInk? flame;

  @override
  void paint(Canvas canvas, Size size) {
    if (leaving >= .62) return;
    final foot = SubjectBox.footOf(size);
    var pose = poseAt(ms);
    // Pressed it swells and springs back; leaving, it gathers itself again.
    final swell = poke <= 0 ? 0.0 : math.sin(math.pi * poke) * (1 - poke * .4);
    if (swell > 0 && !frozen) {
      pose = (
        shape: FlameShapes.lerp(
          pose.shape,
          poke < .4 ? FlameShapes.puff : FlameShapes.tall,
          poke < .4 ? swell : swell * .34,
        ),
        lift: pose.lift,
        size: pose.size,
        turn: pose.turn,
      );
    }
    if (leaving > 0) {
      final gather = Beat.at(leaving, 0, .34, AppMotion.inOut);
      final shrink = Beat.at(leaving, .4, .62, AppMotion.easeIn);
      pose = (
        shape: FlameShapes.lerp(pose.shape, FlameShapes.pill, gather),
        lift: pose.lift,
        size: pose.size * (1 - shrink),
        turn: pose.turn,
      );
    }
    final lit = Beat.at(ms, 800, 960);
    final flicker = ms < Beat.squash
        ? .5
        : (ms < Beat.shoot ? .25 : 1.0) * (1 - leaving);
    final body = foot.translate(0, -pose.lift * SubjectBox.unit);
    final ice = frozen ? _iceAt() : 0.0;
    final colors = Color.lerp;
    final own = frozen && ms >= Beat.shoot ? flame ?? ink : ink;
    final inside = frozen
        ? lerpDouble(1, .62, Beat.at(ms, Beat.shoot, Beat.settle))!
        : 1.0;
    if (ice > 0) _iceBehind(canvas, foot, ice);
    canvas
      ..save()
      ..translate(body.dx, body.dy)
      ..rotate(pose.turn * math.pi);
    final unit = SubjectBox.unit * pose.size * inside;
    final shape = FlameShapes.sway(pose.shape, idle, flicker);
    void layer(double scale, double up, Color color) => canvas.drawPath(
      FlameShapes.path(
        shape,
        Offset(math.sin(idle * math.pi * 2) * 1.4 * (1 - scale), -up * unit),
        unit * scale,
      ),
      Paint()..color = color,
    );
    layer(1, frozen && ice > 0 ? .32 : 0, colors(ink.off, own.outer, lit)!);
    layer(
      .68,
      .1 + (frozen && ice > 0 ? .32 : 0),
      colors(ink.offHeart, own.middle, lit)!,
    );
    layer(
      .34,
      .2 + (frozen && ice > 0 ? .32 : 0),
      colors(ink.offHeart, own.heart, lit)!,
    );
    canvas.restore();
    if (ice > 0) _ice(canvas, foot, ice);
  }

  /// How much of the ice has grown, past its size a little before it rests.
  double _iceAt() =>
      Beat.at(ms, 2080, Beat.settle, AppMotion.bounce) *
      (1 - Beat.at(leaving, .3, .62, AppMotion.easeIn));

  static const _block = [
    Offset(-.98, 0),
    Offset(-1.24, -.95),
    Offset(-.86, -2.12),
    Offset(-.1, -2.72),
    Offset(.72, -2.3),
    Offset(1.22, -1.08),
    Offset(1, 0),
  ];
  static const _leftFacet = [
    Offset(-.98, 0),
    Offset(-1.24, -.95),
    Offset(-.86, -2.12),
    Offset(-.62, -1.05),
  ];
  static const _topFacet = [
    Offset(-.86, -2.12),
    Offset(-.1, -2.72),
    Offset(.72, -2.3),
    Offset(.16, -1.9),
  ];
  static const _rightFacet = [
    Offset(1, 0),
    Offset(1.22, -1.08),
    Offset(.72, -2.3),
    Offset(.74, -.98),
  ];
  static const _shards = [
    [Offset(-1.06, 0), Offset(-1.86, -.12), Offset(-1.72, -.98)],
    [Offset(1.02, 0), Offset(1.74, -.04), Offset(1.78, -.72)],
    [Offset(-.6, 0), Offset(-1.3, 0), Offset(-1.2, -.5)],
  ];

  /// [points] of the ice, [grown] out of the ground. Struck, it shivers.
  Path _facet(List<Offset> points, Offset foot, double grown) {
    final shiver = poke <= 0
        ? 0.0
        : math.sin(poke * math.pi * 9) * 3 * (1 - poke);
    return Path()..addPolygon([
      for (final p in points)
        Offset(
          foot.dx + shiver + p.dx * SubjectBox.unit * (.7 + .3 * grown),
          foot.dy + p.dy * SubjectBox.unit * grown,
        ),
    ], true);
  }

  Paint get _edge => Paint()
    ..color = ink.outer
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeJoin = StrokeJoin.round;

  /// Behind the flame, so it burns clear inside: the shards and the block's
  /// own colour.
  void _iceBehind(Canvas canvas, Offset foot, double grown) {
    final edge = _edge;
    for (final shard in _shards) {
      final path = _facet(shard, foot, grown);
      canvas
        ..drawPath(path, Paint()..color = ink.middle)
        ..drawPath(path, edge);
    }
    canvas.drawPath(
      _facet(_block, foot, grown),
      Paint()..color = ink.middle.withValues(alpha: .6),
    );
  }

  /// Over the flame: the glass of the block.
  void _ice(Canvas canvas, Offset foot, double grown) {
    Path poly(List<Offset> points) => _facet(points, foot, grown);
    final edge = _edge;
    canvas
      ..drawPath(
        poly(_block),
        Paint()..color = ink.middle.withValues(alpha: .16),
      )
      ..drawPath(
        poly(_leftFacet),
        Paint()..color = ink.heart.withValues(alpha: .3),
      )
      ..drawPath(
        poly(_topFacet),
        Paint()..color = ink.heart.withValues(alpha: .6),
      )
      ..drawPath(
        poly(_rightFacet),
        Paint()..color = ink.outer.withValues(alpha: .22),
      )
      ..drawPath(poly(_block), edge);
    // A band of light crosses it as it rests, then once a round.
    final pass = ms < Beat.end
        ? Beat.at(ms, Beat.settle, 3000)
        : Beat.at(idle, .1, .42);
    if (pass > 0 && pass < 1) {
      final x = foot.dx + (-2 + 4 * pass) * SubjectBox.unit;
      canvas
        ..save()
        ..clipPath(poly(_block))
        ..drawPath(
          Path()..addPolygon([
            Offset(x - 9, foot.dy),
            Offset(x + 9, foot.dy),
            Offset(x + 53, foot.dy - 152),
            Offset(x + 35, foot.dy - 152),
          ], true),
          Paint()..color = ink.heart.withValues(alpha: .55),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(FlamePainter old) =>
      old.ms != ms ||
      old.idle != idle ||
      old.poke != poke ||
      old.leaving != leaving ||
      old.ink != ink ||
      old.flame != flame;
}
