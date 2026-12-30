import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/widgets/day_tile.dart';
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

/// «راجع اليوم»: what is due, and about how long. The whole tile is the
/// button.
class ReviewLine extends StatelessWidget {
  const ReviewLine({required this.review, required this.onPressed, super.key});

  final HomeReview review;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final line = reviewLine(review);
    return DayTile(
      tone: context.colors.success,
      icon: AppIcon.reviewCycle,
      title: 'home_review_title'.tr(),
      detail: line,
      action: 'home_review_action'.tr(),
      semantics: 'home_review_semantics'.tr(args: [line]),
      onPressed: onPressed,
    );
  }
}
