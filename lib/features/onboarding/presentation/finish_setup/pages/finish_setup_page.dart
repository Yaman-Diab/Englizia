import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/widgets/app_state_view.dart';
import 'package:englizia/core/l10n/failure_l10n.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:englizia/features/onboarding/presentation/finish_setup/cubit/finish_setup_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Between onboarding's last step and "preparing", for an account already
/// signed in: it waits while the answers go, and offers to try again when
/// they don't (ADR 23).
// ASSUMPTION(design): no design shows this moment; it is the app's own
// loading and failed states (STATUS D-136).
class FinishSetupPage extends StatelessWidget {
  const FinishSetupPage({required this.path, required this.onDone, super.key});

  final OnboardingPath path;

  /// The account has its answers.
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => PopScope(
    // The answers are on their way: there is no step to go back to.
    canPop: false,
    child: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpacing.xl),
          child: BlocConsumer<FinishSetupCubit, FinishSetupState>(
            listenWhen: (before, now) =>
                before.load != now.load && now.load == LoadStatus.ready,
            listener: (_, _) => onDone(),
            builder: (context, state) => switch (state.load) {
              LoadStatus.failure => AppStateView.error(
                message: state.failure.messageOrUnknown,
                onRetry: () => context.read<FinishSetupCubit>().send(path),
              ),
              _ => const AppStateView.loading(),
            },
          ),
        ),
      ),
    ),
  );
}
