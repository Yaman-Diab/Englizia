import 'package:englizia/features/celebrations/data/repositories/told_medals_impl.dart';
import 'package:englizia/features/celebrations/domain/repositories/told_medals.dart';
import 'package:englizia/features/celebrations/domain/services/celebrations.dart';
import 'package:get_it/get_it.dart';

void registerCelebrationsDependencies(GetIt sl) {
  sl
    ..registerLazySingleton<ToldMedals>(() => ToldMedalsImpl(sl()))
    ..registerLazySingleton(() => Celebrations(sl(), sl(), sl()));
}
