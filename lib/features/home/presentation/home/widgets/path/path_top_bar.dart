import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/pulse.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/goal_ring.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/presentation/home/scene/home_scene.dart';
import 'package:englizia/features/home/presentation/home/scene/stage_metrics.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/top_bar.dart';
import 'package:flutter/material.dart';

/// On home's blue head: the level (it opens the tracks), the streak, and today's
/// minutes in their ring. What the server leaves out isn't there.
class PathTopBar extends StatelessWidget {
  const PathTopBar({
    required this.home,
    required this.onTracks,
    required this.onStreak,
    required this.onPageSearch,
    this.onLongPress,
    super.key,
  });

  final HomeSnapshot home;
  final VoidCallback onTracks;
  final VoidCallback onStreak;

  /// Emar's page search; null on any other track.
  final VoidCallback? onPageSearch;

  /// Mock mode only: opens the dev page.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final streak = home.streak;
    final search = onPageSearch;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onLongPress: onLongPress,
      child: ContentWidth(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: StageMetrics.topBar),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TrackCapsule(
                    title: contentText(home.enrollment.title),
                    level: contentText(home.level.label),
                    onHero: true,
                    onPressed: onTracks,
                  ),
                ),
              ),
              if (streak != null)
                Pulse(
                  trigger: streak.current,
                  child: HomeFlame(
                    streak: streak.current,
                    freezes: streak.freezes,
                    maxFreezes: streak.maxFreezes,
                    atRisk: false,
                    wobble: const AlwaysStoppedAnimation(0),
                    overrides: HeaderOverrides.none,
                    onHero: true,
                    onPressed: onStreak,
                  ),
                ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (search != null)
                      HomePageSearch(onPressed: search, onHero: true),
                    if (!home.v01)
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _Today(home: home),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «7/10 د» after its ring, which beats once the goal is reached.
class _Today extends StatelessWidget {
  const _Today({required this.home});

  final HomeSnapshot home;

  static const _ring = 24.0;
  static const _stroke = 4.5;
  static const _track = .35;
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = colors.onPrimaryStrong;
    final goal = home.goalMinutes;
    final minutes = home.todayMinutes;
    final reached = goal > 0 && minutes >= goal;
    return Semantics(
      container: true,
      label: 'home_today_minutes'.plural(goal, namedArgs: {'min': '$minutes'}),
      excludeSemantics: true,
      child: Pulse(
        trigger: reached,
        child: HeroPill(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GoalRing(
                share: goal <= 0 ? 0 : minutes / goal,
                color: colors.reward.fill,
                track: ink.withValues(alpha: _track),
                size: _ring,
                stroke: _stroke,
              ),
              const SizedBox(width: _gap),
              Text(
                'home_minutes_unit'.tr(
                  namedArgs: {'min': '$minutes', 'goal': '$goal'},
                ),
                maxLines: 1,
                style: context.texts.bodyStrong.copyWith(
                  color: ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
