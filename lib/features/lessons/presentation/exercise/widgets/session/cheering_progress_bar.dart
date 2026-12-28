import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/pulse.dart';
import 'package:englizia/core/design_system/widgets/lesson_progress_bar.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:flutter/material.dart';

/// The questions' progress. With a [run] of right answers the filled part turns
/// to the color of a right answer, the guide looks out from behind its end and
/// moves along with it, and how many are right in a row stands under the bar
/// with a word of praise. The [last] question raises a flag over the bar's end
/// and says so, and [note] is a word of the guide's own. All of it is drawn in the top bar's own empty room,
/// so nothing moves to make place for it.
// ASSUMPTION(design): not in the approved exercise screens; the colors, the
// guide and the text styles are the identity's own.
class CheeringProgressBar extends StatelessWidget {
  const CheeringProgressBar({
    required this.position,
    required this.total,
    required this.run,
    required this.checked,
    this.last = false,
    this.note,
    super.key,
  });

  final int position;
  final int total;

  /// Right answers in a row, or null while there are too few to say.
  final int? run;

  /// The question on the screen has its verdict.
  final bool checked;

  /// No question comes after this one.
  final bool last;

  /// What the guide has to say, before anything else.
  final String? note;

  static const _wordsGap = 3.0;
  static const _wordsHeight = 20.0;

  @override
  Widget build(BuildContext context) {
    final run = this.run;
    final note = this.note;
    final atLast = last && !checked;
    return LayoutBuilder(
      builder: (context, box) {
        final tip = LessonProgressBar.tip(box.maxWidth, position, total);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedPositionedDirectional(
              duration: AppMotion.resolve(context, LessonProgressBar.stretch),
              curve: LessonProgressBar.stretchCurve,
              start: (tip - _Guide.width / 2).clamp(
                0,
                math.max(0, box.maxWidth - _Guide.width),
              ),
              bottom: _Guide.behind,
              width: _Guide.width,
              height: _Guide.height,
              child: _Guide(
                run: run,
                checked: checked,
                called: atLast || note != null,
              ),
            ),
            LessonProgressBar(
              position: position,
              total: total,
              color: run != null ? context.colors.success.fill : null,
            ),
            PositionedDirectional(
              end: -_Flag.out,
              bottom: LessonProgressBar.height / 2,
              child: _Flag(up: last),
            ),
            PositionedDirectional(
              start: 0,
              end: 0,
              top: LessonProgressBar.height + _wordsGap,
              height: _wordsHeight,
              child: AnimatedSwitcher(
                duration: AppMotion.resolve(context, AppMotion.slow),
                reverseDuration: AppMotion.resolve(context, AppMotion.quick),
                // After the words before have gone: never one over the other.
                switchInCurve: const Interval(.35, 1, curve: AppMotion.out),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, .3),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: switch (run) {
                  _ when note != null => _Line(note, key: ValueKey(note)),
                  _ when atLast => _Line(
                    'lesson_last_question'.tr(),
                    key: const ValueKey('last'),
                  ),
                  final run? => _Words(key: ValueKey(run), run: run),
                  _ => const SizedBox.shrink(),
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The last question's flag, which pops up over the bar's end.
class _Flag extends StatelessWidget {
  const _Flag({required this.up});

  final bool up;

  static const _size = 24.0;

  /// Past the bar's end, clear of the guide beside it.
  static const out = 10.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedScale(
      scale: up ? 1 : 0,
      alignment: AlignmentDirectional.bottomCenter.resolve(
        Directionality.of(context),
      ),
      duration: AppMotion.resolve(context, AppMotion.slow),
      curve: up ? AppMotion.bounce : AppMotion.out,
      child: Icon(
        Icons.flag_rounded,
        size: _size,
        color: context.colors.primaryStrong,
      ),
    ),
  );
}

/// A few words under the bar, never taller than their room.
class _Line extends StatelessWidget {
  const _Line(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        maxLines: 1,
        style: context.texts.captionStrong.copyWith(
          color: context.colors.primary.text,
        ),
      ),
    ),
  );
}

/// «5 على التوالي · مذهل!»: what is happening, then a word for it that changes
/// with each answer.
class _Words extends StatelessWidget {
  const _Words({required this.run, super.key});

  final int run;

  static String _praise(int run) =>
      switch ((run - ExerciseState.cheerFrom) % 5) {
        0 => 'lesson_cheer_1'.tr(),
        1 => 'lesson_cheer_2'.tr(),
        2 => 'lesson_cheer_3'.tr(),
        3 => 'lesson_cheer_4'.tr(),
        _ => 'lesson_cheer_5'.tr(),
      };

  @override
  Widget build(BuildContext context) {
    final color = context.colors.success.text;
    final texts = context.texts;
    // Never taller than its room, whatever the phone's text size.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(
          style: texts.caption.copyWith(color: color),
          children: [
            TextSpan(
              text: 'lesson_in_a_row'.tr(args: ['$run']),
              style: texts.captionStrong.copyWith(color: color),
            ),
            TextSpan(text: ' · ${_praise(run)}'),
          ],
        ),
        maxLines: 1,
        semanticsLabel:
            '${'lesson_in_a_row_said'.plural(run)}. ${_praise(run)}',
      ),
    );
  }
}

/// The guide behind the bar's end. It comes up glad, grows a little with a new
/// face at each right answer after, watches while a question is answered, and
/// feels for a wrong one before it goes back down. Still between those.
class _Guide extends StatelessWidget {
  const _Guide({
    required this.run,
    required this.checked,
    required this.called,
  });

  final int? run;
  final bool checked;

  /// Up whatever the run: there is something to say.
  final bool called;

  /// As tall as the top bar's room over the bar.
  static const _size = 25.0;

  /// Room to grow in, as what is under the bar's top is cut off.
  static const _growth = .16;
  static const width = _size * (1 + _growth);
  static const height = _size * (1 + _growth);

  /// Its shoulders just behind the bar, its whole face over it.
  static const behind = LessonProgressBar.height - 1;

  MascotExpression get _face => switch (run) {
    _ when called => MascotExpression.encourage,
    null => MascotExpression.understand,
    _ when !checked => MascotExpression.focused,
    final run => switch ((run - ExerciseState.cheerFrom) % 3) {
      0 => MascotExpression.happy,
      1 => MascotExpression.confident,
      _ => MascotExpression.excited,
    },
  };

  @override
  Widget build(BuildContext context) {
    final up = run != null || called;
    return ClipRect(
      child: TweenAnimationBuilder(
        tween: Tween<double>(end: up ? 1 : 0),
        duration: AppMotion.resolve(
          context,
          up ? AppMotion.slow : AppMotion.cheerLeave,
        ),
        curve: up ? AppMotion.smoothOut : AppMotion.cheerLeaveCurve,
        builder: (context, shown, child) => shown == 0
            ? const SizedBox.shrink()
            : FractionalTranslation(
                translation: Offset(0, 1 - shown),
                child: child,
              ),
        child: Pulse(
          trigger: run ?? 0,
          // Nothing to grow for as a run ends.
          growth: up ? _growth : 0,
          alignment: Alignment.bottomCenter,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ExcludeSemantics(
              child: Mascot(
                expression: _face,
                framing: MascotFraming.head,
                size: _size,
                animate: false,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
