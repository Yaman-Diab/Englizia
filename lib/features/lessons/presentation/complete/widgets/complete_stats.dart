import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/core/design_system/widgets/xp_amount.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/lessons/presentation/complete/cubit/lesson_complete_cubit.dart';
import 'package:flutter/material.dart';

/// One row of numbers with lines between them, not cards: the points, right at
/// the first attempt, and the time.
class CompleteStats extends StatelessWidget {
  const CompleteStats({required this.state, required this.xpDelay, super.key});

  final LessonCompleteState state;

  /// When the points may start counting, once they have arrived.
  final Duration xpDelay;

  static const _waitIcon = 24.0;
  static const _valueHeight = 30.0;

  int get _minutes {
    final minutes = (state.seconds / 60).round();
    return minutes < 1 ? 1 : minutes;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final value = texts.title.copyWith(color: colors.textPrimary);
    final stats = <_Stat>[
      if (state.showsXp)
        state.waitingForServer
            ? _Stat(
                value: AppIconView(
                  AppIcon.clock,
                  size: _waitIcon,
                  color: colors.info.fill,
                ),
                label: 'lesson_done_counted_later'.tr(),
                tone: colors.info,
              )
            : _Stat(
                value: XpAmount(
                  ticks: true,
                  xp: state.result?.xp ?? 0,
                  style: texts.title,
                  delay: xpDelay,
                ),
                label: 'lesson_done_points'.tr(),
                tone: colors.reward,
              ),
      if (state.counted > 0)
        _Stat(
          value: Text(
            'lesson_done_first_value'.tr(
              namedArgs: {
                'right': '${state.rightFirstTime}',
                'total': '${state.counted}',
              },
            ),
            style: value,
          ),
          label: 'lesson_done_first'.tr(),
          tone: colors.success,
          mark: AppIcon.target,
        ),
      _Stat(
        value: Text(
          'lesson_done_minutes'.tr(namedArgs: {'minutes': '$_minutes'}),
          style: value,
        ),
        label: 'lesson_done_time'.tr(),
        tone: colors.primary,
        mark: AppIcon.clock,
      ),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          for (final stat in stats)
            Expanded(
              child: _Tile(stat: stat, height: _valueHeight),
            ),
        ],
      ),
    );
  }
}

/// One number: its name on its own colour, over a card with its mark.
class _Tile extends StatelessWidget {
  const _Tile({required this.stat, required this.height});

  final _Stat stat;
  final double height;

  static const _rim = 3.0;
  static const _radius = 22.0;
  static const _mark = 36.0;
  static const _icon = 22.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    // Points are amber, which is light: its words are dark.
    final reward = stat.tone == colors.reward;
    final ground = reward ? stat.tone.fill : stat.tone.strong;
    final ink = reward ? colors.onStreakStrong : colors.onPrimaryStrong;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ground,
        borderRadius: BorderRadius.circular(_radius),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(_rim),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.xs,
              ),
              child: Text(
                stat.label,
                textAlign: TextAlign.center,
                style: texts.captionStrong.copyWith(color: ink),
              ),
            ),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(_radius - _rim),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.sm + 2,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: _mark,
                        height: _mark,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ground,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: switch (stat.mark) {
                          final mark? => AppIconView(
                            mark,
                            size: _icon,
                            color: ink,
                          ),
                          null => Icon(
                            Icons.star_rounded,
                            size: _icon + 4,
                            color: ink,
                          ),
                        },
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SizedBox(
                        height: height,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: stat.value,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _Stat {
  const _Stat({
    required this.value,
    required this.label,
    required this.tone,
    this.mark,
  });

  final Widget value;
  final String label;
  final ToneColors tone;

  /// The points' star when null.
  final AppIcon? mark;
}

/// What the server adds between the numbers and the unit: the words saved, what
/// still waits to be judged, and what to review.
class CompleteExtras extends StatelessWidget {
  const CompleteExtras({required this.state, required this.onWords, super.key});

  final LessonCompleteState state;
  final VoidCallback onWords;

  static const _plant = 44.0;
  static const _iconSize = 20.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final words = state.result?.wordsSaved ?? 0;
    final concepts = state.result?.concepts ?? const <String>[];
    final review = !state.perfect && concepts.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (words > 0) ...[
          const SizedBox(height: AppSpacing.xl),
          RaisedCard(
            onTap: onWords,
            color: colors.success.surface,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm + 2,
            ),
            child: Row(
              children: [
                const ExcludeSemantics(
                  child: DrawingView(Drawing.plant2, height: _plant),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'lesson_done_words'.plural(words),
                    style: texts.bodyStrong.copyWith(color: colors.textPrimary),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'lesson_done_show_words'.tr(),
                  style: texts.captionStrong.copyWith(
                    color: colors.success.text,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: AppSizes.iconMd,
                  color: colors.success.text,
                ),
              ],
            ),
          ),
        ],
        if (state.pending > 0) ...[
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIconView(
                AppIcon.clock,
                size: _iconSize,
                color: colors.info.fill,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'lesson_done_pending'.plural(state.pending),
                  style: texts.caption.copyWith(color: colors.textPrimary),
                ),
              ),
            ],
          ),
        ],
        if (review) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            'lesson_done_review'.tr(),
            style: texts.bodyStrong.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final concept in concepts)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.info.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      contentText(concept),
                      style: texts.captionStrong.copyWith(
                        color: colors.info.text,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'lesson_done_review_when'.tr(),
            style: texts.caption.copyWith(color: colors.textSecondary),
          ),
        ],
        // Keeps the width while there is nothing yet, for the place to open.
        const SizedBox(width: double.infinity),
      ],
    );
  }
}
