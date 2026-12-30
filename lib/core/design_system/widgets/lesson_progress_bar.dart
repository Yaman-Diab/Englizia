import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/material.dart';

/// A lesson's or a review's progress: it starts as a dot, so it reads as a bar
/// and not an empty line, and stretches with a small overshoot.
class LessonProgressBar extends StatelessWidget {
  const LessonProgressBar({
    required this.position,
    required this.total,
    this.label,
    this.color,
    this.from,
    super.key,
  });

  final int position;
  final int total;

  /// What it is the progress of; by default the lesson's.
  final String? label;

  /// The filled part's color, faded to when it changes; by default the
  /// primary.
  final Color? color;

  /// The position it grows from as it comes; none stands where it is.
  final int? from;

  static const height = 14.0;

  /// The line of light along the filled part.
  static const _gloss = 4.0;

  /// How the filled part stretches, for what moves along with it.
  static const stretch = AppMotion.slow;
  static const stretchCurve = AppMotion.bounce;

  /// Where the filled part ends in a bar [width] wide.
  static double tip(double width, int position, int total) =>
      height + (width - height) * (total == 0 ? 0 : position / total);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: label ?? 'lesson_progress'.tr(),
      value: '$position / $total',
      child: ExcludeSemantics(
        child: Container(
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.border,
            borderRadius: BorderRadius.circular(height / 2),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) => Align(
              alignment: AlignmentDirectional.centerStart,
              child: TweenAnimationBuilder(
                tween: Tween<double>(
                  begin: switch (from) {
                    final from? => tip(constraints.maxWidth, from, total),
                    null => null,
                  },
                  end: tip(constraints.maxWidth, position, total),
                ),
                duration: AppMotion.resolve(context, stretch),
                curve: stretchCurve,
                // The overshoot of a bar going back to its start stops there.
                builder: (context, width, child) => SizedBox(
                  width: math.max(height, width),
                  height: height,
                  child: child,
                ),
                // Its own, so the color doesn't pass its mark as the width.
                child: AnimatedContainer(
                  duration: AppMotion.resolve(context, AppMotion.slow),
                  curve: AppMotion.inOut,
                  decoration: BoxDecoration(
                    color: color ?? colors.primary.fill,
                    borderRadius: BorderRadius.circular(height / 2),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: height / 2,
                    vertical: _gloss,
                  ),
                  alignment: Alignment.topCenter,
                  child: Container(
                    height: _gloss,
                    decoration: BoxDecoration(
                      color: colors.onPrimaryStrong.withValues(alpha: .35),
                      borderRadius: BorderRadius.circular(_gloss / 2),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
