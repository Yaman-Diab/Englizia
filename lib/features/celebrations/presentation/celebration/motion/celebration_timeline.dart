import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/animation.dart';

/// When each thing happens in a celebration, in milliseconds from its start.
/// Every kind plays the same beats, so the three read as one family: it waits
/// grey, gathers itself, leaps, lands with a shock, shoots up and settles; the
/// words, the week and the button follow.
// ASSUMPTION(design): measured from the owner's reference video; no design of
// ours has it.
abstract final class Beat {
  static const squash = 620.0;
  static const charge = 740.0;
  static const leap = 1000.0;
  static const fall = 1500.0;
  static const land = 1700.0;
  static const shoot = 2020.0;
  static const settle = 2480.0;
  static const rest = 2820.0;

  static const label = 2150.0;
  static const rise = 2560.0;
  static const message = 2900.0;
  static const week = 3180.0;
  static const button = 3260.0;
  static const coin = 3300.0;
  static const coinLands = 3780.0;
  static const wave = 4050.0;
  static const end = 4900.0;

  static const total = Duration(milliseconds: 4900);

  /// Leaving: the words fade, then it gathers itself and goes out.
  static const leave = Duration(milliseconds: 760);

  /// One round of what keeps moving at rest.
  static const idle = Duration(milliseconds: 2400);

  /// A press on it.
  static const poke = Duration(milliseconds: 720);

  /// The share of the way from [from] to [to] at [ms], from 0 to 1.
  static double at(
    double ms,
    double from,
    double to, [
    Curve curve = AppMotion.linear,
  ]) => curve.transform(((ms - from) / (to - from)).clamp(0, 1).toDouble());
}
