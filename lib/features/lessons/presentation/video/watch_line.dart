import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/material.dart';

/// «شاهدت 34%، تحتاج 80% لبدء التمارين» over its bar: how much of a lesson's
/// video was really watched, of what the panel asks for (S §8.1).
class WatchLine extends StatelessWidget {
  const WatchLine({required this.watched, required this.required, super.key});

  final int watched;
  final int required;

  static const _barHeight = 8.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'lesson_gv_watched'.tr(
            namedArgs: {'watched': '$watched', 'required': '$required'},
          ),
          style: context.texts.caption.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(_barHeight / 2),
          child: SizedBox(
            height: _barHeight,
            child: ColoredBox(
              color: context.scheme.outline,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AnimatedFractionallySizedBox(
                  heightFactor: 1,
                  duration: AppMotion.resolve(context, AppMotion.sheetIn),
                  curve: AppMotion.out,
                  widthFactor: (watched / required).clamp(0, 1),
                  child: ColoredBox(color: colors.primary.fill),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
