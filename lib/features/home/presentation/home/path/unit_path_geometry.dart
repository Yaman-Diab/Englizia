import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Where a unit's lessons stand on its path: one under another, winding about
/// the middle. An `x` counts from the start edge, so the same numbers draw
/// both directions.
@immutable
final class UnitPathGeometry {
  const UnitPathGeometry._({
    required this.width,
    required this.stops,
    required this.current,
    required this.label,
    required this.height,
  });

  /// [current] is the stop to do now, or null where none is; the words under
  /// it take [labelHeight], «تابع» over it [bubbleRoom].
  factory UnitPathGeometry.compute({
    required double width,
    required int stops,
    required int? current,
    double labelHeight = 0,
    double bubbleRoom = defaultBubbleRoom,
  }) {
    final scale = (width / _designWidth).clamp(_narrowest, 1.0);
    final points = <Offset>[];
    Rect? label;
    var y = _first;
    for (var i = 0; i < stops; i++) {
      final now = i == current;
      if (now) y += bubbleRoom;
      final dx = _wave[i % _wave.length] * scale;
      // Each round of the wave winds the other way.
      final x = width / 2 + ((i ~/ _wave.length).isEven ? dx : -dx);
      points.add(Offset(x, y));
      if (now) {
        final wide = labelWidth(width, x);
        label = Rect.fromLTWH(x - wide / 2, y + _labelTop, wide, labelHeight);
        y = label.bottom + _afterLabel;
      } else {
        y += _step;
      }
    }
    final last = points.isEmpty ? 0.0 : points.last.dy + reach;
    return UnitPathGeometry._(
      width: width,
      stops: points,
      current: current,
      label: label,
      height: math.max(last, label?.bottom ?? 0) + _under,
    );
  }

  /// The way from [a] to [b], [t] of it: the words leave one lesson for the
  /// next. The label is [b]'s.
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
      label: t <= 0 ? a.label : b.label,
      height: lerpDouble(a.height, b.height, t)!,
    );
  }

  /// How wide the words under a stop at [x] may run: the same on both sides
  /// of it, inside the screen, less by the bend so the guide has its place.
  static double labelWidth(double width, double x) {
    final edge = math.min(x, width - x) - _side;
    return math.min(2 * edge, _label - (x - width / 2).abs() * .7);
  }

  final double width;
  final List<Offset> stops;
  final int? current;

  /// The words under the current stop.
  final Rect? label;
  final double height;

  // ASSUMPTION(design): the picture the owner chose (ADR 30), 375 wide.
  static const _designWidth = 375.0;
  static const _narrowest = .85;
  static const _wave = [0.0, 60.0, 84.0, 12.0, -56.0, -12.0];
  static const _first = 60.0;
  static const _step = 98.0;
  static const _labelTop = 54.0;
  static const _afterLabel = 41.0;
  static const _under = 26.0;
  static const _side = 16.0;
  static const _label = 232.0;

  static const _guideRise = 22.0;

  static const defaultBubbleRoom = 46.0;

  /// From a stop's middle to its edge, and to its ring's where it is current.
  static const reach = 36.0;
  static const ring = 50.0;

  /// The guide's box beside the bend: how far its middle stands from the
  /// path's, and its side.
  double get guideSize => 118 * _scale;
  double get _scale => (width / _designWidth).clamp(_narrowest, 1.0);

  /// Beside the third stop, on the bend's other side; none on a path too
  /// short to bend.
  Offset? get guide => stops.length < 3
      ? null
      : Offset(width / 2 - 102 * _scale, stops[2].dy - _guideRise);

  /// The bottom of stop [i] with its words.
  double bottomOf(int i) => i == current
      ? math.max(label?.bottom ?? 0, stops[i].dy + ring)
      : stops[i].dy + reach;

  /// Its top with «تابع».
  double topOf(int i) =>
      stops[i].dy - (i == current ? ring + defaultBubbleRoom : reach);
}
