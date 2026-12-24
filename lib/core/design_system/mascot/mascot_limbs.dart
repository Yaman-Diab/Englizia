import 'dart:math' as math;
import 'dart:ui';

import 'package:englizia/core/design_system/mascot/mascot_pose.dart';

/// The outlines of the guide's arms and hands. Parts overlap, so each is
/// filled on its own.
abstract final class MascotLimbs {
  static const _shoulderWidth = 15.2;
  static const _wristWidth = 11.4;

  /// The arm in the 180×180 drawing space: one curve, slimmer to the wrist.
  static List<Path> arm(MascotArm arm) {
    const steps = 32;
    final MascotArm(:shoulder, :elbow, :hand) = arm;
    final one = <Offset>[];
    final other = <Offset>[];
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final u = 1 - t;
      final at = shoulder * (u * u) + elbow * (2 * t * u) + hand * (t * t);
      final along = (elbow - shoulder) * u + (hand - elbow) * t;
      if (along == Offset.zero) continue;
      final half = lerpDouble(_shoulderWidth, _wristWidth, t)! / 2;
      final side = Offset(-along.dy, along.dx) * (half / along.distance);
      one.add(at + side);
      other.add(at - side);
    }
    return [
      Path()..addPolygon([...one, ...other.reversed], true),
      Path()..addOval(
        Rect.fromCircle(center: shoulder, radius: _shoulderWidth / 2),
      ),
      Path()..addOval(Rect.fromCircle(center: hand, radius: _wristWidth / 2)),
    ];
  }

  /// Degrees that turn an upright hand to follow its arm. A thumbs-up stays
  /// upright, and hands over the eyes nearly so.
  static double angle(MascotArm arm, MascotHand hand) {
    final along = arm.hand - arm.elbow;
    return switch (hand) {
      MascotHand.thumbsUp => 0,
      MascotHand.cover => 7 * along.dx.sign,
      _ => math.atan2(along.dx, -along.dy) * 180 / math.pi,
    };
  }

  /// Whether the thumb, drawn on the right, goes to the left: it is on the
  /// upper side of the hand, or in front of the body when the arm hangs.
  static bool mirrored(MascotArm arm, MascotHand hand) {
    final outRight = arm.hand.dx > arm.elbow.dx;
    return hand == MascotHand.rest ? !outRight : outRight;
  }

  /// An upright hand around its wrist at the origin.
  static List<Path> hand(MascotHand hand) => switch (hand) {
    MascotHand.rest => [
      _round(-6.7, -11.4, 6.7, 4.4, 6.7),
      _finger(const Offset(3.5, 0), const Offset(7.9, -4), 5.6),
    ],
    MascotHand.open || MascotHand.wave => [
      _round(-8.6, -13.5, 8.2, 6, 8.2),
      _finger(const Offset(4, 0), const Offset(10.6, -4), 6.4),
    ],
    MascotHand.palm || MascotHand.cup => [
      _round(-7.2, -12.5, 7.2, 5, 7.2),
      _finger(const Offset(3, 0), const Offset(8.8, -4.5), 6),
    ],
    MascotHand.fist => [
      _round(-8.8, -12.3, 7.9, 4.4, 7.5),
      _finger(const Offset(6.2, -.9), const Offset(0, -3.5), 5.7),
    ],
    MascotHand.thumbsUp => [
      _round(-8.8, -8.8, 8.8, 7, 7),
      _finger(const Offset(3.5, -4.4), const Offset(2.6, -15.8), 8.4),
    ],
    MascotHand.cover => [_round(-12, -14, 12, 9, 10.5)],
  };

  /// The thin lines between the fingers of [hand].
  static Path creases(MascotHand hand) {
    final path = Path();
    void line(double x1, double y1, double x2, double y2) => path
      ..moveTo(x1, y1)
      ..lineTo(x2, y2);
    switch (hand) {
      case MascotHand.rest:
        break;
      case MascotHand.open || MascotHand.wave:
        line(-3, -12.4, -2.8, -8);
        line(2.4, -12.4, 2.4, -8);
      case MascotHand.palm || MascotHand.cup:
        line(-.4, -11.6, -.4, -7.5);
      case MascotHand.fist:
        path
          ..moveTo(7.5, -4)
          ..quadraticBezierTo(1.8, -7.5, -2.2, -4.4)
          ..quadraticBezierTo(-3.1, -1.3, 0, -.4);
      case MascotHand.thumbsUp:
        line(-7.9, -3, -2.2, -3);
        line(-7.9, 1.3, -2.2, 1.3);
      case MascotHand.cover:
        line(-4, -12.6, -4, -7);
        line(4, -12.6, 4, -7);
    }
    return path;
  }

  static Path _round(double l, double t, double r, double b, double radius) =>
      Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)));

  /// A round-ended stroke of [width] between two points, as an outline.
  static Path _finger(Offset from, Offset to, double width) {
    final along = to - from;
    final side = Offset(-along.dy, along.dx) * (width / 2 / along.distance);
    final radius = Radius.circular(width / 2);
    return Path()
      ..moveTo(from.dx + side.dx, from.dy + side.dy)
      ..lineTo(to.dx + side.dx, to.dy + side.dy)
      ..arcToPoint(to - side, radius: radius, clockwise: false)
      ..lineTo(from.dx - side.dx, from.dy - side.dy)
      ..arcToPoint(from + side, radius: radius, clockwise: false)
      ..close();
  }
}
