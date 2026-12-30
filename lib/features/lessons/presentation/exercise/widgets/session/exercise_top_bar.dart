import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/pulse.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/cheering_progress_bar.dart';
import 'package:flutter/material.dart';

/// Leaving, the lesson's progress, and the hint. With no hint the button is
/// gone but keeps its space, so the bar doesn't change width.
class ExerciseTopBar extends StatelessWidget {
  const ExerciseTopBar({
    required this.position,
    required this.total,
    required this.hasHint,
    required this.hintOpen,
    required this.hintUsed,
    required this.onExit,
    required this.onHint,
    this.cheerRun,
    this.checked = false,
    this.last = false,
    this.note,
    this.hintCalls = false,
    super.key,
  });

  final int position;
  final int total;
  final bool hasHint;
  final bool hintOpen;
  final bool hintUsed;
  final VoidCallback onExit;
  final VoidCallback onHint;

  /// How many are right in a row once there are enough to say so: the bar
  /// lights up, with the guide on it.
  final int? cheerRun;

  /// The question on the screen has its verdict.
  final bool checked;

  /// No question comes after this one.
  final bool last;

  /// What the guide says under the bar, where the question has no scene.
  final String? note;

  /// The hint has just been offered: its button beats once.
  final bool hintCalls;

  static const _call = .35;

  static const _endInset = 20.0;
  static const _hintCircle = 44.0;
  static const _hintIcon = 22.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: context.contentPadding(
        const EdgeInsetsDirectional.only(start: AppSpacing.md, end: _endInset),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onExit,
            tooltip: 'lesson_exit'.tr(),
            color: colors.textSecondary,
            icon: const Icon(Icons.close_rounded),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: CheeringProgressBar(
              position: position,
              total: total,
              run: cheerRun,
              checked: checked,
              last: last,
              note: note,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Visibility(
            visible: hasHint,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: IconButton(
              onPressed: hasHint ? onHint : null,
              tooltip: hintOpen
                  ? 'lesson_hint_hide'.tr()
                  : 'lesson_hint_show'.tr(),
              style: IconButton.styleFrom(
                padding: EdgeInsetsDirectional.zero,
                fixedSize: const Size.square(AppSizes.minTapTarget),
              ),
              icon: Pulse(
                trigger: hintCalls,
                growth: hintCalls ? _call : 0,
                child: AnimatedContainer(
                  duration: AppMotion.resolve(context, AppMotion.quick),
                  width: _hintCircle,
                  height: _hintCircle,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: hintUsed ? colors.info.surface : colors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: hintUsed ? colors.info.fill : colors.edge,
                      width: AppSizes.outline,
                    ),
                  ),
                  child: AppIconView(
                    AppIcon.lightbulb,
                    size: _hintIcon,
                    color: colors.info.fill,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
