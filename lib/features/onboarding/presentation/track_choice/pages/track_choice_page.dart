import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/track_choice/cubit/track_choice_cubit.dart';
import 'package:englizia/features/onboarding/presentation/track_choice/cubit/track_choice_state.dart';
import 'package:englizia/features/onboarding/presentation/widgets/loaded_answers.dart';
import 'package:englizia/features/onboarding/presentation/widgets/onboarding_option.dart';
import 'package:englizia/features/onboarding/presentation/widgets/onboarding_question_scaffold.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Onboarding "which track?" (FR-A2-03): only when the control panel
/// suggests several published tracks for the audience just chosen. The
/// tracks, their names and descriptions come from the server.
///
/// ASSUMPTION(design): no screen draws this step; it is the other
/// onboarding questions' own scaffold and answer cards (docs/STATUS.md
/// D-034).
class TrackChoicePage extends StatelessWidget {
  const TrackChoicePage({
    required this.path,
    required this.onContinue,
    required this.onBack,
    super.key,
  });

  /// The branch the learner is on, for the progress bar.
  final OnboardingPath path;
  final ValueChanged<LearningTrack> onContinue;
  final VoidCallback onBack;

  static const _tones = [TileTone.blue, TileTone.green, TileTone.amber];

  @override
  Widget build(BuildContext context) {
    final position = onboardingPosition(OnboardingStep.track, path: path);
    final languageCode = context.locale.languageCode;
    return BlocBuilder<TrackChoiceCubit, TrackChoiceState>(
      builder: (context, state) {
        final cubit = context.read<TrackChoiceCubit>();
        return OnboardingQuestionScaffold(
          question: 'onboarding_track_question'.tr(),
          expression: MascotExpression.curious,
          step: position.current,
          totalSteps: position.total,
          continueLabel: 'common_continue'.tr(),
          onContinue: state.canContinue
              ? () => onContinue(state.selected!)
              : null,
          onBack: onBack,
          options: loadedAnswers(
            status: state.status,
            failure: state.failure,
            onRetry: cubit.load,
            ready: () => [
              for (final (index, track) in state.tracks.indexed)
                OnboardingOption(
                  icon: AppIcon.route,
                  iconTone: _tones[index % _tones.length],
                  title: track.title.of(languageCode),
                  description: switch (track.description.of(languageCode)) {
                    '' => null,
                    final text => text,
                  },
                  selected: state.selected == track,
                  onTap: () => cubit.select(track),
                ),
            ],
          ),
        );
      },
    );
  }
}
