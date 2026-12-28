import 'dart:math' as math;

import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:flutter/material.dart';

/// «تابع» over the current stop, its tail on the stop's ring: opens the
/// lesson at once.
class NextBubble extends StatelessWidget {
  const NextBubble({
    required this.text,
    required this.semantics,
    required this.onPressed,
    this.boxKey,
    super.key,
  });

  final String text;
  final String semantics;
  final VoidCallback onPressed;

  /// Marks the bubble's box, which the lesson grows out of.
  final Key? boxKey;

  static const _border = 2.0;
  static const _tail = 13.0;
  static const _radius = 14.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final edge = BorderSide(color: colors.border, width: _border);
    return Semantics(
      container: true,
      button: true,
      label: semantics,
      onTap: onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: PressScale(
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 4),
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: _tail / 2 + 2,
                  ),
                  child: Container(
                    key: boxKey,
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 18,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border.fromBorderSide(edge),
                      borderRadius: BorderRadius.circular(_radius),
                    ),
                    child: Text(
                      text,
                      style: context.texts.button.copyWith(
                        color: colors.primary.text,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
                // Over the bubble's edge, so its two sides open into it.
                Transform.rotate(
                  angle: math.pi / 4,
                  child: Container(
                    width: _tail,
                    height: _tail,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border(right: edge, bottom: edge),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// How it comes in, [t] of the way.
  static double scaleAt(double t) =>
      AppMotion.homeBubbleFrom +
      (1 - AppMotion.homeBubbleFrom) * AppMotion.homePop.transform(t);
}
