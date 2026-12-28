import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/path_tones.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter/material.dart';

/// A unit's name over its lessons: the one being learned in the strong blue
/// with [onUnits] at its end, one to come grey with a lock, one done with a
/// check. The bar opens the unit.
class UnitBar extends StatelessWidget {
  const UnitBar({
    required this.unit,
    required this.onPressed,
    this.onUnits,
    super.key,
  });

  final HomeUnit unit;
  final VoidCallback onPressed;

  /// The list of the level's units.
  final VoidCallback? onUnits;

  static const _edge = 5.0;
  static const _icon = 26.0;
  static const _divider = 28.0;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final status = unit.status;
    final tone = switch (status) {
      UnitLessonStatus.current => PathTones.unit(context),
      UnitLessonStatus.locked => PathTones.muted(context),
      UnitLessonStatus.done => _done(context),
      UnitLessonStatus.open => PathTones.open(context),
    };
    final words = _line();
    final onUnits = this.onUnits;
    // The name's own ink; the muted one is for icons.
    final ink = status == UnitLessonStatus.locked
        ? context.colors.textSecondary
        : tone.ink;
    return ContentWidth(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg,
          AppSpacing.xs,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: PressDown(
          edge: tone.edge,
          radius: AppRadius.xl,
          thickness: _edge,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tone.fill,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      label: _semantics(words),
                      onTap: onPressed,
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onPressed,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            18,
                            10,
                            12,
                            11,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'home_isle_line'.tr(
                                        namedArgs: {
                                          'unit': 'home_unit_number'.tr(
                                            args: ['${unit.number}'],
                                          ),
                                          'line': words,
                                        },
                                      ),
                                      style: texts.caption.copyWith(color: ink),
                                    ),
                                    Text(
                                      contentText(unit.title),
                                      style: texts.title.copyWith(color: ink),
                                    ),
                                  ],
                                ),
                              ),
                              if (onUnits == null) ...[
                                const SizedBox(width: AppSpacing.sm),
                                AppIconView(
                                  switch (status) {
                                    UnitLessonStatus.done => AppIcon.check,
                                    UnitLessonStatus.locked => AppIcon.lock,
                                    _ => AppIcon.book,
                                  },
                                  color: ink,
                                  size: _icon,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (onUnits != null) ...[
                    SizedBox(
                      width: 1.5,
                      height: _divider,
                      child: ColoredBox(color: ink.withValues(alpha: .35)),
                    ),
                    Semantics(
                      container: true,
                      button: true,
                      label: 'home_units_open'.tr(),
                      onTap: onUnits,
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onUnits,
                        child: SizedBox(
                          width: 58,
                          height: double.infinity,
                          child: Center(
                            child: AppIconView(
                              AppIcon.scriptPage,
                              color: ink,
                              size: _icon,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Behind the learner: a soft green, so the bar in hand stays the one
  /// strong block.
  static PathTone _done(BuildContext context) {
    final success = context.colors.success;
    return (
      fill: success.surface,
      ink: success.text,
      edge: Color.lerp(success.surface, success.fill, .3)!,
    );
  }

  int get _before => unit.lockedBy?.number ?? unit.number - 1;

  String _line() {
    final pages = unit.bookPages;
    return switch (unit.status) {
      UnitLessonStatus.done => 'home_units_done'.tr(),
      UnitLessonStatus.locked => 'home_opens_after_unit'.tr(args: ['$_before']),
      UnitLessonStatus.open when pages != null => 'home_pages'.tr(
        namedArgs: {'from': '${pages.from}', 'to': '${pages.to}'},
      ),
      UnitLessonStatus.open => 'unit_status_open'.tr(),
      UnitLessonStatus.current => 'unit_progress'.plural(
        unit.lessons.length,
        namedArgs: {'done': '${unit.doneCount}'},
      ),
    };
  }

  String _semantics(String line) {
    final names = {'number': '${unit.number}', 'name': contentText(unit.title)};
    final pages = unit.bookPages;
    return switch (unit.status) {
      UnitLessonStatus.done => 'home_isle_done_semantics'.tr(namedArgs: names),
      UnitLessonStatus.locked => 'home_isle_locked_semantics'.tr(
        namedArgs: {...names, 'before': '$_before'},
      ),
      UnitLessonStatus.open when pages != null => 'home_isle_open_semantics'.tr(
        namedArgs: {...names, 'from': '${pages.from}', 'to': '${pages.to}'},
      ),
      _ => 'home_banner_semantics'.tr(namedArgs: {...names, 'progress': line}),
    };
  }
}
