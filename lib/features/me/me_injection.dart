import 'dart:convert';

import 'package:englizia/core/config/app_config.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/device_platform.dart';
import 'package:englizia/features/me/data/datasources/profile_remote_data_source.dart';
import 'package:englizia/features/me/data/repositories/child_repository_impl.dart';
import 'package:englizia/features/me/data/repositories/profile_repository_impl.dart';
import 'package:englizia/features/me/domain/entities/child_details.dart';
import 'package:englizia/features/me/domain/repositories/child_repository.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/me/presentation/child/cubit/child_details_cubit.dart';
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
    ..registerLazySingleton<ChildRepository>(
      () => AppConfig.isMock
          ? ChildMemoryRepository(
              // The mock's child is the kids' profile's learner.
              load: () async {
                final profile = asJsonMap(
                  jsonDecode(
                    await rootBundle.loadString(
                      'assets/mock/me/profile_kids.json',
                    ),
                  ),
                ).readMap('data');
                return ChildDetails(
                  trackId: 'trk_kids',
                  name: profile?.readString('name') ?? '',
                  age: 7,
                );
              },
            )
          : ChildRepositoryImpl(sl()),
    )
    ..registerFactory(() => ChildDetailsCubit(sl()))
    ..registerFactory(() => PreferencesCubit(sl(), sl(), sl(), sl()))
    ..registerFactory(
      () => DeleteAccountCubit(
        sl(),
        sl(),
        isGuest: () => sl<AppSessionController>().status == SessionStatus.guest,
      )..readDays(),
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
