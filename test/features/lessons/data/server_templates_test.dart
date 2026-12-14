import 'dart:convert';
import 'dart:io';

import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/services/exercise_evaluator.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

/// The templates of the app's 0.4.0, read from what the dev server answered
/// to that version (2026-11-29) and marked as it marked them.

Map<String, Object?> _data(String name) => asJsonMap(
  ApiClient.unwrap(
    jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync()),
  ),
);

/// A lesson with the numbers `system/config` gave beside it.
Map<String, Object?> _json(String name, {int? typo = 5, int? speech = 70}) => {
  ..._data(name),
  ServerLessonExtras.typoMinLetters: ?typo,
  ServerLessonExtras.speechPercent: ?speech,
};

Lesson _lesson(String name, {int? typo = 5, int? speech = 70}) =>
    LessonModel(_json(name, typo: typo, speech: speech)).toEntity('seed');

/// The question as the app keeps it, which an answer is built from.
Map<String, Object?> _own(String name, Exercise exercise) => [
  for (final question
      in LessonModel(_json(name)).own.readList('exercises') ??
          const <Object?>[])
    if (question is Map && question['id'] == exercise.id)
      question.cast<String, Object?>(),
].single;

/// Each of [texts] from the bank, in that order.
SlotsDraft _placed(List<WordChip> bank, List<String> texts) {
  final left = [...bank];
  return SlotsDraft([
    for (final text in texts)
      left.removeAt(left.indexWhere((chip) => chip.text == text)),
  ]);
}

void main() {
  const written = 'app_lesson_written_templates';
  const spelling = 'app_lesson_spelling';
  const spoken = 'app_lesson_spoken_templates';

  group('writing what is heard, a gap typed, sentences in order', () {
    test('each is the app’s own question', () {
      final exercises = _lesson(written).exercises;

      expect(exercises.map((e) => e.runtimeType), [
        MultipleChoiceExercise,
        ListenWriteExercise,
        ListenWriteExercise,
        FillTypedExercise,
        SentenceOrderExercise,
      ]);
      final listen = exercises[1] as ListenWriteExercise;
      expect(listen.audioUrl, startsWith('https://'));
      expect(listen.accepted, ['He plays football after school.']);
      expect(listen.typoMinLetters, 5, reason: 'its switch is on');
      final gap = exercises[3] as FillTypedExercise;
      expect(gap.before, 'She');
      expect(gap.after, 'every day.');
      expect(gap.baseWord, '(read)');
      expect(gap.accepted, ['reads']);
      expect(gap.typoMinLetters, isNull, reason: 'its switch is off');
      final order = exercises[4] as SentenceOrderExercise;
      expect(order.sentences.first, 'What does your father do?');
      expect(order.sentences, hasLength(4));
      expect(
        order.bank.map((chip) => chip.text).toSet(),
        order.sentences.toSet(),
      );
    });

    test('marked on the phone as the server marked them', () {
      final exercises = _lesson(written).exercises;
      // What the dev server was sent, and said of each.
      final said = [
        for (final attempt in _data(
          'app_sync_written_typo',
        ).readList('attempts')!)
          asJsonMap(attempt),
      ];

      final slip =
          evaluate(
                exercises[1],
                const TextDraft('He plays footbal after school.'),
              )
              as TextEvaluation;
      expect(slip.correct, said[1]['isCorrect']);
      expect({
        'written': slip.typo?.written,
        'expected': slip.typo?.expected,
      }, said[1]['typo']);

      final gap = evaluate(exercises[3], const TextDraft('wrong'));
      expect(gap.correct, said[3]['isCorrect']);
      expect(gap.correct, isFalse);
      expect(
        evaluate(exercises[3], const TextDraft(' Reads. ')).correct,
        isTrue,
      );

      final order = exercises[4] as SentenceOrderExercise;
      expect(
        evaluate(order, _placed(order.bank, order.sentences)).correct,
        said[4]['isCorrect'],
      );
      expect(
        evaluate(
          order,
          _placed(order.bank, order.sentences.reversed.toList()),
        ).correct,
        isFalse,
      );
    });

    test('with no number from the server, no slip is forgiven here', () {
      final listen = _lesson(written, typo: null).exercises[1];

      expect((listen as ListenWriteExercise).typoMinLetters, isNull);
      expect(
        evaluate(
          listen,
          const TextDraft('He plays footbal after school.'),
        ).correct,
        isFalse,
      );
    });

    test('each answer goes as the server takes it', () {
      final exercises = _lesson(written).exercises;
      final order = exercises[4] as SentenceOrderExercise;

      expect(
        serverAnswerOf(
          _own(written, exercises[1]),
          const TextDraft('He plays footbal after school.'),
        ),
        {'text': 'He plays footbal after school.'},
      );
      expect(
        serverAnswerOf(_own(written, exercises[3]), const TextDraft('reads')),
        {'text': 'reads'},
      );
      expect(
        serverAnswerOf(
          _own(written, order),
          _placed(order.bank, order.sentences),
        ),
        {'sentences': order.sentences},
      );
      // No longer than the server takes.
      final long = serverAnswerOf(
        _own(written, exercises[1]),
        TextDraft('a' * 300),
      );
      expect((long!['text']! as String).length, 200);
    });

    test('a gap with no base word has no brackets', () {
      final json = _json(written);
      for (final question in json.readList('questions')!) {
        if (asJsonMap(question)['template'] == 'gap_typing') {
          asJsonMap(asJsonMap(question)['body'])['baseWord'] = null;
        }
      }

      final gap = LessonModel(json).toEntity('seed').exercises[3];

      expect((gap as FillTypedExercise).baseWord, isEmpty);
    });
  });

  group('spelling', () {
    test('the word’s letters come in an order of its own, and stay so', () {
      final exercises = _lesson(spelling).exercises;

      expect(exercises.map((e) => e.runtimeType), [
        MultipleChoiceExercise,
        SpellingExercise,
        SpellingExercise,
        SpellingExercise,
      ]);
      final barn = exercises[1] as SpellingExercise;
      expect(barn.word, 'barn');
      expect(barn.bank.map((chip) => chip.text), [
        'k',
        'e',
        'n',
        'b',
        'r',
        'a',
      ]);
      expect(barn.image, startsWith('https://'));
      expect(barn.audioUrl, startsWith('https://'));
    });

    test('letter by letter, and sent as the word they make', () {
      final barn = _lesson(spelling).exercises[1] as SpellingExercise;
      final right = _placed(barn.bank, ['b', 'a', 'r', 'n']);
      final wrong = _placed(barn.bank, ['b', 'a', 'n', 'r']);

      expect(evaluate(barn, right).correct, isTrue);
      expect(evaluate(barn, wrong).correct, isFalse);
      expect(serverAnswerOf(_own(spelling, barn), right), {'text': 'barn'});
      // The dev server took «Barn» as right, and a word backwards as wrong.
      final said = [
        for (final attempt in _data('app_sync_spelling').readList('attempts')!)
          asJsonMap(attempt)['isCorrect'],
      ];
      expect(said, [true, true, false, true]);
    });

    test('a word with no picture is spelled from its sound', () {
      final json = _json(spelling);
      for (final question in json.readList('questions')!) {
        asJsonMap(asJsonMap(question)['body']).remove('imageMediaId');
      }

      final word = LessonModel(json).toEntity('seed').exercises[1];

      expect((word as SpellingExercise).image, isEmpty);
    });
  });

  group('a sentence to say', () {
    test('a reader’s is a stretch of its lesson’s sound; one written for '
        'the question has its own', () {
      final exercises = _lesson(spoken).exercises;
      final said = exercises.whereType<RepeatSentenceExercise>().toList();

      expect(said, hasLength(2));
      expect(
        said.first.sentence,
        'Her new school is bigger than her old school.',
      );
      expect(said.first.words, hasLength(9));
      expect(said.first.passPercent, 70);
      expect(said.first.audioFrom, const Duration(milliseconds: 12911));
      expect(said.first.audioTo, const Duration(milliseconds: 17817));
      expect(said.first.clipFrom, said.first.audioFrom);
      expect(said.last.words, hasLength(6));
      expect(said.last.audioFrom, isNull);
      expect(said.last.clipTo, isNull);
    });

    test('right by the share of its words heard, in whole numbers', () {
      final six = _lesson(
        spoken,
      ).exercises.whereType<RepeatSentenceExercise>().last;
      SpeechDraft heard(int count) =>
          SpeechDraft([for (var i = 0; i < 6; i++) i < count]);

      // 70% of 6 words: 5 are enough, 4 are not.
      expect(evaluate(six, heard(5)).correct, isTrue);
      expect(evaluate(six, heard(4)).correct, isFalse);
    });

    test('goes as the places of its words heard, or as skipped', () {
      final six = _lesson(
        spoken,
      ).exercises.whereType<RepeatSentenceExercise>().last;
      final own = _own(spoken, six);

      expect(
        serverAnswerOf(
          own,
          const SpeechDraft([true, true, false, true, true, true]),
        ),
        {
          'heard': [
            [0, 1, 3, 4, 5],
          ],
        },
      );
      expect(serverAnswerOf(own, const SkippedDraft()), {'skipped': true});
      // The dev server took one skipped as wrong, counted it in no star, and
      // completed the lesson.
      final answer = _data('app_sync_spoken');
      expect(asJsonMap(answer.readList('attempts')![2])['isCorrect'], isFalse);
      final lesson = asJsonMap(answer.readList('lessons')!.single);
      expect(lesson['state'], 'completed');
      expect(asJsonMap(lesson['best'])['questionCount'], 3);
    });

    test('with no share from the server it can’t be judged, and is left '
        'out', () {
      final exercises = _lesson(spoken, speech: null).exercises;

      expect(exercises.whereType<RepeatSentenceExercise>(), isEmpty);
    });
  });

  group('the numbers a lesson is marked by', () {
    test('come in system/config, with each template’s least version', () {
      final config = _data('app_system_config_templates');

      expect(config.readInt('typoMinLetters'), 5);
      expect(config.readInt('speechAcceptPercent'), 70);
      final versions = asJsonMap(config['templateMinVersions']);
      expect(versions, hasLength(12));
      for (final template in [
        'listen_write',
        'gap_typing',
        'sentence_order',
        'shadowing',
        'repeat_sentence',
        'spelling',
      ]) {
        expect(versions[template], '0.4.0', reason: template);
      }
    });

    test('with the assistant’s switches, and the five templates of 0.5.0', () {
      final config = _data('app_system_config_ai');

      expect(asJsonMap(config['aiEnabled']), {
        'explain': false,
        'grading': false,
        'examples': false,
        'conversation': false,
      });
      final versions = asJsonMap(config['templateMinVersions']);
      expect(versions.keys.toSet(), serverTemplates);
      expect(
        {
          for (final MapEntry(:key, :value) in versions.entries)
            if (value == '0.5.0') key,
        },
        {
          'translation',
          'error_correction',
          'dialogue_completion',
          'reading_comprehension',
          'speak_answer',
        },
      );
    });
  });

  group('in a unit’s test', () {
    // As a test sends them: no key, no transcript, and in the learner's own
    // order, which the answer is given in.
    Lesson test_(String name) {
      final lesson = _data(name);
      return LessonModel(
        lessonFromUnitTest({
          'id': 'test',
          'versionNo': 1,
          'versionId': 'tv',
          'media': lesson['media'],
          'questions': [
            for (final question in lesson.readList('questions')!)
              {...asJsonMap(question)}..remove('answerKey'),
          ],
        }),
      ).toEntity('seed');
    }

    test('typed answers and sentences are read with nothing to mark by', () {
      final exercises = test_(written).exercises;

      final listen = exercises[1] as ListenWriteExercise;
      expect(listen.typoMinLetters, isNull, reason: 'no slip in a test');
      final order = exercises[4] as SentenceOrderExercise;
      expect(order.bank.map((chip) => chip.text), [
        'What does your father do?',
        'He works in a bank.',
        'Does he like his job?',
        'Yes, he does.',
      ], reason: 'as the server ordered them');
    });

    test('a spelling has as many slots as its word has letters', () {
      final word = test_(spelling).exercises[1] as SpellingExercise;

      expect(word.word, hasLength(4));
      expect(word.bank.map((chip) => chip.text), [
        'k',
        'e',
        'n',
        'b',
        'r',
        'a',
      ]);
    });
  });
}
