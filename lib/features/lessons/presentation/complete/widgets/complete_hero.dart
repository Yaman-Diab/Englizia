import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/design_system/motion/hop_once.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:englizia/core/design_system/widgets/success_badge.dart';
import 'package:englizia/features/lessons/presentation/widgets/lesson_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// The blue over the lesson's end: rays behind the guide, its arms up, then the
/// [title]. The rays grow in, the guide hops, its check is drawn.
class CompleteHero extends StatelessWidget {
  const CompleteHero({required this.title, super.key});

  final Widget title;

  static const _guide = 176.0;
  static const _badge = 48.0;
  static const _check = 26.0;
  static const _hop = 16.0;
  static const _growFrom = .8;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rays = CustomPaint(
      painter: _RaysPainter(colors.onPrimaryStrong.withValues(alpha: _faint)),
      child: const SizedBox.expand(),
    );
    return StatusBarInk(
      onDark: true,
      child: LessonGround(
        child: ClipRect(
          child: Stack(
            children: [
              Positioned.fill(
                child: AppMotion.reduceMotion(context)
                    ? rays
                    : rays
                          .animate()
                          .fadeIn(
                            duration: AppMotion.sheetIn,
                            curve: AppMotion.smoothOut,
                          )
                          .scaleXY(
                            begin: _growFrom,
                            end: 1,
                            curve: AppMotion.smoothOut,
                          ),
              ),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    SheetPage.overlap + AppSpacing.lg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: ExcludeSemantics(
                          child: Stack(
                            children: [
                              const HopOnce(
                                delay: LessonCompleteEntrance.guide,
                                height: _hop,
                                child: Mascot(
                                  expression: MascotExpression.ecstatic,
                                  size: _guide,
                                  animate: false,
                                ),
                              ),
                              PositionedDirectional(
                                bottom: 0,
                                end: 0,
                                child: SuccessBadge(
                                  size: _badge,
                                  checkSize: _check,
                                  ringColor: colors.onPrimaryStrong,
                                  growDelay: LessonCompleteEntrance.badge,
                                  checkDelay: LessonCompleteEntrance.check,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      title,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _faint = .1;
}

/// Broad rays out of the guide.
class _RaysPainter extends CustomPainter {
  const _RaysPainter(this.color);

  final Color color;

  static const _count = 12;
  static const _share = .17;
  static const _middle = .42;

  @override
  void paint(Canvas canvas, Size size) {
    final from = Offset(size.width / 2, size.height * _middle);
    final far = size.longestSide;
    final paint = Paint()..color = color;
    for (var i = 0; i < _count; i++) {
      final at = i * 2 * math.pi / _count;
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..lineTo(
            from.dx + math.cos(at - _share / 2) * far,
            from.dy + math.sin(at - _share / 2) * far,
          )
          ..lineTo(
            from.dx + math.cos(at + _share / 2) * far,
            from.dy + math.sin(at + _share / 2) * far,
          )
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.color != color;
}

/// «أكملت الدرس», the lesson's name, and «بلا أخطاء» when it was.
class CompleteTitle extends StatelessWidget {
  const CompleteTitle({
    required this.title,
    required this.lesson,
    required this.perfect,
    super.key,
  });

  final String title;
  final String? lesson;
  final bool perfect;

  static const _pillHeight = 28.0;
  static const _starSize = 14.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final lesson = this.lesson;
    return Entrance(
      motion: EntranceMotion.up,
      delay: LessonCompleteEntrance.title,
      duration: AppMotion.closeUp,
      distance: 0,
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: texts.display.copyWith(color: colors.onPrimaryStrong),
                ),
              ),
              if (perfect)
                Container(
                  height: _pillHeight,
                  padding: const EdgeInsetsDirectional.only(
                    start: AppSpacing.sm,
                    end: AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: colors.reward.surface,
                    borderRadius: BorderRadius.circular(_pillHeight / 2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: _starSize,
                        color: colors.reward.fill,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'lesson_done_perfect'.tr(),
                        style: texts.captionStrong.copyWith(
                          color: colors.reward.text,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (lesson != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              lesson,
              textAlign: TextAlign.center,
              style: texts.body.copyWith(color: colors.onPrimaryStrong),
            ),
          ],
        ],
      ),
    );
  }
}
