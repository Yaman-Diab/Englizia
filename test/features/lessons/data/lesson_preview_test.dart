import 'package:dio/dio.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/datasources/lesson_remote_data_source.dart';
import 'package:englizia/features/lessons/data/repositories/lesson_preview_repository_impl.dart';
import 'package:englizia/features/lessons/data/repositories/previewing_lesson_repository.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_http_adapter.dart';
import '../../../helpers/fake_lesson_repository.dart';

const _link = 'demo-gen-a1-u03-l02';

/// The preview's answer as the document has it (built on a real lesson).
Map<String, Object?> _previewData() =>
    asJsonMap(ApiClient.unwrap(apiFixture('app_preview_lesson')));

void main() {
  late SettingsStorageService settings;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStorageService(await SharedPreferences.getInstance());
  });

  /// The repository over the server's own data source, answering [answer]
  /// to the preview and `system/config`'s numbers to the rest.
  (LessonPreviewRepositoryImpl, List<String>) server(
    FakeResponse Function(RequestOptions options) answer,
  ) {
    final asked = <String>[];
    final adapter = FakeHttpAdapter((options) {
      asked.add(options.path);
      if (options.path == ApiEndpoints.systemConfig) {
        return const FakeResponse(
          200,
          body: {
            'statusCode': 200,
            'data': {
              'typoMinLetters': 5,
              'aiEnabled': {'explain': true, 'grading': true},
            },
          },
        );
      }
      return answer(options);
    });
    final remote = LessonRemoteDataSourceImpl(
      ApiClient(
        Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = adapter,
      ),
    );
    return (LessonPreviewRepositoryImpl(remote, settings: settings), asked);
  }

  group('a lesson’s preview from the server', () {
    test('is asked for by the panel’s id, and read as the lesson’s own '
        'shape', () async {
      final (subject, asked) = server(
        (_) => FakeResponse(200, body: apiFixture('app_preview_lesson')),
      );
      final opened = await subject.open(_link);

      final preview = (opened as Ok<LessonPreview>).value;
      expect(asked, contains('/api/v1/app/preview/lessons/$_link'));
      expect(preview.lesson.id, _previewData()['id']);
      expect(preview.kind, LessonKind.grammarVideo);
      expect(preview.lesson.grammar, isNotNull);
      // Its spoken answers show as `system/config` lets the AI judge them.
      expect(asked, contains(ApiEndpoints.systemConfig));
      expect(preview.lesson.exercises, hasLength(4));
      expect(preview.savedAt, DateTime.utc(2026, 12, 17, 13, 43).toLocal());
      // By their number in the lesson, whatever order they came in.
      expect(preview.skipped, [3, 5]);
      expect(preview.noneFinished, isFalse);
      // A draft has no version to report or explain against.
      expect(preview.lesson.reports, isFalse);
      expect(preview.lesson.explainEnabled, isFalse);
      expect(subject.current, preview);
    });

    test(
      'one of a kids’ level says so, for the kids’ screens (N-42)',
      () async {
        Future<bool> kids(Object? mode) async {
          final (subject, _) = server(
            (_) => FakeResponse(
              200,
              body: {
                'statusCode': 200,
                'data': {..._previewData(), 'kidsMode': ?mode},
              },
            ),
          );
          return ((await subject.open(_link)) as Ok<LessonPreview>).value.kids;
        }

        expect(await kids(true), isTrue);
        expect(await kids(false), isFalse);
        expect(await kids(null), isFalse);
      },
    );

    test('a lesson never published opens with no version of its own', () async {
      final (subject, _) = server(
        (_) => FakeResponse(
          200,
          body: {
            'statusCode': 200,
            'data': {
              ..._previewData(),
              'versionId': null,
              'versionNo': null,
              'questions': <Object?>[],
            },
          },
        ),
      );
      final preview = ((await subject.open(_link)) as Ok<LessonPreview>).value;

      expect(preview.lesson.version, 0);
      expect(preview.lesson.exercises, isEmpty);
      expect(preview.noneFinished, isTrue);
    });

    test('an account that isn’t the panel’s is refused, as the dev server '
        'refuses a learner', () async {
      final (subject, _) = server(
        (_) =>
            FakeResponse(403, body: apiFixture('app_preview_lesson_forbidden')),
      );

      expect(
        await subject.open(_link),
        isA<Err<LessonPreview>>().having(
          (e) => e.failure,
          'failure',
          isA<ForbiddenFailure>(),
        ),
      );
      expect(subject.current, isNull);
    });

    test('an id of no lesson is not found', () async {
      final (subject, _) = server((_) => const FakeResponse(404, body: {}));

      expect(
        await subject.open('gone'),
        isA<Err<LessonPreview>>().having(
          (e) => e.failure,
          'failure',
          isA<NotFoundFailure>(),
        ),
      );
    });

    test('an id is sent as one part of the path', () {
      expect(
        ApiEndpoints.lessonPreview('a/b c'),
        '/api/v1/app/preview/lessons/a%2Fb%20c',
      );
    });

    test('closing another preview leaves the one open; closing it says '
        'so', () async {
      final (subject, _) = server(
        (_) => FakeResponse(200, body: apiFixture('app_preview_lesson')),
      );
      final changes = <LessonPreview?>[];
      subject.changes.listen(changes.add);
      final first = ((await subject.open(_link)) as Ok<LessonPreview>).value;
      final again = ((await subject.open(_link)) as Ok<LessonPreview>).value;

      subject.close(first.copyWithSkipped(const []));
      expect(subject.current, again);
      subject.close(again);
      await pumpEventQueue();

      expect(subject.current, isNull);
      expect(changes, [first, again, null]);
    });
  });

  group('the mock’s previews', () {
    final mock = LessonFakeDataSource(rootBundle, latency: Duration.zero);

    test('open its lessons with a question left out', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final preview =
          ((await LessonPreviewRepositoryImpl(
                    mock,
                    settings: settings,
                  ).open('les_gv'))
                  as Ok<LessonPreview>)
              .value;

      expect(preview.kind, LessonKind.grammarVideo);
      expect(preview.skipped, [3]);
    });

    test('know no other id', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(
        await LessonPreviewRepositoryImpl(
          mock,
          settings: settings,
        ).open('gen-a2-u03-l04'),
        isA<Err<LessonPreview>>().having(
          (e) => e.failure,
          'failure',
          isA<NotFoundFailure>(),
        ),
      );
    });
  });

  group('a lesson while it is previewed', () {
    late FakeLessonRepository lessons;
    late _Previews previews;
    late PreviewingLessonRepository subject;
    final preview = LessonPreview(
      lesson: Lesson(
        id: 'draft',
        version: 0,
        exercises: sampleChoiceExercises(),
      ),
      kind: LessonKind.other,
      savedAt: DateTime(2026, 12, 17, 16, 43),
    );
    ExerciseAttempt attempt(String lessonId) => ExerciseAttempt(
      lessonId: lessonId,
      lessonVersion: 0,
      questionId: preview.lesson.exercises.first.id,
      draft: const ChoiceDraft('a'),
      hinted: false,
    );
    const summary = LessonSummary(
      lessonId: 'draft',
      lessonVersion: 0,
      rightFirstTime: 3,
      counted: 4,
      pending: 1,
      seconds: 90,
      outline: LessonOutline(),
    );

    setUp(() {
      lessons = FakeLessonRepository();
      previews = _Previews()..current = preview;
      subject = PreviewingLessonRepository(lessons, previews);
    });

    test(
      'opens from the preview, and any other lesson as the learner’s',
      () async {
        expect(await subject.getLesson('draft'), Ok(preview.lesson));
        expect(lessons.fetched, isEmpty);

        await subject.getLesson('mine');
        expect(lessons.fetched, ['mine']);
      },
    );

    test('keeps and sends nothing of its own', () async {
      await subject.saveAttempt(attempt('draft'));
      await subject.saveProgress('draft', const ExerciseProgress(done: {'q'}));
      await subject.clearProgress('draft');
      await subject.saveWatch(
        'draft',
        const WatchState(videoId: 'v', positionSeconds: 30, ranges: [(0, 30)]),
      );
      await subject.sendWatch(
        'draft',
        0,
        const WatchState(videoId: 'v', positionSeconds: 30, ranges: [(0, 30)]),
      );
      await subject.setVocabSaved(
        'draft',
        const VocabWord(id: 'w', word: 'go', arabic: 'يذهب'),
        saved: true,
      );
      await subject.saveShadowingScore(
        const ShadowingScore(
          lessonId: 'draft',
          sentenceId: 's',
          heard: 3,
          total: 4,
        ),
      );
      await subject.sendContentDone('draft', 0);

      expect(lessons.attempts, isEmpty);
      expect(lessons.saved, isEmpty);
      expect(lessons.watches, isEmpty);
      expect(lessons.watchesSent, isEmpty);
      expect(lessons.vocabSent, isEmpty);
      expect(lessons.shadowingScores, isEmpty);
      expect(lessons.contentDone, 0);
      expect(subject.progress('draft'), const ExerciseProgress());
      expect(subject.savedWords('draft'), isEmpty);
      expect(await subject.shadowingBests('draft'), isEmpty);
    });

    test('ends with the run’s counts and no points, as nothing reached the '
        'server', () async {
      expect(
        await subject.completeLesson(summary),
        const Ok(
          LessonResult(rightFirstTime: 3, counted: 4, seconds: 90, pending: 1),
        ),
      );
      expect(lessons.completions, isEmpty);
    });

    test('what the server alone judges isn’t judged', () async {
      expect(
        await subject.reviewSpoken(attempt('draft')),
        const Ok<Evaluation>(ReviewUnavailable()),
      );
      expect(
        await subject.reviewAttempt(attempt('draft'), 'id'),
        isA<Err<bool>>(),
      );
      expect(lessons.spokenReviews, isEmpty);
      expect(lessons.reviews, isEmpty);
    });

    test('offers no explanation', () {
      expect(
        subject.explainRequestOf(
          const ExplainRequest(
            questionId: 'q',
            draft: ChoiceDraft('a'),
            lessonId: 'draft',
          ),
        ),
        isNull,
      );
    });

    test('a write as its screen closes, after the preview has, is dropped '
        'too', () async {
      await subject.getLesson('draft');
      previews.current = null;
      await subject.sendWatch(
        'draft',
        0,
        const WatchState(videoId: 'v', positionSeconds: 30, ranges: [(0, 30)]),
      );
      await subject.saveAttempt(attempt('draft'));

      expect(lessons.watchesSent, isEmpty);
      expect(lessons.attempts, isEmpty);
    });

    test('once closed and opened again, the lesson is the learner’s', () async {
      await subject.getLesson('draft');
      previews.current = null;
      await subject.getLesson('draft');
      await subject.saveAttempt(attempt('draft'));

      expect(lessons.fetched, ['draft']);
      expect(lessons.attempts, hasLength(1));
    });

    test('an account that leaves forgets what it previewed', () async {
      await subject.getLesson('draft');
      previews.current = null;
      subject.forgetCompletions();
      await subject.saveAttempt(attempt('draft'));

      expect(lessons.attempts, hasLength(1));
    });
  });
}

extension on LessonPreview {
  LessonPreview copyWithSkipped(List<int> skipped) => LessonPreview(
    lesson: lesson,
    kind: kind,
    savedAt: savedAt,
    skipped: skipped,
  );
}

class _Previews implements LessonPreviewRepository {
  @override
  LessonPreview? current;

  @override
  Stream<LessonPreview?> get changes => const Stream.empty();

  @override
  Future<Result<LessonPreview>> open(String externalId) =>
      throw UnimplementedError();

  @override
  void close(LessonPreview preview) {}
}
