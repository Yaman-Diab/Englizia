import 'dart:math' as math;

import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/swap.dart';
import 'package:flutter/material.dart';

/// What the guide says, in a bubble whose tail points back to the guide at
/// the start side. A new [text] swaps in with a short rise; screen readers
/// announce it.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({
    required this.text,
    this.strong = true,
    this.textDirection,
    this.style,
    super.key,
  });

  final String text;

  /// Heavier, as what the guide says to the learner; regular for text to read.
  final bool strong;

  /// For text in a set language, whatever the app's.
  final TextDirection? textDirection;

  /// In place of what [strong] chooses.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => BubbleShell(
    child: Semantics(
      liveRegion: true,
      child: SizedBox(
        width: double.infinity,
        child: Swap(
          child: Text(
            text,
            key: ValueKey(text),
            textDirection: textDirection,
            style:
                style ??
                (strong
                    ? context.texts.bodyStrong
                    : context.texts.body.copyWith(
                        color: context.colors.textPrimary,
                      )),
          ),
        ),
      ),
    ),
  );
}

/// The bubble around [child], as big as it, its tail at the start side.
class BubbleShell extends StatelessWidget {
  const BubbleShell({required this.child, super.key});

  final Widget child;

  static const _radius = 22.0;
  static const _tailSize = 14.0;

  /// The tail's center sits on the bubble edge, this far above the bottom.
  static const _tailFromBottom = 18.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final edge = BorderSide(
      color: context.scheme.outlineVariant,
      width: AppSizes.outline,
    );
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(_radius),
            border: Border.fromBorderSide(edge),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md + AppSpacing.xxs,
            ),
            child: child,
          ),
        ),
        PositionedDirectional(
          start: -_tailSize / 2 - 1,
          bottom: _tailFromBottom,
          child: Transform.rotate(
            // Turns the square so its two bordered sides face the guide.
            angle: (isRtl ? -1 : 1) * math.pi / 4,
            child: Container(
              width: _tailSize,
              height: _tailSize,
              decoration: BoxDecoration(
                color: colors.surface,
                border: BorderDirectional(start: edge, bottom: edge),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
