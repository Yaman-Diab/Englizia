import 'dart:ui';

import 'package:englizia/features/home/presentation/home/path/path_motion.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('where the stops stand', () {
    UnitPathGeometry at(double width, {int stops = 6, int? current = 3}) =>
        UnitPathGeometry.compute(
          width: width,
          stops: stops,
          current: current,
          labelHeight: 48,
        );

    test('the drawn picture, 375 wide', () {
      final path = at(375);
      expect(
        [for (final stop in path.stops) stop.dx],
        [187.5, 247.5, 271.5, 199.5, 131.5, 175.5],
      );
      expect(path.stops.first.dy, 60);
      expect(path.stops[1].dy - path.stops[0].dy, 98);
    });

    for (final width in [288.0, 320.0, 375.0, 600.0]) {
      test('everything stays inside $width, and nothing touches', () {
        for (var current = 0; current < 14; current++) {
          final path = at(width, stops: 14, current: current);
          for (final (i, stop) in path.stops.indexed) {
            final room = i == current
                ? UnitPathGeometry.ring
                : UnitPathGeometry.reach;
            expect(stop.dx - room, greaterThanOrEqualTo(0));
            expect(stop.dx + room, lessThanOrEqualTo(width));
            if (i > 0) {
              expect(path.topOf(i), greaterThan(path.bottomOf(i - 1) - 1));
            }
          }
          expect(path.label!.left, greaterThanOrEqualTo(0));
          expect(path.label!.right, lessThanOrEqualTo(width));
          expect(path.height, greaterThan(path.bottomOf(13)));
        }
      });
    }

    test('each round of the wave winds the other way', () {
      final path = at(375, stops: 12, current: null);
      expect(path.stops[7].dx - 187.5, -(path.stops[1].dx - 187.5));
    });

    test('the guide stands beside the bend, clear of the stops', () {
      final path = at(375);
      final guide = Rect.fromCenter(
        center: path.guide!,
        width: path.guideSize,
        height: path.guideSize,
      );
      expect(guide.left, greaterThanOrEqualTo(0));
      for (final stop in path.stops) {
        final box = Rect.fromCircle(
          center: stop,
          radius: UnitPathGeometry.reach,
        );
        expect(guide.overlaps(box), isFalse);
      }
      expect(at(375, stops: 2, current: 0).guide, isNull);
    });

    test('a unit with no lesson to do has no words', () {
      final path = at(375, current: null);
      expect(path.label, isNull);
      expect(path.stops[5].dy - path.stops[4].dy, 98);
    });
  });

  group('how it moves', () {
    test('every motion ends on the data as it is', () {
      for (final motion in PathMotion.values) {
        final frame = motion.frameAt(motion.length, lesson: 2);
        expect(frame.pop, 1, reason: '$motion');
        for (var i = 0; i < 6; i++) {
          expect(frame.riseOf(i, first: 0), 1, reason: '$motion');
        }
        // A finished unit rests until the next one takes its place.
        if (motion == PathMotion.unitDone) continue;
        expect((frame.draw, frame.move, frame.arrive), (1, 1, 1));
      }
    });

    test('back from a lesson: done first, then the line, then «تابع»', () {
      PathFrame at(int ms) =>
          PathMotion.lessonDone.frameAt(Duration(milliseconds: ms), lesson: 3);
      expect(at(0).filled, isFalse);
      expect(at(16).filled, isTrue);
      expect(at(200).draw, 0);
      expect(at(400).draw, inExclusiveRange(0, 1));
      expect(at(400).arrive, 0);
      expect(at(700).arrive, greaterThan(0));
    });

    test('the opening raises the stops in turn', () {
      final frame = PathMotion.opening.frameAt(
        const Duration(milliseconds: 420),
      );
      expect(frame.riseOf(0, first: 0), greaterThan(frame.riseOf(4, first: 0)));
      expect(frame.arrive, 0);
    });
  });
}
