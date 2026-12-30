import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Where a unit's lessons stand on its path: one under another, from side to
/// side of the land. An `x` counts from the start edge, so the same numbers
/// draw both directions.
@immutable
final class UnitPathGeometry {
  const UnitPathGeometry._({
    required this.width,
    required this.stops,
    required this.current,
    required this.height,
    this.top = 0,
  });

  /// [current] is the stop to do now, or null where none is; «تابع» over it
  /// takes [bubbleRoom]. [wave] is how many stops the path has made before,
  /// so it goes on winding from one unit to the next; [top] is kept free over
  /// the first, for the unit's sign.
  factory UnitPathGeometry.compute({
    required double width,
    required int stops,
    required int? current,
    double bubbleRoom = defaultBubbleRoom,
    int wave = 0,
    double top = 0,
  }) {
    final scale = _scaleAt(width);
    final points = <Offset>[];
    var y = top + _first;
    for (var i = 0; i < stops; i++) {
      final now = i == current;
      if (now) y += bubbleRoom + (i == 0 ? 0 : _aroundNow);
      points.add(
        Offset(width / 2 + _wave[(wave + i) % _wave.length] * scale, y),
      );
      y += _step + (now ? _aroundNow : 0);
    }
    final last = points.isEmpty
        ? top
        : points.last.dy + (current == stops - 1 ? ring : reach);
    return UnitPathGeometry._(
      width: width,
      stops: points,
      current: current,
      height: last + _under,
      top: top,
    );
  }

  /// The way from [a] to [b], [t] of it: «تابع» leaves one lesson for the
  /// next.
  static UnitPathGeometry lerp(
    UnitPathGeometry a,
    UnitPathGeometry b,
    double t,
  ) {
    if (t >= 1 || a.stops.length != b.stops.length) return b;
    return UnitPathGeometry._(
      width: b.width,
      stops: [
        for (final (i, stop) in b.stops.indexed)
          Offset.lerp(a.stops[i], stop, t)!,
      ],
      current: b.current,
      height: lerpDouble(a.height, b.height, t)!,
      top: b.top,
    );
  }

  final double width;
  final List<Offset> stops;
  final int? current;
  final double height;
  final double top;

  // The picture the owner approved (ADR 33), 390 wide.
  static const _designWidth = 390.0;
  static const _narrowest = .78;
  static const _widest = 1.25;
  static const _wave = [-97.0, 83.0, -93.0, 75.0];
  static const _first = 62.0;
  static const _step = 100.0;
  static const _aroundNow = 14.0;
  static const _under = 40.0;

  static const defaultBubbleRoom = 44.0;

  /// From a stop's middle to its edge, and to its halo's where it is current.
  static const reach = 36.0;
  static const ring = 58.0;

  static double _scaleAt(double width) =>
      (width / _designWidth).clamp(_narrowest, _widest);

  double get guideSize => 128 * _scaleAt(width).clamp(_narrowest, 1.0);

  /// The guide stands across from the stop to do now; where none is, beside
  /// the first.
  Offset? guideBeside(int? stop) {
    final i = stop ?? 0;
    if (i >= stops.length) return null;
    final at = stops[i];
    final far = i == current ? ring : reach;
    final free = at.dx < width / 2 ? width - at.dx - far : at.dx - far;
    final reachOut = far + math.min(free, guideSize * 1.25) / 2;
    return Offset(
      at.dx < width / 2 ? at.dx + reachOut : at.dx - reachOut,
      at.dy,
    );
  }

  double bottomOf(int i) => stops[i].dy + (i == current ? ring : reach);

  /// Its top with «تابع».
  double topOf(int i) =>
      stops[i].dy - (i == current ? ring + defaultBubbleRoom : reach);
}
