import 'package:englizia/core/config/app_config.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/device_platform.dart';
import 'package:englizia/features/me/data/datasources/profile_remote_data_source.dart';
import 'package:englizia/features/me/data/repositories/profile_repository_impl.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/me/presentation/me/cubit/me_cubit.dart';
import 'package:englizia/features/me/presentation/owner_proof/cubit/owner_proof_cubit.dart';
import 'package:englizia/features/me/presentation/settings/cubit/delete_account_cubit.dart';
import 'package:englizia/features/me/presentation/settings/cubit/preferences_cubit.dart';
import 'package:englizia/features/me/presentation/sign_in_methods/cubit/sign_in_methods_cubit.dart';
import 'package:englizia/features/notifications/data/services/reminder_scheduler.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';

void registerMeDependencies(GetIt sl) {
  sl
    ..registerLazySingleton<ProfileRemoteDataSource>(
      () => AppConfig.isMock
          ? ProfileFakeDataSource(rootBundle, kids: AppConfig.isKidsMock)
          : ProfileRemoteDataSourceImpl(sl()),
    )
    ..registerLazySingleton<ProfileRepository>(
      () => ProfileRepositoryImpl(
        sl(),
        settings: sl(),
        tokens: sl(),
        devicePlatform: devicePlatform(),
        onPreferencesSaved: (preferences) =>
            sl<ReminderScheduler>().preferencesSaved(preferences),
      ),
    )
    ..registerFactory(() => PreferencesCubit(sl(), sl(), sl(), sl()))
    ..registerFactory(
      () => DeleteAccountCubit(
        sl(),
        isGuest: () => sl<AppSessionController>().status == SessionStatus.guest,
      ),
    )
    ..registerFactory(() => OwnerProofCubit(sl(), sl()))
    ..registerFactory(() => SignInMethodsCubit(sl(), sl(), sl()))
    ..registerFactory(
      () => MeCubit(
        sl(),
        sl(),
        isGuest: () => sl<AppSessionController>().status == SessionStatus.guest,
        isTrial: () => sl<AppSessionController>().isTrial,
        settings: sl(),
      ),
    );
}
