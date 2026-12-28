import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/home/presentation/home/cubit/home_cubit.dart';
import 'package:englizia/features/home/presentation/home/widgets/header/day_header.dart';
import 'package:englizia/features/home/presentation/home/widgets/home_texts.dart';
import 'package:flutter/material.dart';

/// What today says over the path, on the days it has something to say: the
/// first day and a return after a while greet, an evening with the streak
/// still open warns. Any other day, nothing.
class DayStatusLine extends StatelessWidget {
  const DayStatusLine({required this.state, required this.home, super.key});

  final HomeState state;
  final HomeSnapshot home;

  static bool shows(HomeState state) =>
      state.atRisk ||
      state.greeting == HomeGreeting.firstDay ||
      state.greeting == HomeGreeting.back;

  @override
  Widget build(BuildContext context) {
    final status = state.status;
    if (state.atRisk) {
      return RiskLine(
        text: riskText(status.minutesLeft, home.streak?.current ?? 0),
      );
    }
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          greetingText(state.greeting, home.learner.firstName),
          style: texts.bodyStrong,
        ),
        Text(
          statusText(status),
          style: texts.caption.copyWith(color: context.colors.textSecondary),
        ),
      ],
    );
  }
}

/// «راجع اليوم» in one line over the path: what is due, and about how long.
/// The whole line is the button.
class ReviewLine extends StatelessWidget {
  const ReviewLine({required this.review, required this.onPressed, super.key});

  final HomeReview review;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final line = reviewLine(review);
    return Semantics(
      container: true,
      button: true,
      label: 'home_review_semantics'.tr(args: [line]),
      onTap: onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: PressScale(
          scale: AppMotion.scaleSmall,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
            child: Row(
              children: [
                AppIconView(
                  AppIcon.reviewCycle,
                  color: colors.info.text,
                  size: 22,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'home_review_title'.tr(),
                        style: texts.captionStrong.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        line,
                        style: texts.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'home_review_action'.tr(),
                  style: texts.button.copyWith(color: colors.primary.text),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
