import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_endpoints.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/lessons/data/content_reports.dart';
import 'package:englizia/features/lessons/data/datasources/lesson_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/data/models/unit_test_model.dart';
import 'package:englizia/features/lessons/data/repositories/lesson_repository_impl.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/explanation.dart';
import 'package:englizia/features/lessons/domain/services/exercise_evaluator.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_content_reports.dart';
import '../../../helpers/fake_http_adapter.dart';
import 'spec_templates.dart';

/// The five templates of the app's 0.5.0 and the assistant's judging of a
/// spoken answer, by the server's document.

Map<String, Object?> _json({bool? grading = true}) => {
  ...specLesson(),
  ServerLessonExtras.typoMinLetters: 5,
  ServerLessonExtras.aiGrading: ?grading,
};

LessonModel _model({bool? grading = true}) =>
    LessonModel(_json(grading: grading));

Map<String, Object?>? _sent(String questionId, ExerciseDraft draft) =>
    syncAttemptToJson(
      ExerciseAttempt(
        lessonId: 'les',
        lessonVersion: 2,
        questionId: questionId,
        draft: draft,
        hinted: false,
      ),
      lesson: _model().own,
      attemptId: 'a',
      runId: 'r',
      at: DateTime.utc(2026, 12, 14),
    );

/// The server: each call kept, and answered by [onSpeak] and [onSync].
class _Server {
  _Server() {
    dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
      ..httpClientAdapter = adapter;
  }

  late final Dio dio;
  late final adapter = FakeHttpAdapter(_answer);
  var offline = false;
  var grading = true;
  var explain = false;
  Map<String, Object?>? run;
  Map<String, Object?> Function(Map<String, Object?> attempt) onSpeak =
      (attempt) => attemptResult(
        attempt['clientAttemptId'],
        xp: 2,
        evaluation: evaluation('graded', note: 'جيد', better: 'I rest.'),
      );
  Map<String, Object?> Function(Map<String, Object?> attempt) onSync =
      (attempt) => attemptResult(attempt['clientAttemptId']);
  List<Map<String, Object?>> graded = const [];
  var serverTime = '2026-12-14T10:00:00.000Z';
  Map<String, Object?> lesson = specLesson();

  List<Map<String, Object?>> calls(String path) => [
    for (final request in adapter.requests)
      if (request.path == path) asJsonMap(request.data),
  ];

  FakeResponse _answer(RequestOptions options) {
    Map<String, Object?> data(Object? body) => {
      'statusCode': 200,
      'message': null,
      'data': body,
      'error': null,
    };
    if (offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return switch (options.path) {
      ApiEndpoints.speakAnswers => FakeResponse(
        200,
        body: syncReply(
          attempts: [onSpeak(asJsonMap(asJsonMap(options.data)['attempt']))],
          serverTime: serverTime,
        ),
      ),
      ApiEndpoints.sync => FakeResponse(
        200,
        body: syncReply(
          attempts: [
            for (final attempt in asJsonMap(options.data).readList('attempts')!)
              onSync(asJsonMap(attempt)),
          ],
          graded: graded,
          serverTime: serverTime,
        ),
      ),
      ApiEndpoints.systemConfig => FakeResponse(
        200,
        body: data({
          'typoMinLetters': 5,
          'aiEnabled': {
            'explain': explain,
            'grading': grading,
            'examples': false,
            'conversation': false,
          },
        }),
      ),
      final path when path.endsWith('/resume') => FakeResponse(
        200,
        body: data({'run': run}),
      ),
      _ => FakeResponse(200, body: data(lesson)),
    };
  }
}

void main() {
  group('a lesson of the new templates', () {
    final exercises = _model().toEntity('seed').exercises;

    test('is read whole, a text’s questions being steps', () {
      expect(exercises.map((e) => e.runtimeType), [
        TranslationExercise,
        ErrorCorrectionExercise,
        DialogueExercise,
        ReadingExercise,
        ReadingExercise,
        SpeakAnswerExercise,
      ]);
    });

    test('a translation takes either answer, and a slip', () {
      final translation = exercises[0] as TranslationExercise;

      expect(translation.arabic, 'أذهب إلى العمل كل يوم.');
      expect(translation.hint, 'ابدأ بالفاعل');
      for (final text in [
        'I go to work every day.',
        'every day I go to work',
        'I go to work evry day.',
      ]) {
        expect(
          evaluate(translation, TextDraft(text)).correct,
          isTrue,
          reason: text,
        );
      }
      expect(evaluate(translation, const TextDraft('I go')).correct, isFalse);
    });

    test('a wrong word and its correction are right together only', () {
      final question = exercises[1] as ErrorCorrectionExercise;

      expect(question.tokens.map((token) => token.text), [
        'She',
        "don't",
        'like',
        'coffee.',
      ]);
      expect(question.corrections.map((chip) => chip.text).toSet(), {
        "isn't",
        "doesn't",
        'not',
      });
      final wrong = question.wrongTokenId;
      expect(
        evaluate(
          question,
          CorrectionDraft(tokenId: wrong, replacement: "doesn't"),
        ).correct,
        isTrue,
      );
      expect(
        evaluate(
          question,
          CorrectionDraft(tokenId: wrong, replacement: 'not'),
        ).correct,
        isFalse,
      );
    });

    test('a conversation has the line to fill, and those already said', () {
      final question = exercises[2] as DialogueExercise;

      expect(question.characterName, 'Lina');
      expect(question.characterAvatar, 'https://m.example/lina.webp');
      expect(question.lines, const [
        DialogueLine.said('Hi Lina!'),
        DialogueLine.character('Are you free on Saturday?'),
        DialogueLine.learner(),
      ]);
      expect(evaluate(question, const ChoiceDraft('a')).correct, isTrue);
    });

    test('a text with no title, each question with its own explanation or '
        'the whole’s', () {
      final steps = exercises.whereType<ReadingExercise>().toList();

      expect(steps.first.passage.title, isNull);
      expect(steps.first.passage.audioUrl, 'https://m.example/sound.mp3');
      expect(steps.map((step) => step.ask), ['When do they leave?', 'Why?']);
      expect(steps.map((step) => step.answerId), ['r1', 'r2']);
      expect(steps.map((step) => step.explanation), [
        'يقول النص: early.',
        'راجع النص',
      ]);
      expect(steps.map((step) => step.id), ['$readingId#0', '$readingId#1']);
    });

    test('a question to answer aloud says whether it may be typed', () {
      final question = exercises.last as SpeakAnswerExercise;

      expect(question.ask, 'What do you do on Fridays?');
      expect(question.audioUrl, 'https://m.example/sound.mp3');
      expect(question.canType, isFalse);
    });

    test('with the assistant’s judging off, the question it judges is left '
        'out, of the count too', () {
      for (final grading in [false, null]) {
        final model = _model(grading: grading);

        expect(
          model.toEntity('seed').exercises.whereType<SpeakAnswerExercise>(),
          isEmpty,
        );
        expect(lessonSteps(model.own).keys, isNot(contains(speakId)));
      }
      expect(lessonSteps(_model().own), {
        translationId: [translationId],
        correctionId: [correctionId],
        dialogueId: [dialogueId],
        readingId: ['$readingId#0', '$readingId#1'],
        speakId: [speakId],
      });
    });
  });

  group('an answer in the server’s terms', () {
    Object? answer(String id, ExerciseDraft draft) =>
        _sent(id, draft)?['answer'];

    test('is each template’s own', () {
      expect(answer(translationId, const TextDraft('I go.')), {
        'text': 'I go.',
      });
      expect(
        answer(
          correctionId,
          const CorrectionDraft(tokenId: 't1', replacement: "doesn't"),
        ),
        {'wordIndex': 1, 'optionId': 'o2'},
      );
      expect(answer(dialogueId, const ChoiceDraft('b')), {'optionId': 'b'});
      expect(answer(readingId, const ReadingDraft(['r1', 'r2'])), {
        'choices': ['r1', 'r2'],
      });
      expect(answer(speakId, const SpokenDraft('I rest', typed: true)), {
        'text': 'I rest',
        'typed': true,
      });
      expect(answer(speakId, const SkippedDraft()), {'skipped': true});
    });

    test('is none for a correction the question doesn’t have, or one choice '
        'of a text', () {
      expect(
        answer(
          correctionId,
          const CorrectionDraft(tokenId: 't9', replacement: 'x'),
        ),
        isNull,
      );
      expect(
        answer(
          correctionId,
          const CorrectionDraft(tokenId: 't1', replacement: 'x'),
        ),
        isNull,
      );
      expect(answer(readingId, const ChoiceDraft('r1')), isNull);
    });

    test('is no longer than the server takes: 300 letters said, 200 '
        'typed elsewhere', () {
      final said = answer(speakId, SpokenDraft('a' * 250))! as Map;
      final tooLong = answer(speakId, SpokenDraft('a' * 350))! as Map;

      expect('${said['text']}', hasLength(250));
      expect('${tooLong['text']}', hasLength(300));
      final typed = answer(translationId, TextDraft('a' * 250))! as Map;
      expect('${typed['text']}', hasLength(200));
    });
  });

  group('in a unit’s test', () {
    final test_ = UnitTestModel({
      'id': 't',
      'versionId': 'tv',
      'versionNo': 1,
      'media': specLesson()['media'],
      'questions': [
        for (final question in specLesson().readList('questions')!)
          if (asJsonMap(question)['template'] != 'speak_answer')
            {...asJsonMap(question)}
              ..remove('answerKey')
              ..remove('hintAr')
              ..remove('explanationAr'),
      ],
    });

    test('they are read with no key, in the order they came', () {
      final questions = test_.toEntity('seed').questions;

      expect(questions, hasLength(5));
      expect(
        (questions[1] as ErrorCorrectionExercise).corrections.map(
          (chip) => chip.text,
        ),
        ["isn't", "doesn't", 'not'],
      );
      expect(
        (questions[4] as ReadingExercise).options.map((option) => option.id),
        ['r1', 'r2'],
      );
    });

    test('a text’s choices go as one answer, and none of it without all', () {
      final answers = <String, ExerciseDraft>{
        translationId: const TextDraft('I go.'),
        '$readingId#0': const ChoiceDraft('r2'),
      };
      List<Object?> sent() =>
          test_.submission(answers, submissionId: 's').readList('answers')!;

      expect(sent(), hasLength(1));

      answers['$readingId#1'] = const ChoiceDraft('r1');
      expect(sent().last, {
        'questionVersionId': readingId,
        'answer': {
          'choices': ['r2', 'r1'],
        },
      });
    });
  });

  group('a spoken answer’s result', () {
    Evaluation read(Map<String, Object?> json) =>
        SyncResultModel.fromJson(json).spoken;

    test('as the dev server judged three answers', () {
      Evaluation judged(String name) => SyncReplyModel.fromJson(
        asJsonMap(ApiClient.unwrap(apiFixture(name))),
      ).results.single.spoken;

      // On the subject: answered, with its note and no better form.
      expect(
        judged('app_speak_answer_right'),
        const SpokenAnswered(
          note: 'إجابة ممتازة؛ استخدمت الماضي البسيط بشكل صحيح.',
        ),
      );
      // Off it: not answered, with the note. Its better form isn't shown.
      expect(judged('app_speak_answer_off_topic'), isA<SpokenOffTopic>());
      expect(
        (judged('app_speak_answer_concepts') as SpokenOffTopic).note,
        startsWith('لم تذكر أين كنت أمس'),
      );
    });

    test('is what it means to the learner', () {
      expect(
        read(
          attemptResult(
            'a',
            evaluation: evaluation('graded', note: 'n', better: 'b'),
          ),
        ),
        const SpokenAnswered(note: 'n', better: 'b'),
      );
      expect(
        read(
          attemptResult(
            'a',
            correct: false,
            evaluation: evaluation('graded', note: 'n'),
          ),
        ),
        const SpokenOffTopic(note: 'n'),
      );
      expect(
        read(
          attemptResult(
            'a',
            correct: null,
            evaluation: evaluation('ungradable', reason: 'daily_limit'),
          ),
        ),
        const ReviewQuotaOut(),
      );
      expect(
        read(
          attemptResult(
            'a',
            correct: null,
            evaluation: evaluation('ungradable', reason: 'not_allowed'),
          ),
        ),
        const ReviewUnavailable(),
      );
      expect(
        read(attemptResult('a', status: 'pending_ai', correct: null)),
        const ReviewLater(),
      );
      expect(
        read(
          attemptResult(
            'a',
            status: 'rejected',
            correct: null,
            error: 'attempt.not_speak_answer',
          ),
        ),
        const ReviewUnavailable(),
      );
    });
  });

  group('against the server', () {
    late _Server server;
    late SettingsStorageService settings;
    late LessonRepositoryImpl repository;
    late FakeReportsRemote reports;
    late List<AttemptVerdict> verdicts;

    /// The app opened: what the panel sets is asked for again.
    void run() {
      repository = LessonRepositoryImpl(
        LessonRemoteDataSourceImpl(ApiClient(server.dio)),
        settings: settings,
        reports: ContentReports(reports, settings),
      );
      addTearDown(repository.dispose);
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = SettingsStorageService(await SharedPreferences.getInstance());
      server = _Server();
      reports = FakeReportsRemote();
      run();
      verdicts = [];
      final heard = repository.verdicts.listen(verdicts.add);
      addTearDown(heard.cancel);
    });

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 20));

    List<Object?> waiting() =>
        jsonDecode(settings.answerQueue ?? '[]') as List<Object?>;

    ExerciseAttempt attempt(
      String questionId,
      ExerciseDraft draft, {
      bool hinted = false,
    }) => ExerciseAttempt(
      lessonId: 'les',
      lessonVersion: 2,
      questionId: questionId,
      draft: draft,
      hinted: hinted,
    );

    const said = SpokenDraft('I rest');

    Future<Lesson> open() async =>
        (await repository.getLesson('les') as Ok<Lesson>).value;

    test(
      '«اشرح لي» is on where the panel has it and the account may',
      () async {
        expect((await open()).explainEnabled, isFalse);

        server.explain = true;
        run();
        expect((await open()).explainEnabled, isTrue);

        final guest = LessonRepositoryImpl(
          LessonRemoteDataSourceImpl(ApiClient(server.dio)),
          settings: settings,
          explains: () => false,
        );
        addTearDown(guest.dispose);
        expect(
          (await guest.getLesson('les') as Ok<Lesson>).value.explainEnabled,
          isFalse,
        );
      },
    );

    test('an explanation is asked with the lesson’s version and the answer '
        'in the server’s terms', () async {
      await open();
      Map<String, Object?>? asked(String questionId, ExerciseDraft draft) =>
          repository.explainRequestOf(
            ExplainRequest(
              questionId: questionId,
              draft: draft,
              lessonId: 'les',
            ),
          );

      expect(asked(translationId, const TextDraft('I go')), {
        'questionVersionId': translationId,
        'lessonVersionId': specLesson()['versionId'],
        'answer': {'text': 'I go'},
      });
      // A text's answers go together, so one alone says nothing.
      expect(asked('$readingId#0', const ChoiceDraft('r1')), isNull);
      expect(
        repository.explainRequestOf(
          const ExplainRequest(
            questionId: translationId,
            draft: TextDraft('I go'),
            lessonId: 'another',
          ),
        ),
        isNull,
      );
    });

    test('a text is explained whole, under its last question, by all its '
        'choices', () async {
      await open();
      Map<String, Object?>? asked(String stepId) => repository.explainRequestOf(
        ExplainRequest(
          questionId: stepId,
          draft: const ChoiceDraft('r1'),
          lessonId: 'les',
        ),
      );
      await repository.saveAttempt(
        attempt('$readingId#0', const ChoiceDraft('r2')),
      );
      expect(asked('$readingId#0'), isNull, reason: 'the text isn’t whole');

      await repository.saveAttempt(
        attempt('$readingId#1', const ChoiceDraft('r1')),
      );
      expect(asked('$readingId#1'), {
        'questionVersionId': readingId,
        'lessonVersionId': specLesson()['versionId'],
        'answer': {
          'choices': ['r2', 'r1'],
        },
      });
    });

    test('the speaking templates and a text’s questions but its last can’t '
        'be explained', () async {
      final exercises = (await open()).exercises;

      expect(
        [
          for (final exercise in exercises)
            if (!exercise.explainable) exercise.runtimeType,
        ],
        [ReadingExercise, SpeakAnswerExercise],
      );
    });

    test('the judging is on only where the server has it', () async {
      expect(
        (await open()).exercises.whereType<SpeakAnswerExercise>(),
        hasLength(1),
      );
      server.grading = false;
      run();
      expect(
        (await open()).exercises.whereType<SpeakAnswerExercise>(),
        isEmpty,
      );
    });

    test('a text goes once, as one answer, once each question has its '
        'choice', () async {
      await open();
      await repository.saveAttempt(
        attempt('$readingId#0', const ChoiceDraft('r2'), hinted: true),
      );
      await settle();
      expect(server.calls(ApiEndpoints.sync), isEmpty);
      expect(waiting(), isEmpty);

      await repository.saveAttempt(
        attempt('$readingId#1', const ChoiceDraft('r2')),
      );
      await settle();

      final sent = asJsonMap(
        server.calls(ApiEndpoints.sync).single.readList('attempts')!.single,
      );
      expect(sent['questionVersionId'], readingId);
      expect(sent['answer'], {
        'choices': ['r2', 'r2'],
      });
      expect(sent['hintsUsed'], 1, reason: 'one of them had its hint opened');
    });

    test('a text left half way keeps its choices for the app’s next '
        'opening', () async {
      await open();
      await repository.saveAttempt(
        attempt('$readingId#0', const ChoiceDraft('r1')),
      );
      final again = LessonRepositoryImpl(
        LessonRemoteDataSourceImpl(ApiClient(server.dio)),
        settings: settings,
      );
      addTearDown(again.dispose);
      await again.getLesson('les');
      await again.saveAttempt(attempt('$readingId#1', const ChoiceDraft('r2')));
      await settle();

      expect(
        asJsonMap(
          server.calls(ApiEndpoints.sync).single.readList('attempts')!.single,
        )['answer'],
        {
          'choices': ['r1', 'r2'],
        },
      );
    });

    ExerciseReport report(int step, ProblemReason reason) => ExerciseReport(
      lessonId: 'les',
      lessonVersion: 2,
      questionId: '$readingId#$step',
      reason: reason,
      draft: const ChoiceDraft('r1'),
    );

    test('a report on a text’s question waits for its whole answer, through '
        'a restart too', () async {
      await open();
      await repository.saveAttempt(
        attempt('$readingId#0', const ChoiceDraft('r1')),
      );
      await repository.saveReport(report(0, ProblemReason.alsoRight));
      await settle();
      expect(reports.sent, isEmpty);

      final again = LessonRepositoryImpl(
        LessonRemoteDataSourceImpl(ApiClient(server.dio)),
        settings: settings,
        reports: ContentReports(reports, settings),
      );
      addTearDown(again.dispose);
      await again.getLesson('les');
      await again.saveAttempt(attempt('$readingId#1', const ChoiceDraft('r2')));
      await settle();

      expect(reports.sent.single, {
        'clientReportId': isNotEmpty,
        'reason': 'answer_also_correct',
        'questionVersionId': readingId,
        'lessonVersionId': specLesson()['versionId'],
        'answer': {
          'choices': ['r1', 'r2'],
        },
      });
    });

    test('a report on a text’s last question goes at once', () async {
      await open();
      await repository.saveAttempt(
        attempt('$readingId#0', const ChoiceDraft('r1')),
      );
      await repository.saveAttempt(
        attempt('$readingId#1', const ChoiceDraft('r2')),
      );
      await repository.saveReport(report(1, ProblemReason.question));
      await settle();

      expect(reports.sent.single['answer'], {
        'choices': ['r1', 'r2'],
      });
    });

    test('a lesson started over asks for the text’s choices anew', () async {
      await open();
      await repository.saveAttempt(
        attempt('$readingId#0', const ChoiceDraft('r1')),
      );
      await repository.clearProgress('les');
      await repository.saveAttempt(
        attempt('$readingId#1', const ChoiceDraft('r2')),
      );
      await settle();

      expect(server.calls(ApiEndpoints.sync), isEmpty);
    });

    test('a run begun on another phone carries on after the whole text '
        'answered there', () async {
      server.run = {
        'runId': 'other',
        'lessonVersionId': specLesson()['versionId'],
        'answeredQuestionVersionIds': [translationId, readingId],
      };
      await open();

      expect(repository.progress('les').done, {
        translationId,
        '$readingId#0',
        '$readingId#1',
      });
      final resume = repository.onPhone('les').resume!;
      expect(resume.question, 4);
      expect(resume.share, 3 / 6, reason: 'of the steps the learner sees');
    });

    test(
      'a spoken answer is judged by its own call, with its points',
      () async {
        await open();

        final result = await repository.reviewSpoken(attempt(speakId, said));

        expect(
          (result as Ok<Evaluation>).value,
          const SpokenAnswered(note: 'جيد', better: 'I rest.'),
        );
        final sent = asJsonMap(
          server.calls(ApiEndpoints.speakAnswers).single['attempt'],
        );
        expect(sent['questionVersionId'], speakId);
        expect(sent['answer'], {'text': 'I rest', 'typed': false});
        expect(sent['runId'], isNotNull);
        expect(waiting(), isEmpty);
        expect(server.calls(ApiEndpoints.sync), isEmpty);
        final kept = LessonStoreModel.fromJson(
          asJsonMap(jsonDecode(settings.lessonProgress!)),
        );
        expect(kept.points['les']!['xp'], 2);
      },
    );

    test('not reached, it goes with the others under its one id', () async {
      await open();
      server.offline = true;

      expect(
        await repository.reviewSpoken(attempt(speakId, said)),
        isA<Err<Evaluation>>(),
      );
      final tried = asJsonMap(
        server.calls(ApiEndpoints.speakAnswers).single['attempt'],
      );
      expect(waiting(), hasLength(1));

      // The learner went on: it is done, and waits for its judging.
      await repository.saveProgress(
        'les',
        const ExerciseProgress(done: {speakId}, pending: {speakId}),
      );
      server
        ..offline = false
        ..onSync = (attempt) => attemptResult(
          attempt['clientAttemptId'],
          evaluation: evaluation('graded', note: 'جيد'),
        );
      await repository.sendSaved();

      final sent = asJsonMap(
        server.calls(ApiEndpoints.sync).first.readList('attempts')!.single,
      );
      expect(sent['clientAttemptId'], tried['clientAttemptId']);
      expect(waiting(), isEmpty);
      expect(repository.progress('les').right, {speakId});
      expect(repository.progress('les').pending, isEmpty);
      expect(verdicts.single.byAssistant, isTrue);
    });

    group('put off by the server', () {
      late String id;

      setUp(() async {
        await open();
        server.onSpeak = (attempt) => attemptResult(
          attempt['clientAttemptId'],
          status: 'pending_ai',
          correct: null,
          evaluation: evaluation('pending'),
        );
        final result = await repository.reviewSpoken(attempt(speakId, said));
        expect((result as Ok<Evaluation>).value, const ReviewLater());
        id =
            asJsonMap(
                  server.calls(ApiEndpoints.speakAnswers).single['attempt'],
                )['clientAttemptId']!
                as String;
        await repository.saveProgress(
          'les',
          const ExerciseProgress(done: {speakId}, pending: {speakId}),
        );
      });

      Map<String, Object?> graded(
        bool? correct,
        Map<String, Object?> evaluation,
      ) => {
        'clientAttemptId': id,
        'attemptId': '00000000-0000-7000-8000-0000000000bb',
        'isCorrect': correct,
        'evaluation': evaluation,
      };

      test('it is asked after with no answer to send, from the time the '
          'server gave', () async {
        expect(waiting(), isEmpty, reason: 'the server has it');

        server.serverTime = '2026-12-14T11:00:00.000Z';
        await repository.sendSaved();
        await repository.sendSaved();

        final asked = server.calls(ApiEndpoints.sync);
        expect(asked.map((call) => call['attempts']), everyElement(isEmpty));
        expect(asked.map((call) => call['lastSyncAt']), [
          '2026-12-14T10:00:00.000Z',
          '2026-12-14T11:00:00.000Z',
        ]);
      });

      test('its judging comes later, and nothing more is asked', () async {
        server.graded = [graded(true, evaluation('graded', note: 'جيد'))];
        await repository.sendSaved();

        expect(repository.progress('les').right, {speakId});
        expect(repository.progress('les').pending, isEmpty);
        expect(verdicts.single.correct, isTrue);

        await repository.sendSaved();
        expect(server.calls(ApiEndpoints.sync), hasLength(1));
      });

      test('never judged, it counts neither way', () async {
        server.graded = [
          graded(null, evaluation('ungradable', reason: 'expired')),
        ];
        await repository.sendSaved();

        final progress = repository.progress('les');
        expect(progress.uncounted, {speakId});
        expect(progress.pending, isEmpty);
        expect(progress.right, isEmpty);
      });
    });

    test('with none put off, the sync names no time', () async {
      await open();
      await repository.saveAttempt(attempt(dialogueId, const ChoiceDraft('a')));
      await settle();

      expect(
        server.calls(ApiEndpoints.sync).single.containsKey('lastSyncAt'),
        isFalse,
      );
    });

    group('a lesson of the dev server’s, with the judging off', () {
      // `demo-gen-a2-u01-l04`: a choice, two spoken answers, an order.
      final real = asJsonMap(apiFixture('app_lesson_speak_answer')['data']);
      final questions = [
        for (final question in real.readList('questions')!) asJsonMap(question),
      ];
      String idOf(String template) => questions
          .firstWhere((question) => question['template'] == template)
          .readString('versionId')!;
      final spoken = [
        for (final question in questions)
          if (question['template'] == 'speak_answer') question['versionId'],
      ];

      setUp(() {
        server
          ..lesson = real
          ..grading = false;
      });

      List<Map<String, Object?>> sent() => [
        for (final call in server.calls(ApiEndpoints.sync))
          for (final attempt in call.readList('attempts')!) asJsonMap(attempt),
      ];

      test('the spoken questions aren’t shown, and go as skipped with the '
          'run’s first answer, once: the server completes a lesson when every '
          'question of it is answered (tried on the dev server)', () async {
        expect((await open()).exercises, hasLength(2));

        await repository.saveAttempt(
          attempt(idOf('multiple_choice'), const ChoiceDraft('a')),
        );
        await settle();
        await repository.saveAttempt(
          attempt(
            idOf('word_order'),
            const SequenceDraft([
              WordChip(id: 'c0', text: 'We'),
              WordChip(id: 'c1', text: 'watched'),
              WordChip(id: 'c2', text: 'a'),
              WordChip(id: 'c3', text: 'film'),
              WordChip(id: 'c4', text: 'last'),
              WordChip(id: 'c5', text: 'night'),
            ], needed: 6),
          ),
        );
        await settle();

        final all = sent();
        final skipped = [
          for (final attempt in all)
            if (asJsonMap(attempt['answer'])['skipped'] == true) attempt,
        ];
        expect(skipped.map((a) => a['questionVersionId']), spoken);
        expect(all.map((a) => a['runId']).toSet(), hasLength(1));
        expect(all, hasLength(4));
        expect(
          verdicts.where((verdict) => spoken.contains(verdict.questionId)),
          isEmpty,
          reason: 'what the learner didn’t see has no marking to show',
        );
      });

      test('a sentence to say that can’t be read goes as skipped too, and a '
          'template this version doesn’t know doesn’t, as the server refuses '
          'its skip', () async {
        server.lesson = {
          ...real,
          'questions': [
            ...questions,
            {...questions.first, 'versionId': 'new', 'template': 'x'},
            {
              ...questions.first,
              'versionId': 'broken',
              'template': 'repeat_sentence',
              'body': null,
            },
          ],
        };
        expect((await open()).exercises, hasLength(2));

        await repository.saveAttempt(
          attempt(idOf('multiple_choice'), const ChoiceDraft('a')),
        );
        await settle();

        expect(
          [
            for (final attempt in sent())
              if (asJsonMap(attempt['answer'])['skipped'] == true)
                attempt['questionVersionId'],
          ],
          [...spoken, 'broken'],
        );
      });

      test('with the judging on they are shown, and none goes skipped by '
          'itself', () async {
        server.grading = true;
        expect((await open()).exercises, hasLength(4));

        await repository.saveAttempt(
          attempt(idOf('multiple_choice'), const ChoiceDraft('a')),
        );
        await settle();

        expect(sent(), hasLength(1));
      });
    });

    group('a matching of the dev server’s', () {
      // A kids' story's: cat, dog and bird to their pictures, the key 0, 1, 2.
      final real = asJsonMap(apiFixture('app_lesson_kids_grammar')['data']);
      final matchingId = [
        for (final question in real.readList('questions')!)
          if (asJsonMap(question)['template'] == 'matching')
            asJsonMap(question).readString('versionId'),
      ].single!;
      const all = {'cat', 'dog', 'bird'};

      setUp(() => server.lesson = real);

      List<Map<String, Object?>> sent() => [
        for (final attempt
            in server.calls(ApiEndpoints.sync).single.readList('attempts')!)
          asJsonMap(attempt),
      ];

      test('with a mistake goes as the first try, then as the key a moment '
          'after in the same run, which earns a right answer’s after a '
          'mistake (the backend, 2026-12-15)', () async {
        server.onSync = (attempt) => attemptResult(
          attempt['clientAttemptId'],
          correct:
              asJsonMap(attempt['answer'])['pairs'].toString() == '[0, 1, 2]',
          xp: asJsonMap(attempt['answer'])['pairs'].toString() == '[0, 1, 2]'
              ? 1
              : 0,
        );
        await open();
        await repository.saveAttempt(
          attempt(
            matchingId,
            const PairsDraft(
              total: 3,
              matched: all,
              mistakes: {'cat'},
              wrong: {'cat': 'dog'},
            ),
          ),
        );
        await settle();

        final [first, key] = sent();
        expect(asJsonMap(first['answer'])['pairs'], [1, 0, 2]);
        expect(asJsonMap(key['answer'])['pairs'], [0, 1, 2]);
        expect(key['questionVersionId'], matchingId);
        expect(key['runId'], first['runId']);
        expect(key['clientAttemptId'], isNot(first['clientAttemptId']));
        expect(
          DateTime.parse(
            key['clientCreatedAt']! as String,
          ).isAfter(DateTime.parse(first['clientCreatedAt']! as String)),
          isTrue,
          reason: 'at the same moment the server would count the key first',
        );
        expect(
          verdicts.map((verdict) => verdict.correct),
          [isFalse],
          reason: 'the key’s marking would make the first try right',
        );
      });

      test('with none goes once, as the key', () async {
        await open();
        await repository.saveAttempt(
          attempt(matchingId, const PairsDraft(total: 3, matched: all)),
        );
        await settle();

        expect(sent().map((a) => asJsonMap(a['answer'])['pairs']), [
          [0, 1, 2],
        ]);
      });
    });

    test('skipped, it goes as skipped', () async {
      await open();
      await repository.saveAttempt(attempt(speakId, const SkippedDraft()));
      await settle();

      expect(
        asJsonMap(
          server.calls(ApiEndpoints.sync).single.readList('attempts')!.single,
        )['answer'],
        {'skipped': true},
      );
    });
  });
}
