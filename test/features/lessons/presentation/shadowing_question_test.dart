import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/lessons/domain/services/exercise_evaluator.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/shadowing_question_body.dart';
import 'package:englizia/features/lessons/presentation/shadowing/cubit/shadowing_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

/// The server's `shadowing` question, from what the dev server answered to
/// the app's 0.4.0 (2026-11-29): «تحدّث مثل سارة», three of a reader's
/// sentences.

Map<String, Object?> _spoken({int? speech = 70}) => {
  ...asJsonMap(
    ApiClient.unwrap(
      jsonDecode(
        File(
          'test/fixtures/api/app_lesson_spoken_templates.json',
        ).readAsStringSync(),
      ),
    ),
  ),
  ServerLessonExtras.speechPercent: ?speech,
};

ShadowingExercise _question() => LessonModel(
  _spoken(),
).toEntity('seed').exercises.whereType<ShadowingExercise>().single;

/// The first [counts] words of each sentence heard, as the dev server was
/// sent them.
ShadowingDraft _heard(ShadowingExercise question, List<int> counts) =>
    ShadowingDraft([
      for (final (i, sentence) in question.sentences.indexed)
        [for (var w = 0; w < sentence.words.length; w++) w < counts[i]],
    ]);

void main() {
  setUpAll(initLocalizationForTests);

  group('read from the server', () {
    test('its sentences are a reader’s, each a stretch of one sound', () {
      final question = _question();

      expect(question.sentences.map((s) => s.id), ['s1', 's3', 's5']);
      expect(question.passPercent, 70);
      expect(question.isSpeech, isTrue);
      expect(question.content.audioUrl, startsWith('https://'));
      expect(question.content.shadowingMode, ShadowingMode.together);
      expect(
        question.content.sourceLessonId,
        '01a2160b-d9a5-7a4c-a3a5-47829fa48bc0',
        reason: 'the reader they are from',
      );
      final first = question.sentences.first;
      expect(first.english, 'Sara wakes up early every morning.');
      expect(first.arabic, 'تستيقظ سارة باكرًا كل صباح.');
      expect(first.shadowing, isTrue);
      expect(first.start, const Duration(milliseconds: 300));
      expect(first.end, const Duration(milliseconds: 3650));
      expect(question.sentences.map((s) => s.words.length), [6, 7, 7]);
    });

    test('the lesson has all four of its questions', () {
      final exercises = LessonModel(_spoken()).toEntity('seed').exercises;

      expect(exercises.map((e) => e.runtimeType), [
        MultipleChoiceExercise,
        ShadowingExercise,
        RepeatSentenceExercise,
        RepeatSentenceExercise,
      ]);
    });

    test('sentences of two sounds can’t be run, and it is left out', () {
      final json = _spoken();
      for (final question in json.readList('questions')!) {
        if (asJsonMap(question)['template'] != 'shadowing') continue;
        final sentences = asJsonMap(
          asJsonMap(question)['body'],
        ).readList('sentences')!;
        // Another lesson's sound, as the grammar lesson's own example is.
        asJsonMap(sentences.last)['audioMediaId'] =
            '01a22203-fb98-7257-8276-8d014111691c';
      }

      final exercises = LessonModel(json).toEntity('seed').exercises;

      expect(exercises.whereType<ShadowingExercise>(), isEmpty);
    });
  });

  group('its answer', () {
    test('is right by the share of all its words heard, as the server '
        'found', () {
      final question = _question();

      // 17 of 20 at 70%: what the dev server was sent, and took as right.
      expect(evaluate(question, _heard(question, [6, 4, 7])).correct, isTrue);
      // 13 of 20 is short of it.
      expect(evaluate(question, _heard(question, [6, 4, 3])).correct, isFalse);
    });

    test('goes as a list of places for each sentence, or as skipped', () {
      final question = _question();
      final own = [
        for (final one in LessonModel(_spoken()).own.readList('exercises')!)
          if (asJsonMap(one)['id'] == question.id) asJsonMap(one),
      ].single;

      expect(serverAnswerOf(own, _heard(question, [6, 4, 7])), {
        'heard': [
          [0, 1, 2, 3, 4, 5],
          [0, 1, 2, 3],
          [0, 1, 2, 3, 4, 5, 6],
        ],
      });
      expect(serverAnswerOf(own, const SkippedDraft()), {'skipped': true});
    });
  });

  group('on the shadowing screens', () {
    late FakeVideoEngine engine;

    ShadowingCubit cubit(ShadowingExercise question) {
      engine = FakeVideoEngine();
      final subject = ShadowingCubit(
        FakeLessonRepository(exercises: const []),
        engine,
        lessonId: 'les',
        content: question.content,
      );
      addTearDown(subject.close);
      return subject;
    }

    test('its own sentences are practised, with no lesson asked for, in '
        'the way it starts with', () async {
      final question = _question();
      final subject = cubit(question);

      await subject.start();

      expect(subject.state.content, question.content);
      expect(subject.state.order, [0, 1, 2]);
      expect(subject.state.mode, ShadowingMode.together);
      expect(subject.state.sentence?.id, 's1');
    });

    test('its tries go with its answer, not as practices, and the first '
        'is set against what was kept of the reader’s sentence', () async {
      final question = _question();
      final lessons = FakeLessonRepository(exercises: const [])
        ..kept = {
          question.content.sourceLessonId!: const [
            ShadowingBest(
              lessonId: 'reader',
              sentenceId: 's1',
              wordCount: 6,
              best: 6,
              last: 2,
            ),
          ],
        };
      final subject = ShadowingCubit(
        lessons,
        FakeVideoEngine(),
        lessonId: 'les',
        content: question.content,
      );
      addTearDown(subject.close);
      await subject.start();
      await Future<void>.delayed(Duration.zero);

      subject
        ..heard('Sara wakes up', length: const Duration(seconds: 1))
        ..next();

      expect(subject.state.earlier, {'s1': 2});
      expect(lessons.shadowingScores, isEmpty);
    });

    test('each sentence’s best try is its answer; one never tried has '
        'none', () async {
      final question = _question();
      final subject = cubit(question);
      await subject.start();

      subject
        ..heard('Sara wakes up early', length: const Duration(seconds: 2))
        ..retry()
        ..heard('Sara', length: const Duration(seconds: 1))
        ..next()
        ..heard('Then she', length: const Duration(seconds: 1));

      expect(subject.bests, [
        [true, true, true, true, false, false],
        [true, true, false, false, false, false, false],
        List.filled(7, false),
      ]);
    });
  });

  group('in the lesson’s questions', () {
    const question = ShadowingExercise(
      id: 'sh',
      instruction: 'i',
      passPercent: 70,
      content: ReaderContent(
        duration: Duration(seconds: 2),
        audioUrl: 'https://example.com/lesson.mp3',
        sentences: [
          ReaderSentence(
            id: 's1',
            shadowing: true,
            words: [
              ReaderWord(
                id: 'w0',
                text: 'Hello',
                start: Duration.zero,
                end: Duration(seconds: 1),
              ),
              ReaderWord(
                id: 'w1',
                text: 'there.',
                start: Duration(seconds: 1),
                end: Duration(seconds: 2),
              ),
            ],
          ),
        ],
      ),
    );

    ExerciseCubit session(FakeLessonRepository lessons) {
      final subject = ExerciseCubit(
        lessons,
        FakeClipPlayer(),
        FakeConnectivityService(),
        FakeSoundPlayer(),
        lessonId: 'les',
      );
      addTearDown(subject.close);
      return subject;
    }

    test('coming back with its tries answers it, right or not, and moves '
        'on', () async {
      final lessons = FakeLessonRepository(exercises: const [question]);
      final subject = session(lessons);
      await subject.start();
      const draft = ShadowingDraft([
        [true, false],
      ]);

      await subject.answerShadowing(draft);

      expect(lessons.attempts.single.draft, draft);
      expect(subject.state.done, {'sh'});
      expect(subject.state.right, isEmpty, reason: '1 of 2 is under 70%');
      expect(subject.state.finished, isTrue);
    });

    test('«لا أستطيع التحدث الآن» tells the server it was skipped', () async {
      final lessons = FakeLessonRepository(exercises: const [question]);
      final subject = session(lessons);
      await subject.start();

      await subject.skipSpeech();

      expect(lessons.attempts.single.draft, const SkippedDraft());
      expect(subject.state.uncounted, {'sh'});
      expect(subject.state.finished, isTrue);
    });

    testLayouts('its step says how many sentences, and opens them', (
      tester,
      layout,
    ) async {
      var started = 0;
      var skipped = 0;
      await tester.pumpLocalized(
        Scaffold(
          body: ShadowingQuestionBody(
            exercise: question,
            onStart: () => started++,
            onSkipSpeech: () => skipped++,
          ),
        ),
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      await tester.pump();

      expect(find.text('lesson_shadow_q_count'.plural(1)), findsOneWidget);
      await tester.tap(find.text('lesson_shadow_q_start'.tr()));
      await tester.tap(find.text('lesson_mic_cant'.tr()));

      expect(started, 1);
      expect(skipped, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
