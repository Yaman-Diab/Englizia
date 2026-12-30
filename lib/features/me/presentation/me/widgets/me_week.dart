import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/when_seen.dart';
import 'package:englizia/core/design_system/widgets/dashed_border.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/features/me/domain/entities/profile.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// A weekday as the app's keys name it.
String weekdayName(DateTime day) => switch (day.weekday) {
  DateTime.monday => 'me_day_mon'.tr(),
  DateTime.tuesday => 'me_day_tue'.tr(),
  DateTime.wednesday => 'me_day_wed'.tr(),
  DateTime.thursday => 'me_day_thu'.tr(),
  DateTime.friday => 'me_day_fri'.tr(),
  DateTime.saturday => 'me_day_sat'.tr(),
  _ => 'me_day_sun'.tr(),
};

String _weekdayShort(DateTime day) => switch (day.weekday) {
  DateTime.monday => 'me_short_mon'.tr(),
  DateTime.tuesday => 'me_short_tue'.tr(),
  DateTime.wednesday => 'me_short_wed'.tr(),
  DateTime.thursday => 'me_short_thu'.tr(),
  DateTime.friday => 'me_short_fri'.tr(),
  DateTime.saturday => 'me_short_sat'.tr(),
  _ => 'me_short_sun'.tr(),
};

/// «هذا الأسبوع»: a thick bar a day against the goal's line, checked where it
/// was met, a frozen day striped, days to come dashed, today marked; read as
/// one sentence.
class WeekCard extends StatelessWidget {
  const WeekCard({required this.week, required this.grow, super.key});

  final StudyWeek week;

  /// The bars grow one after another: the day's first view.
  final bool grow;

  static const _chart = 150.0;
  static const _bar = 40.0;
  static const _goalAt = 50.0;
  static const _top = 100.0;

  /// The day's letter and today's mark under the bars.
  static const _letter = 20.0;
  static const _mark = 4.0;
  static const _foot = AppSpacing.sm + _letter + AppSpacing.xxs + _mark;

  String _sentence() {
    final days = [
      for (final (index, day) in week.days.indexed)
        if (!day.future)
          () {
            final name = index == week.today
                ? 'me_week_today'.tr(args: [weekdayName(day.date)])
                : weekdayName(day.date);
            final state = day.frozen
                ? 'me_day_frozen'.tr()
                : (day.minutes ?? 0) > 0
                ? 'unit_minutes'.plural(day.minutes!)
                : 'me_day_none'.tr();
            return 'me_week_day'.tr(namedArgs: {'day': name, 'state': state});
          }(),
    ];
    return 'me_week_semantics'.tr(
      namedArgs: {
        'goal': 'unit_minutes'.plural(week.goalMinutes),
        'days': days.join('list_separator'.tr()),
        'summary': 'me_week_goal_days'.plural(week.goalDays),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final perMinute = _goalAt / week.goalMinutes;
    final reduce = AppMotion.reduceMotion(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MeHeading('me_this_week'.tr()),
        RaisedCard(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 16, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label: _sentence(),
                excludeSemantics: true,
                child: SizedBox(
                  height: _chart,
                  // The whole chart grows together, once it is in sight.
                  child: WhenSeen(
                    builder: (context, seen) => Stack(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (index, day) in week.days.indexed) ...[
                              if (index > 0)
                                const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: _DayColumn(
                                  day: day,
                                  today: index == week.today,
                                  goal: week.goalMinutes,
                                  height: math.min(
                                    _top,
                                    (day.minutes ?? 0) * perMinute,
                                  ),
                                  delay: AppMotion.stagger * index,
                                  grow: grow && !reduce && seen,
                                  label: _weekdayShort(day.date),
                                ),
                              ),
                            ],
                          ],
                        ),
                        PositionedDirectional(
                          start: 0,
                          end: 0,
                          bottom: _foot + _goalAt,
                          child: _GoalLine(
                            label: 'me_goal_line'.tr(
                              args: ['${week.goalMinutes}'],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'me_week_goal_days'.plural(week.goalDays),
                style: texts.bodyStrong,
              ),
              const SizedBox(height: AppSpacing.sm),
              ExcludeSemantics(
                child: Wrap(
                  spacing: 14,
                  runSpacing: AppSpacing.xs + 2,
                  children: [
                    _Legend(label: 'me_legend_goal'.tr(), kind: _Key.goal),
                    _Legend(label: 'me_legend_frozen'.tr(), kind: _Key.frozen),
                    _Legend(label: 'me_legend_none'.tr(), kind: _Key.none),
                    _Legend(label: 'me_legend_future'.tr(), kind: _Key.future),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GoalLine extends StatelessWidget {
  const _GoalLine({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            size: const Size(double.infinity, 1.5),
            painter: _DashPainter(colors.textSecondary),
          ),
          PositionedDirectional(
            end: 0,
            bottom: 3,
            child: Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppSpacing.xs),
              ),
              child: Text(
                label,
                style: context.texts.captionStrong.copyWith(
                  color: colors.textSecondary,
                  fontSize: 11,
                  height: 16 / 11,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + 4, size.width), 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.day,
    required this.today,
    required this.goal,
    required this.height,
    required this.delay,
    required this.grow,
    required this.label,
  });

  final StudyDay day;
  final bool today;
  final int goal;
  final double height;
  final Duration delay;
  final bool grow;
  final String label;

  static const _frozen = 50.0;
  static const _future = 24.0;
  static const _empty = 8.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final minutes = day.minutes ?? 0;
    final met = minutes >= goal;
    Widget bar(double height, {Color? color, Border? border, Widget? child}) =>
        Container(
          height: height,
          alignment: Alignment.center,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: color,
            border: border,
            borderRadius: BorderRadius.circular(
              math.min(AppRadius.md, height / 2),
            ),
          ),
          child: child,
        );
    Widget column;
    if (day.frozen) {
      column = bar(
        _frozen,
        color: colors.ice.surface,
        child: CustomPaint(
          painter: _StripePainter(colors.ice.fill),
          child: Center(
            child: Icon(
              Icons.ac_unit_rounded,
              size: AppSizes.iconMd - AppSpacing.xs,
              color: colors.ice.text,
            ),
          ),
        ),
      );
    } else if (day.future) {
      column = DashedBorder(
        color: colors.border,
        radius: _future / 2,
        width: AppSizes.outline,
        child: const SizedBox(height: _future, width: double.infinity),
      );
    } else if (minutes == 0) {
      column = bar(_empty, color: colors.border);
    } else if (met) {
      column = bar(
        height,
        color: colors.primaryStrong,
        child: AppIconView(
          AppIcon.check,
          size: AppSizes.iconMd - AppSpacing.xs,
          color: colors.onPrimaryStrong,
        ),
      );
    } else {
      column = bar(
        math.max(_empty, height),
        color: colors.primary.surface,
        border: Border.all(
          color: colors.primaryStrong,
          width: AppSizes.outline,
        ),
      );
    }
    if (grow && !day.future) {
      column = column
          .animate(delay: delay)
          .scaleY(
            begin: 0,
            end: 1,
            alignment: Alignment.bottomCenter,
            duration: AppMotion.meBarGrow,
            curve: AppMotion.smoothOut,
          );
    }
    final ink = today ? colors.primary.text : colors.textSecondary;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: WeekCard._bar),
          child: column,
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: WeekCard._letter,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: context.texts.captionStrong.copyWith(color: ink),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Container(
          width: 14,
          height: WeekCard._mark,
          decoration: BoxDecoration(
            color: today ? colors.primary.text : null,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}

class _StripePainter extends CustomPainter {
  _StripePainter(this.color);

  final Color color;

  static const _stripe = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: .4)
      ..strokeWidth = _stripe;
    for (var x = -size.height; x < size.width; x += _stripe * 2.6) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_StripePainter old) => old.color != color;
}

enum _Key { goal, frozen, none, future }

class _Legend extends StatelessWidget {
  const _Legend({required this.label, required this.kind});

  final String label;
  final _Key kind;

  static const _size = 14.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget filled(Color color, {Widget? child}) => Container(
      width: _size,
      height: _size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppSpacing.xs),
      ),
      child: child,
    );
    final square = switch (kind) {
      _Key.goal => filled(colors.primaryStrong),
      _Key.frozen => filled(
        colors.ice.surface,
        child: Icon(Icons.ac_unit_rounded, size: _size, color: colors.ice.text),
      ),
      _Key.none => filled(colors.border),
      _Key.future => DashedBorder(
        color: context.scheme.outline,
        radius: AppSpacing.xs,
        width: 1.5,
        child: const SizedBox.square(dimension: _size),
      ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        square,
        const SizedBox(width: AppSpacing.xs + 2),
        Text(
          label,
          style: context.texts.caption.copyWith(
            color: colors.textSecondary,
            fontSize: 12,
            height: 18 / 12,
          ),
        ),
      ],
    );
  }
}
