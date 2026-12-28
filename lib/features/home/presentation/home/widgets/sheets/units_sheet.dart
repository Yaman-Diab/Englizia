import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/presentation/home/widgets/home_texts.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/island_banner.dart';
import 'package:englizia/features/home/presentation/home/widgets/sheets/home_sheet.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter/material.dart';

/// Every unit of the level, with where each stands; the index of the one
/// pressed, or null when dismissed.
// ASSUMPTION(design): in no design; after the owner's reference.
Future<int?> showUnitsSheet(
  BuildContext context, {
  required HomeSnapshot home,
}) => showHomeSheet<int>(context, builder: (_) => _UnitsSheet(home: home));

class _UnitsSheet extends StatelessWidget {
  const _UnitsSheet({required this.home});

  final HomeSnapshot home;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'home_units_title'.tr(args: [levelTitle(home)]),
            style: texts.title,
          ),
        ),
        Text(
          'home_units_count'.plural(
            home.units.length,
            namedArgs: {'done': '${home.unitsDone}'},
          ),
          style: texts.caption.copyWith(color: context.colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final (i, unit) in home.units.indexed)
          _UnitRow(unit: unit, onTap: () => Navigator.of(context).pop(i)),
      ],
    );
  }
}

class _UnitRow extends StatelessWidget {
  const _UnitRow({required this.unit, required this.onTap});

  final HomeUnit unit;
  final VoidCallback onTap;

  static const _medal = 48.0;
  static const _lockedSaturation = .6;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final here = unit.status == UnitLessonStatus.current;
    final locked = unit.status == UnitLessonStatus.locked;
    final pages = unit.bookPages;
    final number = 'home_unit_number'.tr(args: ['${unit.number}']);
    final line = switch (unit.status) {
      UnitLessonStatus.locked => 'home_opens_after_unit'.tr(
        args: ['${unit.lockedBy?.number ?? unit.number - 1}'],
      ),
      UnitLessonStatus.done => 'home_units_done'.tr(),
      UnitLessonStatus.open when pages != null => 'home_pages'.tr(
        namedArgs: {'from': '${pages.from}', 'to': '${pages.to}'},
      ),
      UnitLessonStatus.current ||
      UnitLessonStatus.open => 'unit_progress'.plural(
        unit.lessons.length,
        namedArgs: {'done': '${unit.doneCount}'},
      ),
    };
    return Material(
      color: here ? colors.primary.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  UnitMedal(
                    url: unit.coverUrl,
                    size: _medal,
                    saturation: locked ? _lockedSaturation : 1,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          contentText(unit.title),
                          style: texts.bodyStrong,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'home_isle_line'.tr(
                            namedArgs: {'unit': number, 'line': line},
                          ),
                          style: texts.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  switch (unit.status) {
                    UnitLessonStatus.current => Text(
                      'home_units_here'.tr(),
                      style: texts.captionStrong.copyWith(
                        color: colors.primary.text,
                      ),
                    ),
                    UnitLessonStatus.done => ExcludeSemantics(
                      child: AppIconView(
                        AppIcon.checkCircle,
                        color: colors.success.fill,
                      ),
                    ),
                    UnitLessonStatus.locked => ExcludeSemantics(
                      child: AppIconView(
                        AppIcon.lock,
                        size: AppSizes.iconSm + AppSpacing.xxs,
                        color: colors.textSecondary,
                      ),
                    ),
                    UnitLessonStatus.open => const SizedBox.shrink(),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
