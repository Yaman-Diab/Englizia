import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/kids/kid_parts.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/when_seen.dart';
import 'package:englizia/core/design_system/widgets/icon_square.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/core/design_system/widgets/streak_flame.dart';
import 'package:englizia/core/settings/app_haptics.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// «إنجازاتك»: the streak in its orange, the points in their amber, then
/// lessons, words and days side by side.
class MeAchievements extends StatelessWidget {
  const MeAchievements({
    required this.profile,
    required this.count,
    required this.onStreak,
    super.key,
  });

  final Profile profile;

  /// The day's first view: numbers count up, the flame beats.
  final bool count;
  final VoidCallback onStreak;

  static const _gap = AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    final tiles = context.colors.tiles;
    final words = profile.wordsSaved;
    final streak = profile.streak;
    final points = profile.points;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MeHeading('me_achievements'.tr()),
        if (streak != null) ...[
          _StreakCard(streak: streak, count: count, onPressed: onStreak),
          const SizedBox(height: _gap),
        ],
        if (points != null) ...[
          _PointsCard(points: points, count: count),
          const SizedBox(height: _gap),
        ],
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm + AppSpacing.xxs,
            children: [
              _Tile(
                icon: AppIcon.check,
                tile: tiles.green,
                value: profile.lessonsDone,
                label: 'me_lessons_done'.tr(),
                semantics: 'me_lessons_semantics'.plural(profile.lessonsDone),
                count: count,
              ),
              if (words != null)
                _Tile(
                  icon: AppIcon.bookmark,
                  tile: tiles.blue,
                  value: words,
                  label: 'me_words_saved'.tr(),
                  semantics: 'me_words_semantics'.plural(words),
                  count: count,
                ),
              _Tile(
                icon: AppIcon.calendar,
                tile: tiles.sky,
                value: profile.learningDays,
                label: 'me_learning_days'.tr(),
                semantics: 'me_days_semantics'.plural(profile.learningDays),
                count: count,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.tile,
    required this.value,
    required this.label,
    required this.semantics,
    required this.count,
  });

  final AppIcon icon;
  final TileColors tile;
  final int value;
  final String label;
  final String semantics;
  final bool count;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final ink = context.colors.textPrimary;
    return Expanded(
      child: Semantics(
        label: semantics,
        excludeSemantics: true,
        child: RaisedCard(
          color: tile.background,
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconSquare.app(icon, tile: tile),
              const SizedBox(height: AppSpacing.sm),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: MeNumber(
                  value: value,
                  count: count,
                  style: texts.display.copyWith(color: ink),
                ),
              ),
              Text(label, style: texts.caption.copyWith(color: ink)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({
    required this.streak,
    required this.count,
    required this.onPressed,
  });

  final Streak streak;
  final bool count;
  final VoidCallback onPressed;

  static const _flame = 104.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final broken = streak.current == 0;
    final moves = count && !AppMotion.reduceMotion(context);
    final ink = broken ? colors.textPrimary : colors.onStreakStrong;
    Widget flame = broken
        ? AppIconView(AppIcon.flame, size: _flame - 20, color: colors.border)
        : StreakFlame(
            size: _flame,
            color: colors.onPrimaryStrong,
            heart: colors.streak.fill,
          );
    if (moves && !broken) {
      final still = flame;
      flame = WhenSeen(
        builder: (context, seen) => seen
            ? still
                  .animate(delay: AppMotion.fast)
                  .scaleXY(end: 1.14, duration: AppMotion.meFlameBeat * .25)
                  .then()
                  .scaleXY(end: 1 / 1.14, duration: AppMotion.meFlameBeat * .25)
                  .then()
                  .scaleXY(end: 1.08, duration: AppMotion.meFlameBeat * .25)
                  .then()
                  .scaleXY(end: 1 / 1.08, duration: AppMotion.meFlameBeat * .25)
            : still,
      );
    }
    Widget freezes = _Freezes(streak: streak);
    if (moves) {
      final still = freezes;
      freezes = WhenSeen(
        builder: (context, seen) => seen
            ? still
                  .animate(delay: AppMotion.meShineDelay)
                  .shimmer(
                    duration: AppMotion.meShine,
                    color: colors.ice.fill.withValues(alpha: .5),
                  )
            : still,
      );
    }
    void open() {
      AppHaptics.selectionClick();
      onPressed();
    }

    return Semantics(
      button: true,
      onTap: open,
      label: 'me_streak_semantics'.tr(
        namedArgs: {
          'days': 'me_streak_count'.plural(streak.current),
          'longest': '${streak.longest}',
          'have': '${streak.freezes}',
          'max': '${streak.maxFreezes}',
        },
      ),
      excludeSemantics: true,
      child: RaisedCard(
        onTap: open,
        gradient: broken
            ? null
            : LinearGradient(
                begin: const Alignment(-1, -1),
                end: const Alignment(1, 1),
                colors: [colors.streak.fill, colors.streak.strong],
              ),
        edge: broken ? null : colors.streak.edge,
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg + AppSpacing.xxs,
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MeNumber(
                    value: streak.current,
                    count: count,
                    style: texts.display.copyWith(
                      color: ink,
                      fontSize: 46,
                      height: 1.15,
                    ),
                  ),
                  Text(
                    'me_streak_label'.plural(streak.current),
                    style: texts.bodyStrong.copyWith(color: ink),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm + AppSpacing.xxs,
                    runSpacing: AppSpacing.xs + AppSpacing.xxs,
                    children: [
                      Text(
                        'me_streak_longest'.tr(args: ['${streak.longest}']),
                        style: texts.caption.copyWith(color: ink),
                      ),
                      freezes,
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SizedBox.square(
              dimension: _flame,
              child: Center(child: flame),
            ),
          ],
        ),
      ),
    );
  }
}

/// «تجميد: 2 من 3», with its snowflake.
class _Freezes extends StatelessWidget {
  const _Freezes({required this.streak});

  final Streak streak;

  static const _height = 30.0;

  @override
  Widget build(BuildContext context) {
    final ice = context.colors.ice;
    return Container(
      constraints: const BoxConstraints(minHeight: _height),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.sm + AppSpacing.xxs,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: ice.surface,
        borderRadius: BorderRadius.circular(_height / 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.ac_unit_rounded, size: 16, color: ice.text),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              'me_freeze'.tr(
                namedArgs: {
                  'have': '${streak.freezes}',
                  'max': '${streak.maxFreezes}',
                },
              ),
              style: context.texts.captionStrong.copyWith(color: ice.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _PointsCard extends StatelessWidget {
  const _PointsCard({required this.points, required this.count});

  final Points points;
  final bool count;

  static const _star = 50.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'me_points_semantics'.tr(
      namedArgs: {
        'total': MeNumber.format(points.total),
        'week': MeNumber.format(points.week),
      },
    ),
    excludeSemantics: true,
    child: RaisedCard(
      color: context.colors.reward.surface,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          const KidStar(size: _star),
          const SizedBox(width: AppSpacing.md),
          _Points(value: points.total, label: 'me_xp_total'.tr(), count: count),
          const SizedBox(width: AppSpacing.sm),
          _Points(value: points.week, label: 'me_xp_week'.tr(), count: count),
        ],
      ),
    ),
  );
}

class _Points extends StatelessWidget {
  const _Points({
    required this.value,
    required this.label,
    required this.count,
  });

  final int value;
  final String label;
  final bool count;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = context.texts.title.copyWith(color: colors.reward.text);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              textDirection: TextDirection.ltr,
              children: [
                MeNumber(value: value, count: count, style: style),
                const SizedBox(width: AppSpacing.xs),
                Text('me_xp'.tr(), style: style),
              ],
            ),
          ),
          Text(
            label,
            style: context.texts.caption.copyWith(color: colors.textPrimary),
          ),
        ],
      ),
    );
  }
}
