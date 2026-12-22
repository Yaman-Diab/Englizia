import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/join_track/cubit/join_track_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// After the last question of joining another track: it waits while the track
/// is joined, and offers to try again, or to go back, when it isn't.
// ASSUMPTION(design): no design shows this moment; it is the app's own
// loading and failed states (STATUS D-090).
class JoinTrackPage extends StatelessWidget {
  const JoinTrackPage({
    required this.path,
    required this.onJoined,
    required this.onBack,
    super.key,
  });

  final OnboardingPath path;
  final VoidCallback onJoined;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<JoinTrackCubit, JoinTrackState>(
        listenWhen: (before, now) =>
            before.load != now.load && now.load == LoadStatus.ready,
        listener: (_, _) => onJoined(),
        builder: (context, state) {
          final failed = state.load == LoadStatus.failure;
          return PopScope(
            // The answers are on their way until they fail.
            canPop: failed,
            child: Scaffold(
              appBar: failed
                  ? AppBar(leading: BackButton(onPressed: onBack))
                  : null,
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(AppSpacing.xl),
                  child: failed
                      ? AppStateView.error(
                          message: state.failure.messageOrUnknown,
                          onRetry: () =>
                              context.read<JoinTrackCubit>().join(path),
                        )
                      : const AppStateView.loading(),
                ),
              ),
            ),
          );
        },
      );
}
