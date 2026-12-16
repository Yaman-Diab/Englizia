import 'dart:async';

import 'package:englizia/core/config/app_config.dart';
import 'package:englizia/core/progress/completed_lessons.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/domain/repositories/concept_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_repository.dart';
import 'package:englizia/features/practice/data/datasources/practice_remote_data_source.dart';
import 'package:englizia/features/practice/data/repositories/practice_repository_impl.dart';
import 'package:englizia/features/practice/domain/repositories/practice_repository.dart';
import 'package:englizia/features/practice/presentation/kids/cubit/kid_words_cubit.dart';
import 'package:englizia/features/practice/presentation/practice/cubit/practice_cubit.dart';
import 'package:englizia/features/practice/presentation/review/cubit/review_cubit.dart';
import 'package:englizia/features/practice/presentation/words/cubit/my_words_cubit.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';

void registerPracticeDependencies(GetIt sl) {
  sl
    ..registerLazySingleton<PracticeRemoteDataSource>(
      () => AppConfig.isMock
          ? PracticeFakeDataSource(rootBundle, kids: AppConfig.isKidsMock)
          : PracticeRemoteDataSourceImpl(sl()),
    )
    ..registerLazySingleton<PracticeRepository>(
      () => PracticeRepositoryImpl(sl(), sl()),
    )
    ..registerFactory(
      () => PracticeCubit(
        sl(),
        // The server's word bank doesn't count concepts; the mock's does.
        conceptsDue: AppConfig.isMock ? null : () => _conceptsDue(sl()),
      ),
    )
    ..registerFactory(() => ReviewCubit(sl(), sl(), sounds: sl()))
    ..registerFactory(
      () => MyWordsCubit(
        sl(),
        sl(),
        sendFirst: () async => sl<LessonRepository>().sendSaved(),
      ),
    )
    ..registerFactory(() => KidWordsCubit(sl(), sl()));
  sl<CompletedLessons>().stream.listen(
    (_) => unawaited(sl<PracticeRepository>().lessonsCompleted()),
  );
}

/// Today's concepts, while the bank shows any: a track with the bank's
/// screens off has its concepts silent, so a learner who has none to see
/// gets no row.
Future<int?> _conceptsDue(ConceptRepository concepts) async =>
    switch (await concepts.getBank()) {
      Ok(:final value)
          when value.due.isNotEmpty ||
              value.later.isNotEmpty ||
              value.mastered.isNotEmpty =>
        value.due.length,
      _ => null,
    };
