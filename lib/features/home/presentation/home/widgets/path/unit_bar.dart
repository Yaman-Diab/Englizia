import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter/material.dart';

/// What a unit says of itself, and what a screen reader hears.
extension _UnitWords on HomeUnit {
  int get _before => lockedBy?.number ?? number - 1;

  String get line {
    final pages = bookPages;
    return switch (status) {
      UnitLessonStatus.done => 'home_units_done'.tr(),
      UnitLessonStatus.locked => 'home_opens_after_unit'.tr(args: ['$_before']),
      UnitLessonStatus.open when pages != null => 'home_pages'.tr(
        namedArgs: {'from': '${pages.from}', 'to': '${pages.to}'},
      ),
      UnitLessonStatus.open => 'unit_status_open'.tr(),
      UnitLessonStatus.current => 'unit_progress'.plural(
        lessons.length,
        namedArgs: {'done': '$doneCount'},
      ),
    };
  }

  String get numberedLine => 'home_isle_line'.tr(
    namedArgs: {
      'unit': 'home_unit_number'.tr(args: ['$number']),
      'line': line,
    },
  );

  String get semantics {
    final names = {'number': '$number', 'name': contentText(title)};
    final pages = bookPages;
    return switch (status) {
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

/// The unit being learned, in home's blue head: its name (it opens the unit),
/// the level's units at the end, and a piece of line for each lesson.
class UnitHead extends StatelessWidget {
  const UnitHead({
    required this.unit,
    required this.onPressed,
    required this.onUnits,
    super.key,
  });

  final HomeUnit unit;
  final VoidCallback onPressed;
  final VoidCallback onUnits;

  static const _piece = 8.0;
  static const _todo = .28;

  /// More lessons than this and the pieces would be crumbs.
  static const _mostPieces = 16;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final ink = context.colors.onPrimaryStrong;
    final lessons = unit.lessons.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                label: unit.semantics,
                onTap: onPressed,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onPressed,
                  child: PressScale(
                    scale: AppMotion.scaleSmall,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppSizes.minTapTarget,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            unit.numberedLine,
                            style: texts.caption.copyWith(color: ink),
                          ),
                          Text(
                            contentText(unit.title),
                            style: texts.title.copyWith(
                              color: ink,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Semantics(
              container: true,
              button: true,
              label: 'home_units_open'.tr(),
              onTap: onUnits,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onUnits,
                child: PressScale(
                  child: HeroIconBox(
                    child: AppIconView(AppIcon.list, color: ink, size: 26),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (lessons > 0 && lessons <= _mostPieces) ...[
          const SizedBox(height: AppSpacing.sm),
          ExcludeSemantics(
            child: Row(
              spacing: lessons > 8 ? 3 : 6,
              children: [
                for (final lesson in unit.lessons)
                  Expanded(
                    child: AnimatedContainer(
                      duration: AppMotion.resolve(context, AppMotion.slow),
                      height: _piece,
                      decoration: BoxDecoration(
                        color: ink.withValues(
                          alpha: lesson.base.done ? 1 : _todo,
                        ),
                        borderRadius: BorderRadius.circular(_piece / 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// A unit's sign on the level's path: its number and name, a check once it is
/// done and a lock while it waits. It opens the unit, or a locked one's
/// preview.
class UnitSign extends StatelessWidget {
  const UnitSign({required this.unit, required this.onPressed, super.key});

  final HomeUnit unit;
  final VoidCallback onPressed;

  static const _room = 104.0;
  static const _widest = 320.0;
  static const _mark = 36.0;

  /// The room the path keeps for it, two lines of a name and larger text
  /// included.
  static double roomOf(BuildContext context) =>
      math.max(_room, MediaQuery.textScalerOf(context).scale(_room));

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final (tone, icon) = switch (unit.status) {
      UnitLessonStatus.done => (colors.success, AppIcon.check),
      UnitLessonStatus.locked => (null, AppIcon.lock),
      _ => (colors.primary, AppIcon.openBook),
    };
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.lg),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _widest),
        child: Semantics(
          container: true,
          button: true,
          label: unit.semantics,
          onTap: onPressed,
          excludeSemantics: true,
          child: RaisedCard(
            onTap: onPressed,
            radius: AppRadius.lg,
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: _mark,
                  height: _mark,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tone?.surface ?? colors.soft,
                    shape: BoxShape.circle,
                  ),
                  child: AppIconView(
                    icon,
                    color: tone?.text ?? colors.textSecondary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        unit.numberedLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texts.caption.copyWith(
                          color: colors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      Text(
                        contentText(unit.title),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: texts.bodyStrong.copyWith(
                          color: colors.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
