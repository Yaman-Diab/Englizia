import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/fill_column.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/core/design_system/widgets/question_scroll.dart';
import 'package:flutter/material.dart';

/// After the last question, with mistakes in the lesson: go over them now, or
/// leave them to the mistake bank, which the server fills from the answers
/// sent, and see the result.
class MistakesOffer extends StatelessWidget {
  const MistakesOffer({required this.count, super.key});

  final int count;

  static const _icon = 22.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final title = 'lesson_mistakes_title'.tr();
    return QuestionScroll(
      fills: true,
      padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
      child: FillColumn(
        fills: FillPart.over,
        gap: QuestionScene.gap,
        maxFill: QuestionScene.maxHeight,
        over: QuestionScene(
          face: MascotExpression.encourage,
          child: Column(
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: QuestionScene.sentence(context, title),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'lesson_mistakes_count'.plural(count),
                textAlign: TextAlign.center,
                style: context.texts.body.copyWith(color: colors.textSecondary),
              ),
            ],
          ),
        ),
        under: Container(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colors.info.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: _icon,
                color: colors.info.fill,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'lesson_mistakes_note'.tr(),
                  style: context.texts.caption.copyWith(
                    color: colors.info.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [MistakesOffer]'s two ways on, in «تحقق»'s place.
class MistakesOfferActions extends StatelessWidget {
  const MistakesOfferActions({
    required this.onReview,
    required this.onLater,
    super.key,
  });

  final VoidCallback onReview;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.contentPadding(
      EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.sm + MediaQuery.paddingOf(context).bottom,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(
          label: 'lesson_mistakes_now'.tr(),
          size: AppButtonSize.large,
          onPressed: onReview,
        ),
        const SizedBox(height: AppSpacing.xs),
        AppButton(
          label: 'lesson_mistakes_later'.tr(),
          variant: AppButtonVariant.text,
          onPressed: onLater,
        ),
      ],
    ),
  );
}
