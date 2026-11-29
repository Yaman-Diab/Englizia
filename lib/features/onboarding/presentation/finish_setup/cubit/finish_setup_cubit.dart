import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/account/domain/repositories/account_repository.dart';
import 'package:englizia/features/onboarding/domain/entities/onboarding_steps.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class FinishSetupState extends Equatable {
  const FinishSetupState({this.load = LoadStatus.loading, this.failure});

  /// `ready` once the account has its answers.
  final LoadStatus load;
  final Failure? failure;

  @override
  List<Object?> get props => [load, failure];
}

/// The end of onboarding for an account already signed in, which has joined
/// no track (one made by signing in, with no answers): its answers go to it
/// here, where a learner with no account goes on to "save progress"
/// (ADR 23).
class FinishSetupCubit extends Cubit<FinishSetupState> {
  FinishSetupCubit(this._accounts) : super(const FinishSetupState());

  final AccountRepository _accounts;

  /// Gives the account [path]'s answers; again after a failure.
  Future<void> send(OnboardingPath path) async {
    emit(const FinishSetupState());
    final result = await _accounts.giveOnboardingAnswers(path);
    if (isClosed) return;
    emit(switch (result) {
      Ok() => const FinishSetupState(load: LoadStatus.ready),
      Err(:final failure) => FinishSetupState(
        load: LoadStatus.failure,
        failure: failure,
      ),
    });
  }
}
