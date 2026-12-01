import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:flutter/material.dart';

/// A shadowing question (the server's `shadowing` template): its sentences are
/// said on the shadowing screens themselves, which this opens; coming back
/// from them answers the question.
// ASSUMPTION(design): the design draws the shadowing screens (7.17 to 7.19)
// and no step before them; this one is the app's own, for a learner who comes
// back from them without finishing.
class ShadowingQuestionBody extends StatelessWidget {
  const ShadowingQuestionBody({
    required this.exercise,
    required this.onStart,
    required this.onSkipSpeech,
    super.key,
  });

  final ShadowingExercise exercise;

  /// Opens the sentences; null where they can't be opened from.
  final VoidCallback? onStart;
  final VoidCallback onSkipSpeech;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'lesson_shadow_q_count'.plural(exercise.sentences.length),
          textAlign: TextAlign.center,
          style: texts.body.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'lesson_shadow_q_start'.tr(),
          icon: Icons.mic_rounded,
          onPressed: onStart,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: 'lesson_mic_cant'.tr(),
          variant: AppButtonVariant.text,
          onPressed: onSkipSpeech,
        ),
      ],
    );
  }
}
