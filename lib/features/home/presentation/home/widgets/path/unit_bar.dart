import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          unit.numberedLine,
                          style: texts.caption.copyWith(color: ink),
                        ),
                        Text(
                          contentText(unit.title),
                          style: texts.title.copyWith(color: ink, height: 1.4),
                        ),
                      ],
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

/// A unit that isn't the one being learned, on its own land: one done with a
/// check, one to come with a lock. The card opens the unit; with [scene] it
/// carries a picture, faded while the unit is locked.
class UnitBar extends StatelessWidget {
  const UnitBar({
    required this.unit,
    required this.onPressed,
    this.scene = false,
    super.key,
  });

  final HomeUnit unit;
  final VoidCallback onPressed;
  final bool scene;

  static const _scenes = [
    Drawing.stripMarket,
    Drawing.stripStreet,
    Drawing.stripCafe,
    Drawing.stripBox,
  ];
  static const _sceneFade = .8;
  static const _mark = 44.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final locked = unit.status == UnitLessonStatus.locked;
    final (tone, icon) = switch (unit.status) {
      UnitLessonStatus.done => (colors.success, AppIcon.check),
      UnitLessonStatus.locked => (null, AppIcon.lock),
      _ => (colors.primary, AppIcon.openBook),
    };
    return ContentWidth(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Semantics(
          container: true,
          button: true,
          label: unit.semantics,
          onTap: onPressed,
          excludeSemantics: true,
          child: RaisedCard(
            onTap: onPressed,
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (scene)
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadius.xl - AppSizes.outline),
                    ),
                    child: Opacity(
                      opacity: locked ? _sceneFade : 1,
                      child: AspectRatio(
                        aspectRatio: _scenes.first.ratio,
                        child: DrawingView(
                          _scenes[unit.number % _scenes.length],
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm + AppSpacing.xxs,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              unit.numberedLine,
                              style: texts.caption.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                            Text(contentText(unit.title), style: texts.title),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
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
                          size: 23,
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
