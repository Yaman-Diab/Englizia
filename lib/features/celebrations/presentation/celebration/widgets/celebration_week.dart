import 'dart:math' as math;

import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/features/celebrations/presentation/celebration/motion/celebration_timeline.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/kid_week.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:flutter/material.dart';

/// The week under a streak's celebration: a coin for each day kept, joined in
/// a bar where they follow each other. The day told of ([told]) flips in the
/// air and drops into its place; a whole week lights up from end to end.
class CelebrationWeek extends StatelessWidget {
  const CelebrationWeek({
    required this.week,
    required this.told,
    required this.ms,
    super.key,
  });

  final StudyWeek week;

  /// The index in the week's days, or -1 for none.
  final int told;
  final double ms;

  static const _coin = 30.0;

  /// The day a freeze kept last; -1 when it isn't in this week.
  static int frozenIn(StudyWeek week) =>
      week.days.lastIndexWhere((day) => day.frozen);

  bool _reached(int index) =>
      !week.days[index].frozen &&
      ((index == told) ||
          (week.days[index].minutes ?? 0) >= math.max(1, week.goalMinutes));

  bool _kept(int index) =>
      index >= 0 &&
      index < week.days.length &&
      (week.days[index].frozen || _reached(index));

  /// The learner's days fill the week.
  static bool whole(StudyWeek week, int told) {
    final strip = CelebrationWeek(week: week, told: told, ms: 0);
    return week.days.isNotEmpty &&
        [for (var i = 0; i < week.days.length; i++) i].every(strip._kept);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final landed = Beat.at(ms, Beat.coinLands - 60, Beat.coinLands + 160);
    final wave = whole(week, told)
        ? Beat.at(ms, Beat.wave, Beat.end, AppMotion.inOut) *
              (week.days.length + 1)
        : -1.0;
    ToneColors toneOf(int index) =>
        week.days[index].frozen ? colors.info : colors.streak;
    return Row(
      children: [
        for (final (i, day) in week.days.indexed)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Text(
                    KidWeek.letterOf(day.date),
                    style: context.texts.captionStrong.copyWith(
                      color: i == told ? toneOf(i).text : colors.textSecondary,
                    ),
                  ),
                ),
                SizedBox(
                  height: _coin,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      // The bar between two days kept, half in each.
                      for (final side in const [-1, 1])
                        if (_kept(i) && _kept(i + side))
                          Align(
                            alignment: AlignmentDirectional(side * 1.0, 0),
                            child: FractionallySizedBox(
                              widthFactor:
                                  .5 *
                                  (i == told || i + side == told ? landed : 1),
                              child: SizedBox(
                                height: _coin,
                                child: ColoredBox(color: toneOf(i).surface),
                              ),
                            ),
                          ),
                      _socket(context),
                      if (_kept(i))
                        _coinOf(
                          toneOf(i),
                          colors.surface,
                          frozen: day.frozen,
                          flies: i == told,
                          lit: wave < 0
                              ? 0
                              : math.max(0, 1 - (wave - i - .5).abs()),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _socket(BuildContext context) => Container(
    width: _coin,
    height: _coin,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.scheme.outlineVariant,
    ),
  );

  Widget _coinOf(
    ToneColors tone,
    Color mark, {
    required bool frozen,
    required bool flies,
    required double lit,
  }) {
    final flight = flies ? Beat.at(ms, Beat.coin, Beat.coinLands) : 1.0;
    if (flight <= 0) return const SizedBox.shrink();
    final up = math.sin(math.pi * flight) * 54;
    final pressed = flies
        ? math.sin(math.pi * Beat.at(ms, Beat.coinLands, Beat.coinLands + 200))
        : 0.0;
    return Transform.translate(
      offset: Offset(0, -up - lit * 5),
      child: Transform.scale(
        scaleX:
            math.max(.08, math.cos(flight * math.pi * 4).abs()) + pressed * .22,
        scaleY: 1 - pressed * .16 + lit * .12,
        child: Container(
          width: _coin,
          height: _coin,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: tone.fill),
          child: AppIconView(
            frozen ? AppIcon.snowflake : AppIcon.check,
            size: 18,
            stroke: 3,
            color: mark,
          ),
        ),
      ),
    );
  }
}
