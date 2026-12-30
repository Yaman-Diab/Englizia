import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:flutter/material.dart';

/// «تابع» over the current stop, a white key: opens the lesson at once.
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

  static const _radius = 15.0;
  static const _edge = 4.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      button: true,
      label: semantics,
      onTap: onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Padding(
          // The rest of a full tap target.
          padding: const EdgeInsetsDirectional.fromSTEB(4, 9, 4, 0),
          child: PressDown(
            edge: Color.lerp(colors.surface, colors.primary.fill, .3)!,
            radius: _radius,
            thickness: _edge,
            child: Container(
              key: boxKey,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 22,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: colors.surface,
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
        ),
      ),
    );
  }

  /// How it comes in, [t] of the way.
  static double scaleAt(double t) =>
      AppMotion.homeBubbleFrom +
      (1 - AppMotion.homeBubbleFrom) * AppMotion.homePop.transform(t);
}
