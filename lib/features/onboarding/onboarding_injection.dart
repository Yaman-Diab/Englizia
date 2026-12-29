import 'package:englizia/features/onboarding/presentation/audience/cubit/audience_cubit.dart';
import 'package:englizia/features/onboarding/presentation/challenge/cubit/challenge_cubit.dart';
import 'package:englizia/features/onboarding/presentation/child_profile/cubit/child_profile_cubit.dart';
import 'package:englizia/features/onboarding/presentation/finish_setup/cubit/finish_setup_cubit.dart';
import 'package:englizia/features/onboarding/presentation/goal/cubit/goal_cubit.dart';
import 'package:englizia/features/onboarding/presentation/grade/cubit/grade_cubit.dart';
import 'package:englizia/features/onboarding/presentation/join_track/cubit/join_track_cubit.dart';
import 'package:englizia/features/onboarding/presentation/kid_welcome/cubit/kid_welcome_cubit.dart';
import 'package:englizia/features/onboarding/presentation/level/cubit/level_cubit.dart';
import 'package:englizia/features/onboarding/presentation/preparing/cubit/preparing_cubit.dart';
import 'package:englizia/features/onboarding/presentation/reason/cubit/reason_cubit.dart';
import 'package:englizia/features/onboarding/presentation/reminder/cubit/reminder_cubit.dart';
import 'package:englizia/features/onboarding/presentation/save_progress/cubit/save_progress_cubit.dart';
import 'package:englizia/features/onboarding/presentation/track_choice/cubit/track_choice_cubit.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:get_it/get_it.dart';

void registerOnboardingDependencies(GetIt sl) {
  sl
    ..registerFactory(() => AudienceCubit(sl()))
    ..registerFactoryParam<TrackChoiceCubit, TrackAudience, String?>(
      (audience, chosen) =>
          TrackChoiceCubit(sl(), audience: audience, chosen: chosen),
    )
    ..registerFactoryParam<GradeCubit, String?, void>(
      (trackId, _) => GradeCubit(sl(), trackId: trackId),
    )
    ..registerFactory(ChildProfileCubit.new)
    ..registerFactory(ReasonCubit.new)
    ..registerFactory(() => LevelCubit(sl(), sl(), sl()))
    ..registerFactory(() => GoalCubit(sl()))
    ..registerFactory(() => ChallengeCubit(sl()))
    ..registerFactory(() => ReminderCubit(sl()))
    ..registerFactory(() => SaveProgressCubit(sl(), sl(), sl()))
    ..registerFactory(() => FinishSetupCubit(sl()))
    ..registerFactory(() => JoinTrackCubit(sl(), sl()))
    ..registerFactory(() => PreparingCubit(sl(), sl(), sl(), sl()))
    ..registerFactory(() => KidWelcomeCubit(sl(), sl(), sl()));
}
