import 'package:englizia/core/config/app_config.dart';
import 'package:englizia/core/config/system_config.dart';
import 'package:englizia/core/media/kept_media.dart';
import 'package:englizia/core/media/media_vault.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/server_clock.dart';
import 'package:englizia/core/progress/learner_day.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/video/silent_audio_engine.dart';
import 'package:englizia/core/video/video_engine.dart';
import 'package:englizia/core/video/video_player_engine.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/repositories/home_repository.dart';
import 'package:englizia/features/home/domain/services/home_rules.dart';
import 'package:englizia/features/lessons/data/answers_sync.dart';
import 'package:englizia/features/lessons/data/content_reports.dart';
import 'package:englizia/features/lessons/data/datasources/concept_remote_data_source.dart';
import 'package:englizia/features/lessons/data/datasources/content_report_remote_data_source.dart';
import 'package:englizia/features/lessons/data/datasources/explain_remote_data_source.dart';
import 'package:englizia/features/lessons/data/datasources/learning_time_remote_data_source.dart';
import 'package:englizia/features/lessons/data/datasources/lesson_remote_data_source.dart';
import 'package:englizia/features/lessons/data/datasources/level_maps.dart';
import 'package:englizia/features/lessons/data/datasources/teacher_question_remote_data_source.dart';
import 'package:englizia/features/lessons/data/datasources/unit_remote_data_source.dart';
import 'package:englizia/features/lessons/data/datasources/unit_test_remote_data_source.dart';
import 'package:englizia/features/lessons/data/explain_subjects.dart';
import 'package:englizia/features/lessons/data/repositories/concept_repository_impl.dart';
import 'package:englizia/features/lessons/data/repositories/explain_repository_impl.dart';
import 'package:englizia/features/lessons/data/repositories/learning_time_repository_impl.dart';
import 'package:englizia/features/lessons/data/repositories/lesson_preview_repository_impl.dart';
import 'package:englizia/features/lessons/data/repositories/lesson_repository_impl.dart';
import 'package:englizia/features/lessons/data/repositories/previewing_lesson_repository.dart';
import 'package:englizia/features/lessons/data/repositories/teacher_question_repository_impl.dart';
import 'package:englizia/features/lessons/data/repositories/unit_repository_impl.dart';
import 'package:englizia/features/lessons/data/repositories/unit_test_repository_impl.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/lessons/domain/repositories/concept_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/explain_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/learning_time_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/teacher_question_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/unit_repository.dart';
import 'package:englizia/features/lessons/domain/repositories/unit_test_repository.dart';
import 'package:englizia/features/lessons/presentation/complete/cubit/lesson_complete_cubit.dart';
import 'package:englizia/features/lessons/presentation/concepts/cubit/concept_session_cubit.dart';
import 'package:englizia/features/lessons/presentation/concepts/cubit/concepts_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/explain/cubit/explain_cubit.dart';
import 'package:englizia/features/lessons/presentation/grammar/cubit/grammar_lesson_cubit.dart';
import 'package:englizia/features/lessons/presentation/grammar/cubit/teacher_questions_cubit.dart';
import 'package:englizia/features/lessons/presentation/kids/cubit/kid_lesson_cubit.dart';
import 'package:englizia/features/lessons/presentation/preview/cubit/lesson_preview_cubit.dart';
import 'package:englizia/features/lessons/presentation/questions/cubit/my_questions_cubit.dart';
import 'package:englizia/features/lessons/presentation/reader/cubit/interactive_text_cubit.dart';
import 'package:englizia/features/lessons/presentation/reader/cubit/interactive_video_cubit.dart';
import 'package:englizia/features/lessons/presentation/shadowing/cubit/shadowing_cubit.dart';
import 'package:englizia/features/lessons/presentation/unit/cubit/unit_cubit.dart';
import 'package:englizia/features/lessons/presentation/unit_test/cubit/unit_test_cubit.dart';
import 'package:englizia/features/lessons/presentation/vocabulary/cubit/vocab_lesson_cubit.dart';
import 'package:englizia/features/me/domain/repositories/profile_repository.dart';
import 'package:englizia/features/practice/domain/repositories/practice_repository.dart';
import 'package:englizia/features/talk/domain/repositories/talk_repository.dart';
import 'package:englizia/features/tracks/domain/entities/learning_track.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';

/// Repeating up to A1, together from A2 (S §9); at a level with no name of
/// the kind, a grade's, repeating.
ShadowingMode shadowingAt(HomeCefr? level) => switch (level) {
  null || HomeCefr.preA1 || HomeCefr.a1 => ShadowingMode.repeat,
  _ => ShadowingMode.together,
};

void registerLessonDependencies(GetIt sl) {
  // The server explains to full accounts alone, and nothing in a kids' track.
  bool mayExplain() {
    final session = sl<AppSessionController>();
    return session.status == SessionStatus.member &&
        !session.isTrial &&
        sl<ProfileRepository>().keptProfile?.active?.audience !=
            TrackAudience.child;
  }

  sl
    ..registerLazySingleton<LessonRemoteDataSource>(
      () => AppConfig.isMock
          ? LessonFakeDataSource(rootBundle)
          : LessonRemoteDataSourceImpl(sl(), config: sl()),
    )
    ..registerLazySingleton(
      () => ContentReports(
        AppConfig.isMock
            ? const ContentReportFakeDataSource()
            : ContentReportRemoteDataSourceImpl(sl()),
        sl(),
        isTrial: () => sl<AppSessionController>().isTrial,
        perDay: () => sl<SystemConfig>().known?.readInt('contentReportsPerDay'),
      ),
    )
    ..registerLazySingleton<LessonPreviewRepository>(
      () => LessonPreviewRepositoryImpl(sl(), settings: sl()),
    )
    // The lesson of a preview open now opens from it, and nothing of it is
    // kept or sent.
    ..registerLazySingleton<LessonRepository>(
      () => PreviewingLessonRepository(
        LessonRepositoryImpl(
          sl(),
          settings: sl(),
          vault: sl(),
          ahead: KeptMedia.ahead,
          // Deleted on the server while its token still works: the same end
          // as a session the server no longer takes.
          onAccountGone: () => sl<AppSessionController>().expire(),
          userId: () => sl<AppSessionController>().userId,
          day: sl(),
          completed: sl(),
          features: sl(),
          reports: sl(),
          explains: mayExplain,
          shadowingMode: () => switch (sl<HomeRepository>().keptHome) {
            null => null,
            final home when home.kids => ShadowingMode.repeat,
            final home => shadowingAt(home.level.cefr),
          },
          sendTime: () async {
            final time = sl<LearningTimeRepository>();
            await time.sendPending();
            return !time.waiting;
          },
        ),
        sl(),
      ),
    )
    ..registerFactoryParam<LessonPreviewCubit, String, void>(
      (externalId, _) => LessonPreviewCubit(
        sl(),
        externalId: externalId,
        signedIn: () => sl<AppSessionController>().hasSession,
      ),
    )
    ..registerLazySingleton(() => LevelMaps(sl()))
    ..registerLazySingleton<UnitRemoteDataSource>(
      () => AppConfig.isMock
          ? UnitFakeDataSource(rootBundle)
          : UnitRemoteDataSourceImpl(
              sl(),
              config: sl(),
              features: sl(),
              maps: sl(),
            ),
    )
    ..registerLazySingleton<UnitRepository>(
      () => UnitRepositoryImpl(sl(), settings: sl()),
    )
    ..registerFactoryParam<UnitCubit, String, void>(
      (unitId, _) => UnitCubit(sl(), sl(), sl(), sl(), unitId: unitId),
    )
    ..registerLazySingleton<TeacherQuestionRemoteDataSource>(
      () => AppConfig.isMock
          ? TeacherQuestionFakeDataSource(rootBundle)
          : TeacherQuestionRemoteDataSourceImpl(sl()),
    )
    ..registerLazySingleton<TeacherQuestionRepository>(
      () => TeacherQuestionRepositoryImpl(sl()),
    )
    ..registerFactory<VideoEngine>(
      () => VideoPlayerEngine(
        sounds: sl(),
        screen: sl(),
        kept: sl<MediaVault>().playable,
      ),
    )
    ..registerFactoryParam<GrammarLessonCubit, String, void>(
      (lessonId, _) => GrammarLessonCubit(sl(), sl(), sl(), lessonId: lessonId),
    )
    ..registerFactoryParam<TeacherQuestionsCubit, String, void>(
      (lessonId, _) => TeacherQuestionsCubit(sl(), lessonId: lessonId),
    )
    ..registerFactory<MyQuestionsCubit>(() => MyQuestionsCubit(sl()))
    ..registerFactoryParam<InteractiveTextCubit, String, void>(
      (lessonId, _) => InteractiveTextCubit(
        sl(),
        // The mock's sound is silent, but its time passes (D-050).
        AppConfig.isMock ? SilentAudioEngine() : sl<VideoEngine>(),
        lessonId: lessonId,
        places: sl(),
      ),
    )
    ..registerFactoryParam<InteractiveVideoCubit, String, void>(
      (lessonId, _) => InteractiveVideoCubit(sl(), sl(), lessonId: lessonId),
    )
    ..registerFactoryParam<KidLessonCubit, String, void>(
      (lessonId, _) => KidLessonCubit(
        sl(),
        sl(),
        sl(),
        // The mock's video is silent, but its time passes (D-050).
        AppConfig.isMock ? SilentAudioEngine() : sl<VideoEngine>(),
        lessonId: lessonId,
        places: sl(),
      ),
    )
    ..registerFactoryParam<VocabLessonCubit, String, void>(
      (lessonId, _) =>
          VocabLessonCubit(sl(), sl(), sl(), screen: sl(), lessonId: lessonId),
    )
    // With a shadowing question's own sentences or the saved ones, or the
    // lesson's.
    ..registerFactoryParam<ShadowingCubit, String, ReaderContent?>(
      (lessonId, content) => ShadowingCubit(
        sl(),
        // The mock's sound is silent, but its time passes (D-050).
        AppConfig.isMock ? SilentAudioEngine() : sl<VideoEngine>(),
        lessonId: lessonId,
        content: content,
        voice: sl(),
      ),
    )
    ..registerLazySingleton<LearningTimeRepository>(
      () => LearningTimeRepositoryImpl(
        AppConfig.isMock
            ? const LearningTimeFakeDataSource()
            : LearningTimeRemoteDataSourceImpl(sl()),
        sl(),
        now: sl<ServerClock>().now,
      ),
    )
    ..registerLazySingleton<ConceptRemoteDataSource>(
      () => AppConfig.isMock
          ? ConceptFakeDataSource(rootBundle)
          : ConceptRemoteDataSourceImpl(sl(), config: sl()),
    )
    ..registerLazySingleton<ConceptRepository>(
      () => ConceptRepositoryImpl(
        sl(),
        sl(),
        reports: sl(),
        explains: mayExplain,
      ),
    )
    ..registerLazySingleton<ExplainRemoteDataSource>(
      () => AppConfig.isMock
          ? ExplainFakeDataSource(rootBundle)
          : ExplainRemoteDataSourceImpl(sl()),
    )
    ..registerLazySingleton<ExplainRepository>(
      () => ExplainRepositoryImpl(
        sl(),
        requestOf: (request) {
          final Object asked = request.conceptId == null
              ? sl<LessonRepository>()
              : sl<ConceptRepository>();
          return asked is ExplainSubjects
              ? asked.explainRequestOf(request)
              : null;
        },
      ),
    )
    ..registerFactoryParam<ExplainCubit, ExplainRequest, void>(
      (request, _) => ExplainCubit(sl(), sl(), request: request),
    )
    ..registerFactory(() => ConceptsCubit(sl()))
    ..registerFactory(() => ConceptSessionCubit(sl(), sl(), sounds: sl()))
    ..registerLazySingleton<UnitTestRemoteDataSource>(
      () => AppConfig.isMock
          ? UnitTestFakeDataSource(rootBundle)
          : UnitTestRemoteDataSourceImpl(sl()),
    )
    ..registerLazySingleton<UnitTestRepository>(
      () => UnitTestRepositoryImpl(sl(), settings: sl(), clock: sl()),
    )
    ..registerFactoryParam<UnitTestCubit, String, void>(
      (testId, _) => UnitTestCubit(
        sl(),
        sl(),
        sl(),
        testId: testId,
        now: sl<ServerClock>().now,
      ),
    )
    ..registerLazySingleton(
      () => AnswersSync(
        sl(),
        sl(),
        sl(),
        also: [
          () => sl<LearningTimeRepository>().sendPending(),
          () => sl<PracticeRepository>().sendPending(),
          () => sl<ConceptRepository>().sendPending(),
          () => sl<TalkRepository>().sendPending(),
          () => sl<ContentReports>().sendPending(),
        ],
      ),
    )
    ..registerFactoryParam<ExerciseCubit, String, void>(
      (lessonId, _) => ExerciseCubit(
        sl(),
        sl(),
        sl(),
        sl(),
        lessonId: lessonId,
        concepts: sl(),
        // For a lesson that doesn't name its track (the mock's): the track
        // whose map a lesson opens from, the active one.
        trackId: () => sl<ProfileRepository>().keptProfile?.active?.trackId,
      ),
    )
    ..registerFactoryParam<LessonCompleteCubit, LessonSummary, void>(
      (summary, _) => LessonCompleteCubit(
        sl(),
        sl(),
        sl(),
        summary: switch (sl<HomeRepository>().keptHome) {
          // What was done since home was last read is on the phone.
          final home? => summary.withOutline(
            summary.outline.placed(
              HomeRules.placeOf(
                home.withPhone(sl<LessonRepository>().onPhone),
                summary.lessonId,
              ),
            ),
          ),
          null => summary,
        },
      ),
    );
  sl<AppSessionController>()
    ..onLeaving(() => sl<LessonRepository>().sendSaved())
    ..onLeaving(() => sl<LearningTimeRepository>().sendPending())
    ..onLeaving(() => sl<ConceptRepository>().sendPending())
    ..onLeaving(() => sl<PracticeRepository>().sendPending())
    ..onLeaving(() => sl<TalkRepository>().sendPending())
    ..onLeaving(() => sl<ContentReports>().sendPending())
    ..onClearing(() async => sl<ContentReports>().forget())
    // What the repository holds in memory of the account that leaves.
    ..onClearing(() async => sl<LessonRepository>().forgetCompletions())
    // The day and the streak the server said are one account's.
    ..onClearing(() async => sl<LearnerDay>().forget())
    // The day's explanations and their count are one account's.
    ..onClearing(() async => sl<ExplainRepository>().forget())
    // The server deletes a guest's account and its answers as it signs out.
    ..onGuestLeft((userId) => sl<LessonRepository>().forgetAnswers(userId));
}
