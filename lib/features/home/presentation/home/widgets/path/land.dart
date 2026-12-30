import 'dart:math' as math;

import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:flutter/material.dart';

/// The ground under a unit, as wide as the window: hill behind hill, and a
/// brow at its top, over the end of the unit before it ([brow]).
class LandPainter extends CustomPainter {
  const LandPainter({required this.ground, required this.brow});

  final Ground ground;
  final bool brow;

  static const _hill = 230.0;
  static const _rise = 40.0;
  static const _brow = 14.0;
  static const _browRise = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    final flat = Paint()..color = ground.flat;
    if (brow) {
      canvas
        ..drawPath(_arch(size, -_browRise), Paint()..color = ground.brow)
        ..drawPath(_arch(size, _brow - _browRise), flat);
    } else {
      canvas.drawRect(Offset.zero & size, flat);
    }
    var deep = false;
    for (var y = _hill * .8; y < size.height; y += _hill) {
      final path = Path()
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
        ..close();
      canvas.drawPath(path, Paint()..color = deep ? ground.deep : ground.hill);
      deep = !deep;
    }
  }

  /// Down from the land above: its top edge an arch.
  Path _arch(Size size, double from) => Path()
    ..moveTo(0, from + _browRise)
    ..quadraticBezierTo(
      size.width / 2,
      from - _browRise,
      size.width,
      from + _browRise,
    )
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldRepaint(LandPainter old) =>
      old.ground != ground || old.brow != brow;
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

  /// The unit's place in its level, which picks its things.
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
