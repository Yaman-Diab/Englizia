import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/lesson_progress_bar.dart';
import 'package:flutter/material.dart';

/// The questions' progress. While [cheering] the filled part turns to the
/// color of a right answer, the guide looks out from behind its end and moves
/// along with it, and a word of praise stands under the bar. All of it is drawn
/// in the top bar's own empty room, so nothing moves to make place for it.
// ASSUMPTION(design): not in the approved exercise screens; the colors, the
// guide and the text style are the identity's own.
class CheeringProgressBar extends StatelessWidget {
  const CheeringProgressBar({
    required this.position,
    required this.total,
    required this.cheering,
    super.key,
  });

  final int position;
  final int total;
  final bool cheering;

  /// As tall as the top bar's room over the bar.
  static const _guide = 25.0;

  /// Its shoulders just behind the bar, its whole face over it.
  static const _behind = LessonProgressBar.height - 1;

  static const _praiseGap = 3.0;
  static const _praiseHeight = 20.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, box) {
        final tip = LessonProgressBar.tip(box.maxWidth, position, total);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedPositionedDirectional(
              duration: AppMotion.resolve(context, LessonProgressBar.stretch),
              curve: LessonProgressBar.stretchCurve,
              start: (tip - _guide / 2).clamp(
                0,
                math.max(0, box.maxWidth - _guide),
              ),
              bottom: _behind,
              width: _guide,
              height: _guide,
              child: ClipRect(
                child: _Shown(
                  visible: cheering,
                  from: const Offset(0, 1),
                  child: const ExcludeSemantics(
                    child: Mascot(
                      expression: MascotExpression.happy,
                      framing: MascotFraming.head,
                      size: _guide,
                      animate: false,
                    ),
                  ),
                ),
              ),
            ),
            LessonProgressBar(
              position: position,
              total: total,
              color: cheering ? colors.success.fill : null,
            ),
            PositionedDirectional(
              start: 0,
              end: 0,
              top: LessonProgressBar.height + _praiseGap,
              height: _praiseHeight,
              child: _Shown(
                visible: cheering,
                from: const Offset(0, -.3),
                fades: true,
                // Never taller than its room, whatever the phone's text size.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'lesson_cheer'.tr(),
                      maxLines: 1,
                      style: context.texts.captionStrong.copyWith(
                        color: colors.success.text,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// [child] sliding in [from] a share of its size away, and back out the same
/// way; out of the tree while it isn't [visible].
class _Shown extends StatelessWidget {
  const _Shown({
    required this.visible,
    required this.from,
    required this.child,
    this.fades = false,
  });

  final bool visible;
  final Offset from;
  final bool fades;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: AppMotion.resolve(context, AppMotion.slow),
    reverseDuration: AppMotion.resolve(context, AppMotion.fast),
    switchInCurve: AppMotion.smoothOut,
    switchOutCurve: AppMotion.easeIn,
    transitionBuilder: (child, animation) {
      final slide = SlideTransition(
        position: Tween(begin: from, end: Offset.zero).animate(animation),
        child: child,
      );
      return fades ? FadeTransition(opacity: animation, child: slide) : slide;
    },
    child: visible ? child : const SizedBox.shrink(),
  );
}
