import 'dart:math' as math;

import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:flutter/material.dart';

/// The ground under the whole path, as wide as the window: hill behind hill
/// all the way down, moving with the path's [scroll].
class LandPainter extends CustomPainter {
  LandPainter({required this.ground, required this.scroll})
    : super(repaint: scroll);

  final Ground ground;
  final ScrollController scroll;

  static const _hill = 230.0;
  static const _rise = 40.0;

  @override
  void paint(Canvas canvas, Size size) {
    final at = scroll.hasClients ? scroll.offset : 0.0;
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = ground.flat);
    // From the hill that began over the view; the levels behind the learner
    // are over 0.
    final first = (at / _hill).floor() - 1;
    for (var i = first; ; i++) {
      final y = _hill * (i + .8) - at;
      if (y - _rise > size.height) break;
      final deep = i.isOdd;
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..cubicTo(
            size.width * .28,
            y - (deep ? _rise * .4 : _rise),
            size.width * .6,
            y + (deep ? -_rise : _rise * .2),
            size.width,
            y - _rise * .3,
          )
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = deep ? ground.deep : ground.hill,
      );
    }
  }

  @override
  bool shouldRepaint(LandPainter old) =>
      old.ground != ground || old.scroll != scroll;
}

/// What stands on a unit's land beside its path: something in each bend, on
/// the side the path leaves free, and clear of the guide.
class Scenery extends StatelessWidget {
  const Scenery({
    required this.unit,
    required this.geometry,
    required this.guideAt,
    super.key,
  });

  /// The unit's place on the path, which picks its things.
  final int unit;
  final UnitPathGeometry geometry;
  final Offset? guideAt;

  static const _things = [
    [
      (Drawing.tree, 66.0),
      (Drawing.housePeach, 80.0),
      (Drawing.fence, 24.0),
      (Drawing.pine, 64.0),
      (Drawing.hay, 30.0),
    ],
    [
      (Drawing.pine, 70.0),
      (Drawing.houseBlue, 78.0),
      (Drawing.pine, 58.0),
      (Drawing.tree, 66.0),
      (Drawing.fence, 24.0),
    ],
    [
      (Drawing.barn, 76.0),
      (Drawing.cow, 54.0),
      (Drawing.hay, 30.0),
      (Drawing.tree, 66.0),
      (Drawing.fence, 24.0),
    ],
    [
      (Drawing.housePeach, 80.0),
      (Drawing.tree, 64.0),
      (Drawing.fence, 24.0),
      (Drawing.houseBlue, 78.0),
      (Drawing.hay, 28.0),
    ],
  ];
  static const _flowers = [
    Drawing.flowerCoral,
    Drawing.flowerAmber,
    Drawing.flowerBlue,
  ];

  static const _edge = 6.0;
  static const _clear = 10.0;
  static const _flower = 24.0;

  @override
  Widget build(BuildContext context) {
    final things = _things[unit % _things.length];
    final guide = guideAt;
    final keepOff = guide == null
        ? Rect.zero
        : Rect.fromCenter(
            center: guide,
            width: geometry.guideSize,
            height: geometry.guideSize + _clear,
          );
    final placed = <Widget>[];
    for (final (i, stop) in geometry.stops.indexed) {
      final (drawing, height) = things[i % things.length];
      final width = height * drawing.ratio;
      final atStart = stop.dx > geometry.width / 2;
      final room = atStart
          ? stop.dx - UnitPathGeometry.reach
          : geometry.width - stop.dx - UnitPathGeometry.reach;
      final left = atStart ? _edge : geometry.width - _edge - width;
      final box = Rect.fromLTWH(left, stop.dy - height * .6, width, height);
      if (width + _clear > room || box.overlaps(keepOff)) continue;
      placed
        ..add(_at(box, drawing))
        ..add(
          _at(
            Rect.fromLTWH(
              atStart
                  ? math.min(box.right + _clear, room - _flower)
                  : math.max(box.left - _clear - _flower, stop.dx + _flower),
              box.bottom + _clear,
              _flower * _flowers.first.ratio,
              _flower,
            ),
            _flowers[(unit + i) % _flowers.length],
          ),
        );
    }
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: SizedBox(
            width: geometry.width,
            height: geometry.height,
            child: Stack(clipBehavior: Clip.none, children: placed),
          ),
        ),
      ),
    );
  }

  Widget _at(Rect box, Drawing drawing) => PositionedDirectional(
    start: box.left,
    top: box.top,
    width: box.width,
    height: box.height,
    child: DrawingView(drawing),
  );
}
