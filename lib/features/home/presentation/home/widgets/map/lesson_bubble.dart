import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/kids/kid_parts.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:englizia/core/design_system/widgets/ai_spark.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/presentation/home/geometry/island_layout.dart';
import 'package:englizia/features/home/presentation/home/scene/home_scene.dart';
import 'package:englizia/features/home/presentation/home/widgets/home_texts.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/bubble_content.dart';
import 'package:englizia/features/home/presentation/home/widgets/text_measure.dart';
import 'package:flutter/material.dart';

/// The next lesson's card on the map, the one saturated block, its tail
/// towards the current stone: what the lesson is, where in the
/// unit, and «تابع»; for kids its picture, its English name and ▶. One
/// button: the label is the screen reader's, the drawing hidden.
///
/// Put it straight in the map's (or the island's) stack: it lays itself out
/// across [frame] and centred on [centerY] there. In a box of its own width
/// it just fills it.
class LessonBubble extends StatelessWidget {
  const LessonBubble({
    required this.mode,
    required this.home,
    required this.lesson,
    required this.frame,
    required this.centerY,
    required this.overrides,
    required this.onPressed,
    this.opacity = 1,
    super.key,
  });

  final BubbleMode mode;
  final HomeSnapshot home;

  /// The bubble's lesson; null with nothing to show (the review first needs
  /// none).
  final HomeLesson? lesson;

  /// Across the island and its tail (RTL frame space).
  final BubbleFrame frame;

  /// Its vertical centre in the stack it is placed in.
  final double centerY;
  final MapOverrides overrides;
  final VoidCallback onPressed;

  /// The island's own fade of it while its rows move (09ب, `bubbleOpacity`).
  final double opacity;

  /// The design's heights for the bubble's gap.
  static const reserved = (normal: 170.0, partial: 182.0, kids: 148.0);

  /// The card's rect in the stack it lays itself out in, [stackWidth] wide
  /// (mirrored in English), [height] as [measure] gives it: where M4's
  /// container transform starts.
  static Rect rectIn({
    required BubbleFrame frame,
    required double centerY,
    required double height,
    required double stackWidth,
    required TextDirection direction,
  }) => Rect.fromLTWH(
    direction == TextDirection.rtl ? frame.x0 : stackWidth - frame.x1,
    centerY - height / 2,
    frame.width,
    height,
  );

  /// Its height at [width], for the island's gap: what it lays out to.
  /// /// ASSUMPTION(design): a taller bubble (two-line title, large text) widens
  /// its gap instead of covering the rows.
  static double measure(
    BuildContext context, {
    required BubbleMode mode,
    required HomeLesson? lesson,
    required HomeSnapshot home,
    required double width,
  }) {
    final content = BubbleContent.of(mode: mode, lesson: lesson, home: home);
    if (content == null) return 0;
    final styles = _Styles.of(context, content, width);
    final measure = TextMeasure(context);
    final inner = width - 2 * _Bubble.padX;
    if (content.kids) {
      final textWidth = inner - _Bubble.gap - _Bubble.picture;
      final column =
          measure.height(content.label, styles.kidLabel, textWidth, 1) +
          measure.height(
            content.title,
            styles.kidTitle,
            textWidth,
            _Bubble.titleLines,
            ltr: true,
          );
      return 2 * _Bubble.padY +
          math.max(_Bubble.picture, column) +
          _Bubble.ctaGap +
          _Bubble.kidCta;
    }
    final textWidth = inner - _Bubble.gap - _Bubble.disk;
    final column =
        measure.height(
          content.label,
          styles.label,
          textWidth,
          _Bubble.labelLines,
        ) +
        AppSpacing.xxs +
        measure.height(
          content.title,
          styles.title,
          textWidth,
          _Bubble.titleLines,
        ) +
        measure.height(
          content.meta,
          styles.meta,
          textWidth - (content.ai ? _Bubble.spark + AppSpacing.xs : 0),
          _Bubble.metaLines,
        );
    final question = content.question;
    final questionWidth = question == null
        ? 0.0
        : measure.width(question, styles.question) + AppSpacing.sm;
    final unitRow = math.max(
      measure.height(
        content.unitLine,
        styles.unit,
        inner - questionWidth,
        _Bubble.unitLines,
      ),
      question == null
          ? 0.0
          : measure.height(question, styles.question, inner, 1),
    );
    final padY = content.partial ? _Bubble.partialPadY : _Bubble.padY;
    return 2 * padY +
        math.max(_Bubble.disk, column) +
        AppSpacing.xxs +
        unitRow +
        (content.partial ? _Bubble.barGap + _Bubble.bar : 0) +
        _Bubble.ctaGap +
        _Bubble.cta;
  }

  @override
  Widget build(BuildContext context) {
    if (!overrides.bubbleVisible) return const SizedBox.shrink();
    final content = BubbleContent.of(mode: mode, lesson: lesson, home: home);
    if (content == null) return const SizedBox.shrink();
    final bubble = _Bubble(
      content: content,
      frame: frame,
      overrides: overrides,
      opacity: opacity,
      onPressed: onPressed,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final inStack =
            constraints.hasBoundedWidth &&
            constraints.hasBoundedHeight &&
            constraints.maxWidth > frame.width + 1;
        final sized = SizedBox(width: frame.width, child: bubble);
        if (!inStack) return sized;
        return CustomSingleChildLayout(
          delegate: _Placement(
            x0: frame.x0,
            x1: frame.x1,
            centerY: centerY,
            rtl: Directionality.of(context) == TextDirection.rtl,
          ),
          child: sized,
        );
      },
    );
  }
}

/// Lays the bubble at its frame across the stack (mirrored in English) and
/// centred on its y.
class _Placement extends SingleChildLayoutDelegate {
  const _Placement({
    required this.x0,
    required this.x1,
    required this.centerY,
    required this.rtl,
  });

  final double x0;
  final double x1;
  final double centerY;
  final bool rtl;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: x1 - x0);

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(rtl ? x0 : size.width - x1, centerY - childSize.height / 2);

  @override
  bool shouldRelayout(_Placement oldDelegate) =>
      oldDelegate.x0 != x0 ||
      oldDelegate.x1 != x1 ||
      oldDelegate.centerY != centerY ||
      oldDelegate.rtl != rtl;
}

/// The bubble's text roles: white on the strong blue.
final class _Styles {
  const _Styles({
    required this.label,
    required this.title,
    required this.meta,
    required this.unit,
    required this.question,
    required this.cta,
    required this.kidLabel,
    required this.kidTitle,
  });

  /// The roles for [content] in a bubble [width] wide. The label and the
  /// meta keep the design's line on one line, so the design's 170 holds the
  /// bubble, and the running floor where large text wraps them.
  factory _Styles.of(
    BuildContext context,
    BubbleContent content,
    double width,
  ) {
    final texts = context.texts;
    final colors = context.colors;
    final white = colors.onPrimaryStrong;
    final soft = white.withValues(alpha: .9);
    final inner = width - 2 * _Bubble.padX;
    final textWidth = inner - _Bubble.gap - _Bubble.disk;
    final question = texts
        .sized(texts.captionStrong, size: 12, line: 16, running: false)
        .copyWith(color: white);
    final asked = content.question;
    final unitWidth = asked == null
        ? inner
        : inner - TextMeasure(context).width(asked, question) - AppSpacing.sm;
    TextStyle fitted(String text, double size, double line, double width) =>
        texts
            .sizedFor(
              context,
              texts.caption,
              text: text,
              width: width,
              size: size,
              line: line,
            )
            .copyWith(color: soft);

    return _Styles(
      label: fitted(content.label, 13, 18, textWidth),
      title: texts
          .sized(texts.title, size: 20, line: 26, running: false)
          .copyWith(color: white),
      meta: fitted(
        content.meta,
        13,
        20,
        textWidth - (content.ai ? _Bubble.spark + AppSpacing.xs : 0),
      ),
      unit: fitted(content.unitLine, 12, 16, unitWidth),
      question: question,
      cta: texts
          .sized(texts.button, size: 16, line: 16, running: false)
          .copyWith(color: colors.primaryStrong),
      kidLabel: texts
          .sized(texts.caption, size: 15, line: 20, running: false)
          .copyWith(color: white.withValues(alpha: .92)),
      kidTitle: texts
          .sized(texts.kidsWord, size: 26, line: 34, running: false)
          .copyWith(color: white),
    );
  }

  final TextStyle label;
  final TextStyle title;
  final TextStyle meta;
  final TextStyle unit;
  final TextStyle question;
  final TextStyle cta;
  final TextStyle kidLabel;
  final TextStyle kidTitle;
}

/// The card itself: the fill, its four tails (one shown), the content.
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.content,
    required this.frame,
    required this.overrides,
    required this.opacity,
    required this.onPressed,
  });

  final BubbleContent content;
  final BubbleFrame frame;
  final MapOverrides overrides;
  final double opacity;
  final VoidCallback onPressed;

  static const padX = 14.0;
  static const padY = 12.0;
  static const partialPadY = 10.0;
  static const gap = 12.0;
  static const disk = 44.0;
  static const spark = 12.0;
  static const picture = 56.0;
  static const kidPicture = 46.0;
  static const ctaGap = 10.0;
  static const cta = 52.0;
  static const kidCta = 56.0;
  static const barGap = 6.0;
  static const bar = 4.0;
  static const labelLines = 2;
  static const titleLines = 2;
  static const metaLines = 2;

  /// The unit's line wraps rather than lose Emar's page at large text.
  static const unitLines = 2;
  static const radius = 24.0;
  static const tail = 18.0;

  /// The pop's keyframes (M1, M6): .85 → 1.02 at .7 → 1, opacity in by .7.
  static const _popPeak = 1.02;
  static const _popAt = .7;

  static ({double scale, double opacity}) _pop(double t) {
    if (t >= 1) return (scale: 1, opacity: 1);
    final e = AppMotion.homePop.transform(t.clamp(0.0, 1.0));
    if (e <= _popAt) {
      final k = e / _popAt;
      return (
        scale: lerpDouble(AppMotion.homeBubbleFrom, _popPeak, k)!,
        opacity: k,
      );
    }
    return (
      scale: lerpDouble(_popPeak, 1, (e - _popAt) / (1 - _popAt))!,
      opacity: 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final styles = _Styles.of(context, content, frame.width);
    final pop = _pop(overrides.bubbleIn);
    final scale = overrides.bubbleScale;
    final faded = (scale < .95 ? .85 : 1.0) * opacity * pop.opacity;
    final fill = colors.primaryStrong;
    final slide = overrides.tail != null
        ? Duration.zero
        : AppMotion.resolve(context, AppMotion.homeTail);
    final fade = AppMotion.resolve(context, AppMotion.homeTailSide);
    Widget tailAt(TailSide side) => AnimatedOpacity(
      opacity: frame.side == side ? 1 : 0,
      duration: fade,
      curve: AppMotion.out,
      child: Transform.rotate(
        angle: math.pi / 4,
        child: Container(
          width: tail,
          height: tail,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
    final padY = content.partial && !content.kids ? partialPadY : _Bubble.padY;
    return Opacity(
      opacity: faded.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: scale * pop.scale,
        child: Semantics(
          button: true,
          label: content.semantics,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPressed,
            child: ExcludeSemantics(
              child: PressScale(
                scale: AppMotion.scaleSmall,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Physical left in right-to-left is the end: the tails
                    // mirror with the bubble in English.
                    AnimatedPositionedDirectional(
                      duration: slide,
                      curve: AppMotion.homeEmphasis,
                      top: -tail / 2,
                      end: frame.tailX,
                      child: tailAt(TailSide.top),
                    ),
                    AnimatedPositionedDirectional(
                      duration: slide,
                      curve: AppMotion.homeEmphasis,
                      bottom: -tail / 2,
                      end: frame.tailX,
                      child: tailAt(TailSide.bottom),
                    ),
                    PositionedDirectional(
                      top: 0,
                      bottom: 0,
                      end: -tail / 2,
                      child: Center(child: tailAt(TailSide.left)),
                    ),
                    PositionedDirectional(
                      top: 0,
                      bottom: 0,
                      start: -tail / 2,
                      child: Center(child: tailAt(TailSide.right)),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(
                          content.kids ? kidRadius : radius,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: padX,
                          vertical: padY,
                        ),
                        child: content.kids
                            ? _kidContent(context, styles)
                            : _content(context, styles),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, _Styles styles) {
    final colors = context.colors;
    final white = colors.onPrimaryStrong;
    final lesson = content.lesson;
    final question = content.question;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Opacity(
          opacity: overrides.bubbleContent.clamp(0.0, 1.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          content.label,
                          style: styles.label,
                          maxLines: labelLines,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          content.title,
                          style: styles.title,
                          maxLines: titleLines,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: [
                            if (content.ai) ...[
                              AiSpark(size: spark, color: styles.meta.color),
                              const SizedBox(width: AppSpacing.xs),
                            ],
                            Flexible(
                              child: Text(
                                content.meta,
                                style: styles.meta,
                                maxLines: metaLines,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: gap),
                  Container(
                    width: disk,
                    height: disk,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: white.withValues(alpha: .15),
                    ),
                    alignment: Alignment.center,
                    child: lesson != null
                        ? kindIcon(lesson, color: white, size: AppSizes.iconMd)
                        : AppIconView(
                            content.icon ?? AppIcon.lessonInteractiveText,
                            color: white,
                          ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      content.unitLine,
                      style: styles.unit,
                      maxLines: unitLines,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (question != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Text(question, style: styles.question, maxLines: 1),
                  ],
                ],
              ),
              if (content.partial) ...[
                const SizedBox(height: barGap),
                ClipRRect(
                  borderRadius: BorderRadius.circular(bar / 2),
                  child: SizedBox(
                    height: bar,
                    child: ColoredBox(
                      color: white.withValues(alpha: .3),
                      child: FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: content.share.clamp(0.0, 1.0),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: white,
                            borderRadius: BorderRadius.circular(bar / 2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: ctaGap),
        Container(
          height: cta,
          decoration: BoxDecoration(
            color: white,
            borderRadius: BorderRadius.circular(cta / 2),
          ),
          alignment: Alignment.center,
          child: Text(content.cta, style: styles.cta, maxLines: 1),
        ),
      ],
    );
  }

  Widget _kidContent(BuildContext context, _Styles styles) {
    final colors = context.colors;
    final white = colors.onPrimaryStrong;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Opacity(
          opacity: overrides.bubbleContent.clamp(0.0, 1.0),
          child: Row(
            children: [
              ClipOval(
                child: Container(
                  width: picture,
                  height: picture,
                  color: colors.primary.surface,
                  alignment: Alignment.center,
                  child: KidPicture(
                    url: content.picture,
                    size: kidPicture,
                    fallback: switch (content.lesson) {
                      final lesson? => kindIcon(
                        lesson,
                        color: colors.primary.text,
                        size: AppSizes.iconMd,
                      ),
                      null => null,
                    },
                  ),
                ),
              ),
              const SizedBox(width: gap),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      content.label,
                      style: styles.kidLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      content.title,
                      style: styles.kidTitle,
                      maxLines: titleLines,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ctaGap),
        Container(
          height: kidCta,
          decoration: BoxDecoration(
            color: white,
            borderRadius: BorderRadius.circular(kidCta / 2),
          ),
          alignment: Alignment.center,
          // A media glyph: never mirrored.
          child: Icon(
            Icons.play_arrow_rounded,
            size: 28,
            color: colors.primaryStrong,
          ),
        ),
      ],
    );
  }
}
