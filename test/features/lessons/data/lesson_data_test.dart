import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/media/media_ahead.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/api_exception.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/network/learner_day_interceptor.dart';
import 'package:englizia/core/network/media_client.dart';
import 'package:englizia/core/network/network_exception.dart';
import 'package:englizia/core/progress/completed_lessons.dart';
import 'package:englizia/core/progress/learner_day.dart';
import 'package:englizia/core/progress/level_features.dart';
import 'package:englizia/core/random/stable_order.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/session/app_session_controller.dart';
import 'package:englizia/core/session/auth_tokens.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/core/text/plain_words.dart';
import 'package:englizia/features/lessons/data/content_reports.dart';
import 'package:englizia/features/lessons/data/datasources/lesson_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/grammar_model.dart';
import 'package:englizia/features/lessons/data/models/lesson_result_model.dart';
import 'package:englizia/features/lessons/data/models/reader_model.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/data/models/sync_model.dart';
import 'package:englizia/features/lessons/data/models/vocabulary_model.dart';
import 'package:englizia/features/lessons/data/repositories/lesson_repository_impl.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_video.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';
import 'package:englizia/features/lessons/domain/services/exercise_evaluator.dart';
import 'package:englizia/features/lessons/domain/services/feedback_content.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/api_fixtures.dart';
import '../../../helpers/fake_content_reports.dart';
import '../../../helpers/fake_http_adapter.dart';
import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/fakes.dart';

class _Remote implements LessonRemoteDataSource {
  /// Every answer that reached the server, in order.
  final sent = <Map<String, Object?>>[];

  /// The answers as they went, a request at a time.
  final batches = <List<Map<String, Object?>>>[];
  final sentAt = <DateTime>[];

  /// What the server says of an answer; it takes them all when null.
  SyncResultModel? Function(Map<String, Object?> attempt)? says;
  final reviewed = <Map<String, Object?>>[];
  final completed = <Map<String, Object?>>[];
  final watched = <Map<String, Object?>>[];
  final words = <Map<String, Object?>>[];
  final shadowing = <Map<String, Object?>>[];

  /// Tries at a sentence, as the sync takes them, and the rows it keeps.
  final practices = <Map<String, Object?>>[];
  var bests = <Map<String, Object?>>[];

  @override
  Future<void> sendPractice(
    Map<String, Object?> practice, {
    required DateTime sentAt,
  }) async {
    if (offline) throw const NetworkException('connectionError');
    practices.add(practice);
  }

  @override
  Future<List<Map<String, Object?>>> shadowingBests([String? lessonId]) async {
    if (offline) throw const NetworkException('connectionError');
    return bests;
  }

  final contentDone = <Map<String, Object?>>[];
  var reviewSays = true;
  var offline = false;
  ApiException? failWith;
  ApiException? refuseOnce;
  Map<String, Object?> lesson = sampleLessonJson();

  /// A video lesson's own calls.
  final linksAsked = <String>[];
  final positions = <Map<String, Object?>>[];
  VideoLink link = (
    url: 'https://v.example/a/master.m3u8',
    expiresAt: DateTime.utc(2026, 11, 29, 15),
  );
  Map<String, Object?> resumed = const {};
  int? watchPercent = 80;
  var extrasFail = false;

  @override
  Future<VideoLink> videoLink(String lessonId) async {
    if (offline) throw const NetworkException('connectionError');
    linksAsked.add(lessonId);
    return link;
  }

  @override
  Future<Map<String, Object?>> resume(String lessonId) async {
    if (extrasFail) throw const NetworkException('connectionError');
    return resumed;
  }

  /// `system/config` as the server answers it, when set.
  Map<String, Object?>? systemConfig;

  @override
  Future<Map<String, Object?>> config() async {
    if (extrasFail) throw const NetworkException('connectionError');
    if (systemConfig case final config?) return config;
    return {
      'videoWatchPercent': ?watchPercent,
      'typoMinLetters': 5,
      'speechAcceptPercent': 70,
    };
  }

  @override
  Future<SyncReplyModel> sendPosition(
    Map<String, Object?> position, {
    required DateTime sentAt,
  }) async {
    if (offline) throw const NetworkException('connectionError');
    positions.add(position);
    return SyncReplyModel.fromJson(positionReply);
  }

  /// What the server says of the next position.
  Map<String, Object?> positionReply = const {};

  @override
  Future<LessonModel> getLesson(String lessonId) async {
    if (offline) throw const NetworkException('connectionError');
    if (failWith case final error?) throw error;
    asked++;
    final answer = lesson;
    await line?.future;
    return LessonModel(answer);
  }

  /// Set, the lesson comes once it is completed.
  Completer<void>? line;
  var asked = 0;

  @override
  Future<LessonModel> getPreview(String externalId) =>
      throw UnimplementedError('not a preview');

  @override
  Future<bool> reviewAnswer(
    String lessonId,
    Map<String, Object?> request,
  ) async {
    if (offline) throw const NetworkException('connectionError');
    reviewed.add(request);
    return reviewSays;
  }

  @override
  Future<void> sendWord(String lessonId, Map<String, Object?> request) async {
    if (offline) throw const NetworkException('connectionError');
    words.add(request);
  }

  @override
  Future<void> sendShadowing(
    String lessonId,
    Map<String, Object?> request,
  ) async {
    if (offline) throw const NetworkException('connectionError');
    shadowing.add(request);
  }

  @override
  Future<void> sendContentDone(
    String lessonId,
    Map<String, Object?> request,
  ) async {
    if (offline) throw const NetworkException('connectionError');
    contentDone.add(request);
  }

  @override
  Future<void> sendWatch(String lessonId, Map<String, Object?> request) async {
    if (offline) throw const NetworkException('connectionError');
    watched.add(request);
  }

  @override
  Future<LessonResult> completeLesson(
    String lessonId,
    Map<String, Object?> request,
  ) async {
    if (offline) throw const NetworkException('connectionError');
    completed.add(request);
    return const LessonResult(xp: 15);
  }

  @override
  Future<SyncReplyModel> speakAnswer(
    Map<String, Object?> attempt, {
    required DateTime sentAt,
  }) async {
    if (offline) throw const NetworkException('connectionError');
    reviewed.add(attempt);
    return SyncReplyModel([
      SyncResultModel(
        attemptId: attempt['clientAttemptId']! as String,
        status: SyncStatus.accepted,
        correct: true,
        review: const SpokenReviewModel(
          state: SpokenReview.graded,
          note: 'A note.',
        ),
      ),
    ]);
  }

  @override
  Future<SyncReplyModel> sync(
    List<Map<String, Object?>> attempts, {
    required DateTime sentAt,
    String? judgedSince,
  }) async {
    if (offline) throw const NetworkException('connectionError');
    batches.add(attempts);
    this.sentAt.add(sentAt);
    if (refuseOnce case final error?) {
      refuseOnce = null;
      throw error;
    }
    sent.addAll(attempts);
    return SyncReplyModel(
      [for (final attempt in attempts) ?(says ?? _taken)(attempt)],
      lessonXp: lessonXp,
      lessonBest: lessonBest,
      completed: leftCompleted,
    );
  }

  /// The lessons a batch left completed.
  Set<String> leftCompleted = const {};

  /// The points of the lessons a batch completed.
  Map<String, int> lessonXp = const {};

  /// The best run of the lessons a batch completed.
  Map<String, ({int right, int counted})> lessonBest = const {};

  static SyncResultModel _taken(Map<String, Object?> attempt) =>
      SyncResultModel(
        attemptId: attempt['clientAttemptId']! as String,
        status: SyncStatus.accepted,
      );
}

const _attempt = ExerciseAttempt(
  lessonId: 'les',
  lessonVersion: 3,
  questionId: 'q1',
  draft: ChoiceDraft('o2'),
  hinted: true,
);

const _memberTokens = AuthTokens(accessToken: 'a', refreshToken: 'r');

AppSessionController _session(SettingsStorageService settings) =>
    AppSessionController(tokens: FakeTokenStorage(), settings: settings);

Map<String, Object?> _question(Map<String, Object?> changes) => {
  'id': 'q',
  'template': 'multipleChoice',
  'instructionAr': 'a',
  'prompt': {'en': 'She ___ here.'},
  'options': [
    {'id': 'o1', 'text': 'x'},
  ],
  'answer': 'o1',
  ...changes,
};

Lesson _parse(List<Map<String, Object?>> exercises, {String seed = 's'}) =>
    LessonModel({
      'id': 'les',
      'version': 1,
      'exercises': exercises,
    }).toEntity(seed);

void main() {
  group('the example lesson', () {
    final lesson = LessonModel(sampleLessonJson()).toEntity('seed');

    test('has its version and each template', () {
      expect(lesson.version, 1);
      expect(lesson.exercises[0], isA<MultipleChoiceExercise>());
      expect(lesson.exercises[1], isA<ImageChoiceExercise>());
      expect(lesson.exercises[2], isA<ListenChooseExercise>());
      expect(lesson.exercises[3], isA<MultipleChoiceExercise>());
      expect(lesson.exercises[4], isA<FillChoicesExercise>());
      expect(lesson.exercises[5], isA<WordOrderExercise>());
      expect(lesson.exercises[6], isA<MatchingExercise>());
      expect(lesson.exercises[7], isA<MatchingExercise>());
    });

    test('carries the sentence, its hint and its key', () {
      final first = lesson.exercises.first as MultipleChoiceExercise;
      expect(first.before, 'She');
      expect(first.after, 'to school every day.');
      expect(first.hint, contains('she'));
      expect(first.instruction, isNotEmpty);
      expect(first.answerId, 'o2');
      expect(first.options, hasLength(4));
    });

    test('names its pictures, and has no hint on them', () {
      final picture = lesson.exercises[1] as ImageChoiceExercise;
      expect(picture.word, 'barn');
      expect(picture.hint, isNull);
      expect(picture.clipUrl, isNotEmpty);
      final barn = picture.options.firstWhere((o) => o.id == 'o1');
      expect(barn.image, endsWith('.svg'));
      expect(barn.alt, isNotEmpty);
    });

    test('says where a question is in the book', () {
      expect(
        lesson.exercises[3].bookReference,
        const BookReference(page: 34, exercise: 2),
      );
      expect(lesson.exercises.first.bookReference, isNull);
    });

    test('a sentence with blanks has its words, the extra ones too', () {
      final fill = lesson.exercises[4] as FillChoicesExercise;
      expect(fill.segments, ['If it', 'tomorrow, we', 'stay at home.']);
      expect(fill.blanks.map((b) => b.answer), ['rains', 'will']);
      expect(fill.bank.map((c) => c.text).toSet(), {
        'rains',
        'will',
        'rained',
        'would',
        'is',
      });
    });

    test('word order has its cards, shuffled, and its other forms', () {
      final order = lesson.exercises[5] as WordOrderExercise;
      expect(order.meaning, isNotEmpty);
      expect(order.answerWords, hasLength(6));
      expect(order.bank, hasLength(7));
      expect(order.alternatives, hasLength(1));
    });

    test('matching checks itself, in two shuffled columns', () {
      final text = lesson.exercises[6] as MatchingExercise;
      final pictures = lesson.exercises[7] as MatchingExercise;
      expect(text.checksItself, isTrue);
      expect(text.pictures, isFalse);
      expect(text.pairs.first.meaning, isNotEmpty);
      expect(text.meaningsShown.toSet(), text.pairs.toSet());
      expect(text.wordsShown.toSet(), text.pairs.toSet());
      expect(pictures.pictures, isTrue);
      expect(pictures.pairs.first.image, endsWith('.svg'));
      expect(pictures.pairs.first.alt, isNotEmpty);
    });

    test('carries what the feedback needs', () {
      final first = lesson.exercises.first;
      expect(first.explanation, isNotEmpty);
      expect(first.answerClipUrl, contains('she_goes'));
      expect(lesson.exercises[2].answerClipUrl, contains('market'));
      expect(
        (lesson.exercises[2] as ListenChooseExercise).transcript,
        isNotEmpty,
      );
      expect(lesson.xp, const AnswerXp(firstTry: 10, later: 10));
      expect(lesson.explainEnabled, isTrue);
      final order = lesson.exercises[5] as WordOrderExercise;
      expect(order.reviewable, hasLength(1));
      expect(order.answerClipUrl, contains('sara'));
    });

    test('with no XP or AI from the server, there are none', () {
      final plain = _parse([_question({})]);
      expect(plain.xp, isNull);
      expect(plain.explainEnabled, isFalse);
    });

    test('a listening question plays by itself, and reports a failure', () {
      expect(lesson.exercises[2].autoplays, isTrue);
      expect(lesson.exercises[2].reportsClipFailure, isTrue);
      expect(lesson.exercises[1].autoplays, isFalse);
      expect(lesson.exercises[1].reportsClipFailure, isFalse);
    });
  });

  group('parsing', () {
    test('a template this version does not know is left out', () {
      final parsed = _parse([
        _question({'template': 'wordOrder'}),
        _question({}),
      ]);
      expect(parsed.exercises.map((q) => q.runtimeType), [
        MultipleChoiceExercise,
      ]);
    });

    test('a review-only question is not part of the lesson', () {
      expect(
        _parse([
          _question({'reviewOnly': true}),
        ]).exercises,
        isEmpty,
      );
    });

    test('a broken question is skipped, not the whole lesson', () {
      final parsed = _parse([
        _question({'options': <Object?>[]}),
        _question({'id': 'good'}),
      ]);
      expect(parsed.exercises.single.id, 'good');
    });

    for (final (name, broken) in <(String, Map<String, Object?>)>[
      ('a right answer not among the options', {'answer': 'nope'}),
      ('no instruction', {'instructionAr': null}),
    ]) {
      test('$name is broken', () {
        final parsed = _parse([
          _question(broken),
          _question({'id': 'good'}),
        ]);
        expect(parsed.exercises.single.id, 'good');
      });
    }

    for (final (name, text, before, after) in [
      ('a blank', 'She ___ here.', 'She', 'here.'),
      ('no blank', 'Which one is an animal?', 'Which one is an animal?', null),
      ('two blanks', 'She ___ and ___.', 'She ___ and ___.', null),
    ]) {
      test('a choice with $name is asked', () {
        final question =
            _parse([
                  _question({
                    'prompt': {'en': text},
                  }),
                ]).exercises.single
                as MultipleChoiceExercise;

        expect((question.before, question.after), (before, after));
      });
    }

    Map<String, Object?> fill(Map<String, Object?> changes) => {
      'id': 'f',
      'template': 'fillChoices',
      'instructionAr': 'a',
      'prompt': {'en': 'One ___ two ___.'},
      'blanks': [
        {'answer': 'x'},
        {'answer': 'y'},
      ],
      ...changes,
    };

    test('a sentence to repeat needs the panel\'s share', () {
      final question = {
        'id': 'r',
        'template': 'repeatSentence',
        'instructionAr': 'a',
        'source': {'text': 'Hi there', 'audio': 'u'},
      };
      final without = LessonModel({
        'id': 'les',
        'version': 1,
        'exercises': [
          question,
          _question({'id': 'good'}),
        ],
      }).toEntity('s');
      expect(without.exercises.single.id, 'good');

      final with_ = LessonModel({
        'id': 'les',
        'version': 1,
        'speechPassPercent': 60,
        'exercises': [question],
      }).toEntity('s');
      expect(
        (with_.exercises.single as RepeatSentenceExercise).passPercent,
        60,
      );
    });

    test(
      'tolerance needs both the question\'s switch and the panel\'s length',
      () {
        Map<String, Object?> lesson(bool tolerant, int? length) => {
          'id': 'les',
          'version': 1,
          'typoMinLetters': ?length,
          'exercises': [
            {
              'id': 'w',
              'template': 'listenWrite',
              'instructionAr': 'a',
              'prompt': {'audio': 'u'},
              'accepted': ['Hello'],
              'typoTolerance': tolerant,
            },
          ],
        };
        int? parsed(bool tolerant, int? length) =>
            (LessonModel(
                      lesson(tolerant, length),
                    ).toEntity('s').exercises.single
                    as ListenWriteExercise)
                .typoMinLetters;

        expect(parsed(true, 5), 5);
        expect(parsed(false, 5), isNull);
        expect(parsed(true, null), isNull);
      },
    );

    test('attempts of the produced answers', () {
      Object? answer(ExerciseDraft draft) => attemptToJson(
        ExerciseAttempt(
          lessonId: 'les',
          lessonVersion: 1,
          questionId: 'q',
          draft: draft,
          hinted: false,
        ),
        'a',
      )['answer'];

      expect(answer(const TextDraft('goes')), {'text': 'goes'});
      expect(answer(const SpeechDraft([true, false, true])), {
        'heardWords': 2,
        'totalWords': 3,
      });
    });

    test('blanks must fit the sentence', () {
      final parsed = _parse([
        fill({
          'blanks': [
            {'answer': 'x'},
          ],
        }),
        fill({'id': 'good'}),
      ]);
      expect(parsed.exercises.single.id, 'good');
    });

    test('word order splits by word when it has no cards', () {
      final parsed = _parse([
        {
          'id': 'o',
          'template': 'wordOrder',
          'instructionAr': 'a',
          'meaningAr': 'b',
          'answer': 'He runs fast',
        },
      ]);
      final order = parsed.exercises.single as WordOrderExercise;
      expect(order.answerWords, ['He', 'runs', 'fast']);
    });

    test('matching needs its words different', () {
      final parsed = _parse([
        {
          'id': 'm',
          'template': 'matching',
          'instructionAr': 'a',
          'pairs': [
            {'left': 'x', 'right': '1'},
            {'left': 'x', 'right': '2'},
          ],
        },
        _question({'id': 'good'}),
      ]);
      expect(parsed.exercises.single.id, 'good');
    });

    test('attempts of the new templates say their words', () {
      const one = WordChip(id: 'c0', text: 'rains');
      const attempt = ExerciseAttempt(
        lessonId: 'les',
        lessonVersion: 3,
        questionId: 'q',
        draft: SlotsDraft([one, null]),
        hinted: false,
      );
      expect(attemptToJson(attempt, 'a')['answer'], {
        'words': ['rains', null],
      });
      expect(
        attemptToJson(
          const ExerciseAttempt(
            lessonId: 'les',
            lessonVersion: 3,
            questionId: 'q',
            draft: SequenceDraft([one], needed: 1),
            hinted: false,
          ),
          'a',
        )['answer'],
        {
          'words': ['rains'],
        },
      );
      expect(
        attemptToJson(
          const ExerciseAttempt(
            lessonId: 'les',
            lessonVersion: 3,
            questionId: 'q',
            draft: PairsDraft(total: 2, mistakes: {'x'}),
            hinted: false,
          ),
          'a',
        )['answer'],
        {
          'mistakes': ['x'],
        },
      );
    });

    test('nothing readable at all is a format error', () {
      expect(
        () => _parse([
          _question({'options': <Object?>[]}),
        ]),
        throwsFormatException,
      );
    });

    test('a lesson with no version is a format error', () {
      expect(
        () => const LessonModel({
          'id': 'les',
          'exercises': <Object?>[],
        }).toEntity('s'),
        throwsFormatException,
      );
    });

    test('no exercises is an empty lesson', () {
      expect(_parse([]).exercises, isEmpty);
    });

    test('an attempt names the version, and its answer by kind', () {
      expect(attemptToJson(_attempt, 'a1'), {
        'attemptId': 'a1',
        'lessonVersion': 3,
        'questionId': 'q1',
        'answer': {'optionId': 'o2'},
        'hinted': true,
      });
    });
  });

  group('the order of the options', () {
    final options = _question({
      'options': [
        for (var i = 0; i < 8; i++) {'id': 'o$i', 'text': 't$i'},
      ],
    });

    List<String> order(String seed) {
      final exercise =
          _parse([options], seed: seed).exercises.single as ChoiceExercise;
      return [for (final o in exercise.options) o.id];
    }

    test('stays the same for one learner', () {
      expect(order('learner'), order('learner'));
    });

    test('differs between learners', () {
      expect(order('one'), isNot(order('another')));
    });

    test('is a shuffle, losing nothing', () {
      expect(order('one').toSet(), {for (var i = 0; i < 8; i++) 'o$i'});
    });

    test('takes an empty list', () {
      expect(stableOrder(<int>[], 'key'), isEmpty);
    });
  });

  group('marking', () {
    final exercise = sampleExercises().first;

    test('the right option is correct', () {
      expect(evaluate(exercise, const ChoiceDraft('o2')).correct, isTrue);
    });

    test('another option is wrong, and the right one is named', () {
      final result = evaluate(exercise, const ChoiceDraft('o1'));
      expect(result.correct, isFalse);
      expect(result, const ChoiceEvaluation(chosenId: 'o1', rightId: 'o2'));
    });
  });

  group('marking what is typed', () {
    final write = sampleExercises().whereType<ListenWriteExercise>().first;
    final fill = sampleExercises().whereType<FillTypedExercise>().first;

    TextEvaluation mark(TypedExercise exercise, String text) =>
        evaluate(exercise, TextDraft(text)) as TextEvaluation;

    test('case, punctuation and spaces do not matter', () {
      expect(
        mark(write, '  WE usually eat dinner, at seven! ').correct,
        isTrue,
      );
    });

    test('an accepted form says which', () {
      expect(mark(write, 'we usually eat dinner at 7').acceptedIndex, 1);
    });

    test('one letter out in a long word: right, and which word', () {
      final result = mark(write, 'We usually eat diner at seven');
      expect(result.correct, isTrue);
      expect(result.typo, (written: 'diner', expected: 'dinner'));
    });

    test('one letter out in a short word is wrong', () {
      expect(mark(write, 'We usually eet dinner at seven').correct, isFalse);
    });

    test('two letters out is wrong', () {
      expect(mark(write, 'We usually eat dinnnner at seven').correct, isFalse);
    });

    test('with tolerance off, a letter out is wrong', () {
      expect(mark(fill, 'gose').correct, isFalse);
      expect(mark(fill, 'GOES').correct, isTrue);
    });

    test('with no length from the panel, none is tolerated', () {
      const strict = ListenWriteExercise(
        id: 'q',
        instruction: 'a',
        accepted: ['dinner'],
        audioUrl: 'u',
      );
      expect(mark(strict, 'diner').correct, isFalse);
    });

    test('a right answer corrected shows the word marked', () {
      final result = mark(write, 'We usually eat diner at seven');
      final parts = spellingParts(write, result)!;
      expect(parts.where((p) => p.underlined).single.text.trim(), 'dinner');
    });

    test('another accepted form offers the first', () {
      final result = mark(write, 'we usually eat dinner at 7');
      expect(otherRightForm(write, null, result), write.accepted.first);
      expect(
        otherRightForm(write, null, mark(write, write.accepted.first)),
        isNull,
      );
    });
  });

  group('what was heard', () {
    final words = ['Sara', 'feeds', 'the', 'chickens', 'before', 'school.'];

    test('each word heard, whatever its case or punctuation', () {
      expect(
        heardWords(words, 'sara feeds the chickens before school'),
        everyElement(isTrue),
      );
    });

    test('a missed word is marked', () {
      expect(heardWords(words, 'Sara feeds the chickens school'), [
        true,
        true,
        true,
        true,
        false,
        true,
      ]);
    });

    test('a word counts as often as it was said', () {
      expect(heardWords(['the', 'cat', 'the'], 'the cat'), [true, true, false]);
    });

    test('the panel sets the share', () {
      const repeat = RepeatSentenceExercise(
        id: 'q',
        instruction: 'a',
        sentence: 'a b c d e f',
        audioUrl: 'u',
        passPercent: 70,
      );
      SpeechEvaluation mark(List<bool> heard) =>
          evaluate(repeat, SpeechDraft(heard)) as SpeechEvaluation;

      expect(mark([true, true, true, true, true, false]).correct, isTrue);
      expect(mark([true, true, true, true, false, false]).correct, isFalse);
    });
  });

  group('what is placed', () {
    final order = sampleExercises().whereType<SentenceOrderExercise>().first;
    final spelling = sampleExercises().whereType<SpellingExercise>().first;

    test('sentences are right in their own place', () {
      final chips = [
        for (final sentence in order.sentences)
          order.bank.firstWhere((c) => c.text == sentence),
      ];
      expect(evaluate(order, SlotsDraft(chips)).correct, isTrue);
      expect(
        evaluate(order, SlotsDraft(chips.reversed.toList())),
        const SlotsEvaluation([false, false, false, false]),
      );
    });

    test('spelling has the word\'s letters and two extra', () {
      expect(spelling.bank.map((c) => c.text).toSet(), {
        'b',
        'a',
        'r',
        'n',
        'e',
        'm',
      });
    });

    test('the sentences show as lines in the right answer', () {
      expect(
        correctAnswerParts(order).single.text.split('\n'),
        order.sentences,
      );
    });
  });

  group('marking what is built', () {
    final all = sampleExercises();
    final fill = all.whereType<FillChoicesExercise>().first;
    final order = all.whereType<WordOrderExercise>().first;

    WordChip chip(List<WordChip> bank, String text) =>
        bank.firstWhere((c) => c.text == text);

    SequenceDraft sequence(List<String> words) => SequenceDraft([
      for (final word in words) chip(order.bank, word),
    ], needed: order.answerWords.length);

    test('each blank has its own verdict', () {
      final result = evaluate(
        fill,
        SlotsDraft([chip(fill.bank, 'rains'), chip(fill.bank, 'would')]),
      );
      expect(result, const SlotsEvaluation([true, false]));
      expect(result.correct, isFalse);
    });

    test('all blanks right is correct', () {
      expect(
        evaluate(
          fill,
          SlotsDraft([chip(fill.bank, 'rains'), chip(fill.bank, 'will')]),
        ).correct,
        isTrue,
      );
    });

    test('a blank takes its alternatives', () {
      const blank = FillBlank(answer: 'big', alternatives: ['large']);
      expect(blank.accepts('large'), isTrue);
      expect(blank.accepts('tall'), isFalse);
    });

    test('the right order is correct, whatever its punctuation', () {
      expect(
        evaluate(
          order,
          sequence(['Sara', 'feeds', 'the', 'chickens', 'before', 'school']),
        ).correct,
        isTrue,
      );
    });

    test('another accepted order is correct, all its words too', () {
      final result = evaluate(
        order,
        sequence(['before', 'school', 'Sara', 'feeds', 'the', 'chickens']),
      );
      expect(result.correct, isTrue);
      expect((result as SequenceEvaluation).words, everyElement(isTrue));
    });

    test('a wrong order marks what is out of place', () {
      final result = evaluate(
        order,
        sequence(['Sara', 'feeds', 'chickens', 'the', 'before', 'school']),
      );
      expect(result.correct, isFalse);
      expect((result as SequenceEvaluation).words, [
        true,
        true,
        false,
        false,
        true,
        true,
      ]);
    });

    test('an order the server judges asks for it', () {
      final result = evaluate(
        order,
        sequence(['the', 'chickens', 'Sara', 'feeds', 'before', 'school']),
      );
      expect((result as SequenceEvaluation).needsReview, isTrue);
      expect(result.correct, isFalse);
    });

    test('a plain wrong order does not', () {
      final result = evaluate(
        order,
        sequence(['Sara', 'feeds', 'chickens', 'the', 'before', 'school']),
      );
      expect((result as SequenceEvaluation).needsReview, isFalse);
    });

    test('an extra word is wrong', () {
      final result = evaluate(
        order,
        sequence([
          'Sara',
          'feeds',
          'the',
          'chickens',
          'before',
          'school',
          'eats',
        ]),
      );
      expect(result.correct, isFalse);
      expect((result as SequenceEvaluation).words.last, isFalse);
    });

    test('text is compared with no case, punctuation or extra spaces', () {
      expect(plainWords('  It\u2019s,  HERE! '), "it's here");
    });

    test('a finished matching is correct, and keeps its mistakes', () {
      final matching = all.whereType<MatchingExercise>().first;
      final result = evaluate(
        matching,
        const PairsDraft(total: 5, mistakes: {'cow'}),
      );
      expect(result.correct, isTrue);
      expect((result as PairsEvaluation).mistakes, {'cow'});
    });
  });

  group('the advanced templates', () {
    final lesson = LessonModel(sampleLessonJson()).toEntity('seed');
    T first<T extends Exercise>() => lesson.exercises.whereType<T>().first;

    test('a translation takes any of its forms, and no more', () {
      final exercise = first<TranslationExercise>();

      expect(exercise.arabic, isNotEmpty);
      expect(
        evaluate(exercise, const TextDraft('i take the bus to work every day')),
        const TextEvaluation(correct: true, acceptedIndex: 1),
      );
      expect(
        evaluate(
          exercise,
          const TextDraft('I go to work by bus evrey dayss'),
        ).correct,
        isFalse,
      );
    });

    test('a correction is right with the word and its fix together', () {
      final exercise = first<ErrorCorrectionExercise>();

      expect(exercise.corrections.map((c) => c.text), contains("doesn't"));
      expect(
        evaluate(
          exercise,
          const CorrectionDraft(tokenId: 't2', replacement: "doesn't"),
        ).correct,
        isTrue,
      );
      expect(
        evaluate(
          exercise,
          const CorrectionDraft(tokenId: 't3', replacement: "doesn't"),
        ).correct,
        isFalse,
      );
      expect(
        evaluate(
          exercise,
          const CorrectionDraft(tokenId: 't2', replacement: 'not'),
        ).correct,
        isFalse,
      );
      expect(const CorrectionDraft(tokenId: 't2').isComplete, isFalse);
    });

    test('a correction whose wrong word is not in the sentence is skipped', () {
      final parsed = _parse(
        [
          _question({
            'template': 'errorCorrection',
            'prompt': {
              'tokens': [
                {'id': 't1', 'text': 'She'},
              ],
            },
            'wrongTokenId': 't9',
            'correction': 'x',
          }),
        ].followedBy([
          _question({'id': 'ok'}),
        ]).toList(),
      );

      expect(parsed.exercises.single.id, 'ok');
    });

    test('a conversation has one line for the learner', () {
      final exercise = first<DialogueExercise>();

      expect(exercise.characterName, 'Lina');
      expect(exercise.lines.where((line) => line.isLearner), hasLength(1));
      final broken = _parse([
        _question({
          'template': 'dialogueCompletion',
          'character': {'name': 'A'},
          'lines': [
            {'speaker': 'character', 'text': 'Hi'},
          ],
        }),
        _question({'id': 'ok'}),
      ]);
      expect(broken.exercises.single.id, 'ok');
    });

    test('a text becomes a step per question, sharing what stays', () {
      final steps = lesson.exercises.whereType<ReadingExercise>().toList();

      expect(steps.map((s) => s.step), [1, 2, 3, 4]);
      expect(steps.every((s) => s.steps == 4), isTrue);
      expect(steps.map((s) => s.stayKey).toSet(), {'q17'});
      expect(steps.map((s) => s.id).toSet(), hasLength(4));
      expect(steps.first.answerClipUrl, isNull);
      expect(steps.first.clipUrl, steps.first.passage.audioUrl);
    });

    test('questions of the AI only where it is on', () {
      Map<String, Object?> withAi(bool? on) => {
        'id': 'les',
        'version': 1,
        'aiReviewEnabled': ?on,
        'exercises': [
          _question({'id': 'ok'}),
          _question({
            'id': 'ai',
            'template': 'speakAnswer',
            'prompt': {'en': 'Why?'},
          }),
        ],
      };

      expect(LessonModel(withAi(true)).toEntity('s').exercises, hasLength(2));
      expect(LessonModel(withAi(false)).toEntity('s').exercises, hasLength(1));
      expect(LessonModel(withAi(null)).toEntity('s').exercises, hasLength(1));
    });

    test('a spoken answer is sent as its words, never more', () {
      const attempt = ExerciseAttempt(
        lessonId: 'les',
        lessonVersion: 3,
        questionId: 'q',
        draft: SpokenDraft('I rest', typed: true),
        hinted: false,
      );

      expect(attemptToJson(attempt, 'id')['answer'], {
        'text': 'I rest',
        'typed': true,
      });
    });
  });

  group('an interactive text', () {
    Map<String, Object?> asset(String path) =>
        asJsonMap(ApiClient.unwrap(jsonDecode(File(path).readAsStringSync())));
    final content = readerFromJson(asset(LessonFakeDataSource.textAsset))!;

    test('the mock has its sentences, words, timings and spans', () {
      expect(content.sentences, hasLength(6));
      expect(content.sentences.first.english, startsWith('Sara wakes up'));
      expect(content.spans, hasLength(5));
      expect(content.hasShadowing, isTrue);
      expect(content.duration, const Duration(seconds: 58));
    });

    test('a moment finds its sentence and word, and a gap the next', () {
      final second = content.sentences[1];

      expect(content.placeAt(second.words[2].start), (sentence: 1, word: 2));
      expect(content.placeAt(second.start - const Duration(milliseconds: 1)), (
        sentence: 1,
        word: null,
      ));
      expect(content.placeAt(content.duration).word, isNull);
    });

    test('a word finds its span; one with none has none', () {
      final sentence = content.sentences[4];

      expect(content.spanOf(sentence, sentence.words[1])?.id, 'turnoff');
      expect(content.spanOf(sentence, sentence.words[3])?.id, 'turnoff');
      expect(content.spanOf(sentence, sentence.words[2]), isNull);
    });

    test('other lessons have none, and a broken one costs only itself', () {
      expect(_parse([_question({})]).reader, isNull);

      final broken = LessonModel({
        'id': 'les',
        'version': 1,
        'reader': {
          'audio': {'url': 'a'},
          'sentences': <Object?>[],
        },
        'exercises': [_question({})],
      }).toEntity('s');
      expect(broken.reader, isNull);
      expect(broken.exercises, hasLength(1));
    });

    test('a span of a kind this version does not know is left unmarked', () {
      final parsed = readerFromJson({
        'reader': {
          'audio': {'url': 'a', 'durationMs': 1000},
          'sentences': [
            {
              'id': 's',
              'ar': 'a',
              'words': [
                {'id': 'w', 'text': 'x', 'startMs': 0, 'endMs': 1000},
              ],
            },
          ],
          'spans': [
            {
              'id': 'n',
              'sentenceId': 's',
              'wordIds': ['w'],
              'kind': 'hologram',
              'base': 'x',
              'ar': 'a',
            },
          ],
        },
      });

      expect(parsed?.spans, isEmpty);
    });

    test('settings go to their form and back, and a saved word whole', () {
      const prefs = ReaderPrefs(
        size: ReaderTextSize.large,
        mode: ReaderMode.listening,
        stopEachSentence: true,
      );
      expect(readerPrefsFromJson(readerPrefsToJson(prefs)), prefs);
      expect(
        readerPrefsFromJson({'size': 'x', 'mode': 'y'}),
        const ReaderPrefs(),
      );

      final word = SavedWord(
        lessonId: 'les',
        span: content.spans[3],
        sentence: content.sentences[4],
      );
      final saved = savedWordToJson(word, saved: true);
      expect(saved['base'], 'turn off');
      expect(asJsonMap(saved['sentence'])['en'], contains('turn it off'));
      expect(savedWordToJson(word, saved: false), {
        'spanId': 'turnoff',
        'saved': false,
      });
    });
  });

  group('a vocabulary lesson', () {
    Map<String, Object?> asset(String path) =>
        asJsonMap(ApiClient.unwrap(jsonDecode(File(path).readAsStringSync())));
    final json = asset(LessonFakeDataSource.vocabularyAsset);
    final content = vocabularyFromJson(json)!;

    test('the mock has the design\'s six cards', () {
      expect(content.words, hasLength(6));
      final feed = content.words[2];
      expect(feed.word, 'feed');
      expect(feed.kind, VocabKind.verb);
      expect(feed.imageUrl, isNotNull);
      expect(feed.example!.english, 'Sara feeds the chickens every morning.');
      expect(feed.example!.highlighted, {'w2t1'});
      expect(content.words.last.imageUrl, isNull);
    });

    test('a phrase marks all its words in the example', () {
      final phrase = content.words.firstWhere(
        (word) => word.kind == VocabKind.phrase,
      );
      expect(phrase.example!.highlighted, hasLength(3));
    });

    test(
      'an unknown kind shows no badge, and a bad card spoils the lesson',
      () {
        final word = asJsonMap(
          asJsonMap(json['vocabulary']).readList('words')!.first,
        );
        final unknown = vocabularyFromJson({
          'vocabulary': {
            'words': [
              {...word, 'pos': 'interjection'},
            ],
          },
        })!;
        expect(unknown.words.single.kind, isNull);

        expect(
          vocabularyFromJson({
            'vocabulary': {
              'words': [
                {...word}..remove('ar'),
              ],
            },
          }),
          isNull,
        );
        expect(vocabularyFromJson(const {}), isNull);
      },
    );

    test('the lesson reads its cards', () {
      final lesson = LessonModel(json).toEntity('seed');
      expect(lesson.vocabulary?.words, hasLength(6));
    });

    test('the word said in the example: by its times, or by its letters', () {
      const timed = VocabExample(
        arabic: '',
        tokens: [
          VocabToken(id: 'a', text: 'I', start: Duration.zero),
          VocabToken(id: 'b', text: 'run', start: Duration(milliseconds: 500)),
        ],
      );
      const length = Duration(seconds: 1);
      expect(timed.tokenAt(const Duration(milliseconds: 400), length), 0);
      expect(timed.tokenAt(const Duration(milliseconds: 600), length), 1);
      expect(timed.tokenAt(length, length), isNull);

      const shared = VocabExample(
        arabic: '',
        tokens: [
          VocabToken(id: 'a', text: 'ab'),
          VocabToken(id: 'b', text: 'cdef'),
        ],
      );
      expect(shared.tokenAt(const Duration(milliseconds: 300), length), 0);
      expect(shared.tokenAt(const Duration(milliseconds: 400), length), 1);
    });

    test('a saved card goes whole, and taking it back only says so', () {
      final saved = vocabWordToJson(content.words[2], saved: true);
      expect(saved['wordId'], content.words[2].id);
      expect(saved['kind'], 'verb');
      expect(asJsonMap(saved['sentence'])['ar'], isNotEmpty);
      expect(vocabWordToJson(content.words[2], saved: false), {
        'wordId': content.words[2].id,
        'saved': false,
      });
    });
  });

  group('an interactive video', () {
    Map<String, Object?> asset(String path) =>
        asJsonMap(ApiClient.unwrap(jsonDecode(File(path).readAsStringSync())));
    final json = asset(LessonFakeDataSource.videoAsset);
    final content = readerFromJson(json)!;

    test('the mock has its video, speakers, timings and spans', () {
      final video = content.video!;
      expect(content.audioUrl, isEmpty);
      expect(content.duration, const Duration(seconds: 80));
      expect(video.video.sources, hasLength(4));
      expect(video.requiredPercent, 80);
      expect(video.defaultSpeed, 1);
      expect(content.sentences, hasLength(6));
      expect(content.sentences.first.speaker, 'Omar');
      expect(content.spans, hasLength(4));
      expect(content.hasShadowing, isTrue);
      var last = Duration.zero;
      for (final sentence in content.sentences) {
        for (final word in sentence.words) {
          expect(word.start, greaterThanOrEqualTo(last));
          last = word.end;
        }
      }
      expect(last, lessThan(content.duration));
    });

    test('a span\'s words may have others between them', () {
      final span = content.spans.firstWhere((s) => s.id == 'wrapup');
      expect(span.wordIds, ['s4w3', 's4w5']);
      expect(span.noteExample, isNotEmpty);
    });

    test('the panel\'s speed and the watch so far are read', () {
      final reader = asJsonMap(json['reader']);
      final parsed = readerFromJson({
        'reader': {
          ...reader,
          'defaultSpeed': .75,
          'watch': {
            'videoId': 'vid',
            'positionSeconds': 9,
            'watched': [
              [0, 9],
            ],
          },
        },
      })!;
      expect(parsed.video!.defaultSpeed, .75);
      expect(parsed.video!.savedWatch?.positionSeconds, 9);
    });

    test('with no share to watch, it can\'t be read', () {
      final reader = {...asJsonMap(json['reader'])}
        ..remove('requiredWatchPercent');
      expect(readerFromJson({'reader': reader}), isNull);
    });

    test('a saved word keeps its moment in the video', () {
      final word = SavedWord(
        lessonId: 'les',
        span: content.spans.first,
        sentence: content.sentences.first,
        videoId: 'vid',
      );
      final sentence = asJsonMap(
        savedWordToJson(word, saved: true)['sentence'],
      );
      expect(sentence['videoId'], 'vid');
      expect(sentence['startMs'], content.sentences.first.start.inMilliseconds);
      expect(sentence['endMs'], content.sentences.first.end.inMilliseconds);
    });

    test('a text\'s saved word has no moment', () {
      final word = SavedWord(
        lessonId: 'les',
        span: content.spans.first,
        sentence: content.sentences.first,
      );
      final sentence = asJsonMap(
        savedWordToJson(word, saved: true)['sentence'],
      );
      expect(sentence.containsKey('startMs'), isFalse);
    });

    test('shadowing starts as the lesson says; the learner\'s way is kept', () {
      expect(content.shadowingMode, ShadowingMode.together);
      final reader = asJsonMap(json['reader']);
      final sentences = reader.readList('sentences')!;
      final parsed = readerFromJson({
        'reader': {
          ...reader,
          'shadowingMode': 'sideways',
          'sentences': [
            {
              ...asJsonMap(sentences.first),
              'waveform': [0.2, 1.4, -1, 'x'],
            },
          ],
        },
      })!;
      expect(parsed.shadowingMode, ShadowingMode.repeat);
      expect(parsed.sentences.single.waveform, [0.2, 1.0, 0.0]);

      const prefs = ReaderPrefs(shadowingMode: ShadowingMode.hidden);
      expect(readerPrefsFromJson(readerPrefsToJson(prefs)), prefs);
      expect(readerPrefsFromJson(const {}).shadowingMode, isNull);
    });

    test('its way of showing is kept with a text\'s', () {
      const prefs = ReaderPrefs(videoMode: ReaderMode.englishOnly);
      expect(readerPrefsFromJson(readerPrefsToJson(prefs)), prefs);
      expect(
        readerPrefsFromJson(const {}).videoMode,
        ReaderMode.currentTranslated,
      );
    });
  });

  group('a grammar lesson', () {
    Map<String, Object?> asset(String path) =>
        asJsonMap(ApiClient.unwrap(jsonDecode(File(path).readAsStringSync())));

    test('the mock has its video, rule and questions on', () {
      final grammar = LessonModel(
        asset(LessonFakeDataSource.grammarAsset),
      ).toEntity('s').grammar!;

      expect(grammar.requiredPercent, 80);
      expect(grammar.teacherName, isNotEmpty);
      expect(grammar.video?.sources, hasLength(4));
      expect(grammar.video?.captions, isNotEmpty);
      expect(grammar.summary.rows.last.right.last.marked, isTrue);
      expect(grammar.summary.examples.first.english, startsWith('She works'));
    });

    test('with no video it has the book, and no questions', () {
      final grammar = LessonModel(
        asset(LessonFakeDataSource.bookAsset),
      ).toEntity('s').grammar!;

      expect(grammar.video, isNull);
      expect(grammar.bookPage, 34);
    });

    test('other lessons have none, and a broken one costs only itself', () {
      expect(_parse([_question({})]).grammar, isNull);

      final broken = LessonModel({
        'id': 'les',
        'version': 1,
        'content': {
          'requiredWatchPercent': 80,
          'summary': {'ar': 'a'},
          'video': {'id': 'v', 'durationSeconds': 10, 'sources': <Object?>[]},
        },
        'exercises': [_question({})],
      }).toEntity('s');
      expect(broken.grammar, isNull);
      expect(broken.exercises, hasLength(1));
    });

    test('a required share has to come from the server', () {
      final lesson = LessonModel({
        'id': 'les',
        'version': 1,
        'content': {
          'summary': {'ar': 'a'},
        },
        'exercises': [_question({})],
      }).toEntity('s');

      expect(lesson.grammar, isNull);
    });

    test('a video finds its source, and captions their time', () {
      const video = LessonVideo(
        id: 'v',
        duration: Duration(seconds: 10),
        sources: [
          VideoSource(quality: VideoQuality.auto, url: 'a'),
          VideoSource(quality: VideoQuality.low, url: 'l'),
        ],
        captions: [
          VideoCaption(
            from: Duration(seconds: 1),
            to: Duration(seconds: 2),
            text: 'x',
          ),
        ],
      );

      expect(video.urlFor(VideoQuality.low), 'l');
      expect(video.urlFor(VideoQuality.high), 'a');
      expect(video.captionAt(const Duration(seconds: 1)), 'x');
      expect(video.captionAt(const Duration(seconds: 2)), isNull);
    });

    test('watching goes to and from its form', () {
      const watch = WatchState(
        videoId: 'v',
        positionSeconds: 12,
        ranges: [(0, 5), (8, 12)],
      );

      expect(watchFromJson(watchToJson(watch)), watch);
      expect(watchToJson(watch, lessonVersion: 3)['lessonVersion'], 3);
    });
  });

  group('the end of a lesson', () {
    test('the package has its place in the unit', () {
      final outline = lessonOutlineFromJson(sampleLessonJson());

      expect(outline.title, isNotEmpty);
      expect(outline.earnsXp, isTrue);
      expect(outline.replay, isFalse);
      expect(outline.unit?.steps, hasLength(6));
      expect(outline.unit?.doneInARow, 3);
      expect(outline.next?.kind, NextKind.lesson);
      expect(outline.next?.lessonKind, LessonKind.grammarVideo);
    });

    test('a package without it still opens', () {
      final lesson = _parse([_question({})]);

      expect(lesson.outline, const LessonOutline());
    });

    test('a broken unit is left out, not the lesson', () {
      final outline = lessonOutlineFromJson({
        'unit': {
          'number': 1,
          'title': 'a',
          'lessons': [
            {'kind': 'vocabulary'},
          ],
        },
      });

      expect(outline.unit, isNull);
    });

    test('a kind this version does not know is still a step', () {
      final outline = lessonOutlineFromJson({
        'unit': {
          'number': 1,
          'title': 'a',
          'lessons': [
            {'id': 'x', 'kind': 'hologram', 'done': true},
          ],
        },
      });

      expect(outline.unit?.steps.single.kind, LessonKind.other);
    });

    test('the mock has every scenario of the design, and all parse', () {
      final results =
          jsonDecode(File(LessonFakeDataSource.resultsAsset).readAsStringSync())
              as List<Object?>;

      final parsed = [
        for (final r in results) lessonResultFromJson(asJsonMap(r)),
      ];
      expect(parsed.where((r) => r.goal?.justMet ?? false), hasLength(1));
      expect(parsed.where((r) => r.replay ?? false), hasLength(1));
      expect(parsed.where((r) => r.xp == null), hasLength(1));
      expect(parsed.where((r) => (r.pending ?? 0) > 0), hasLength(1));
      expect(parsed.map((r) => r.next?.kind).toSet(), {
        NextKind.lesson,
        NextKind.unitReview,
        NextKind.unit,
      });
    });

    test('the goal is just met only by the lesson that reached it', () {
      expect(const DailyGoal(before: 8, now: 10, target: 10).justMet, isTrue);
      expect(const DailyGoal(before: 10, now: 12, target: 10).justMet, isFalse);
      expect(const DailyGoal(before: 5, now: 7, target: 10).met, isFalse);
    });
  });

  group('the endpoints', () {
    late FakeHttpAdapter adapter;
    late LessonRemoteDataSourceImpl source;

    setUp(() {
      adapter = FakeHttpAdapter(
        (_) => FakeResponse(
          200,
          body: {'statusCode': 200, 'data': sampleLessonJson()},
        ),
      );
      source = LessonRemoteDataSourceImpl(
        ApiClient(
          Dio(BaseOptions(baseUrl: 'https://api.test'))
            ..httpClientAdapter = adapter,
        ),
      );
    });

    test('a lesson comes whole', () async {
      final model = await source.getLesson('les');

      expect(adapter.requests.single.path, '/api/v1/app/lessons/les');
      expect(model.toEntity('s').exercises, hasLength(21));
    });

    test(
      'the answers go together, with the phone\u2019s time in UTC',
      () async {
        await source.sync([
          {'clientAttemptId': 'a1'},
        ], sentAt: DateTime.utc(2026, 11, 20, 14, 0, 5));

        final request = adapter.requests.single;
        expect(request.method, 'POST');
        expect(request.path, '/api/v1/app/sync');
        expect(request.data, {
          'sentAt': '2026-11-20T14:00:05.000Z',
          'attempts': [
            {'clientAttemptId': 'a1'},
          ],
        });
      },
    );
  });

  group('shadowing, as the dev server answered (2026-12-01)', () {
    LessonRemoteDataSourceImpl source(FakeHttpAdapter adapter) =>
        LessonRemoteDataSourceImpl(
          ApiClient(
            Dio(BaseOptions(baseUrl: 'https://api.test'))
              ..httpClientAdapter = adapter,
          ),
        );

    test('the rows kept of a lesson’s sentences are asked by its id', () async {
      final adapter = FakeHttpAdapter(
        (_) => FakeResponse(200, body: apiFixture('app_shadowing_bests')),
      );

      final rows = await source(adapter).shadowingBests('reader');

      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/api/v1/app/shadowing');
      expect(request.query, {'lessonId': 'reader'});
      expect(rows.map((row) => row['sentenceId']), ['s1', 's2', 's3', 's5']);
      expect(rows[2], containsPair('bestHeard', 4));
      expect(rows[2], containsPair('wordCount', 7));
    });

    test('with no lesson, every lesson’s rows are asked for', () async {
      final adapter = FakeHttpAdapter(
        (_) => FakeResponse(200, body: apiFixture('app_shadowing_bests_saved')),
      );

      final rows = await source(adapter).shadowingBests();

      expect(adapter.requests.single.query, isEmpty);
      // A saved span's row is its sentence's; a saved word's is its own.
      expect(rows.map((row) => row['sentenceId']), [
        's2',
        's5',
        '01a21920-a662-7b7e-bf38-956cc9f27cc2',
      ]);
    });

    test('a try goes through the sync with no answers; one refused is '
        'no failure', () async {
      final adapter = FakeHttpAdapter(
        (_) =>
            FakeResponse(200, body: apiFixture('app_sync_shadowing_practices')),
      );

      await source(adapter).sendPractice({
        'practiceId': 'p1',
        'itemId': 's2',
      }, sentAt: DateTime.utc(2026, 12, 1, 16, 40));

      expect(adapter.requests.single.path, '/api/v1/app/sync');
      expect(adapter.requests.single.data, {
        'sentAt': '2026-12-01T16:40:00.000Z',
        'attempts': const <Object?>[],
        'shadowing': [
          {'practiceId': 'p1', 'itemId': 's2'},
        ],
      });
      // What the server said of four tries: two taken, with the sentence's
      // row after them all; one of a sentence it doesn't have; one whose
      // places aren't the sentence's.
      final said = [
        for (final result in asJsonMap(
          ApiClient.unwrap(apiFixture('app_sync_shadowing_practices')),
        ).readList('shadowing')!)
          asJsonMap(result),
      ];
      expect(said.map((result) => result['status']), [
        'accepted',
        'accepted',
        'rejected',
        'rejected',
      ]);
      expect(asJsonMap(said.first['best'])['bestHeard'], 4);
      expect(said.skip(2).map((result) => asJsonMap(result['error'])['code']), [
        'shadowing.sentence_unknown',
        'shadowing.heard_invalid',
      ]);
    });
  });

  group('the repository', () {
    late _Remote remote;
    late SettingsStorageService settings;
    late LessonRepositoryImpl repository;
    late FakeReportsRemote reports;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = SettingsStorageService(await SharedPreferences.getInstance());
      remote = _Remote();
      reports = FakeReportsRemote();
      repository = LessonRepositoryImpl(
        remote,
        settings: settings,
        reports: ContentReports(reports, settings),
      );
      addTearDown(repository.dispose);
      // An answer is sent in the terms of the lesson the learner saw.
      await repository.getLesson('les');
    });

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('the lessons a sync left completed are told of', () async {
      final completed = CompletedLessons();
      final told = <Set<String>>[];
      completed.stream.listen(told.add);
      final here = LessonRepositoryImpl(
        remote,
        settings: settings,
        completed: completed,
      );
      addTearDown(here.dispose);
      await here.getLesson('les');

      remote.leftCompleted = const {'les'};
      await here.saveAttempt(_attempt);
      await settle();

      expect(told, [
        {'les'},
      ]);
    });

    /// Everything waiting: the answers, every account's, then the rest.
    List<Object?> unsent() => [
      ...switch (settings.answerQueue) {
        final saved? => jsonDecode(saved) as List,
        null => const [],
      },
      ...switch (settings.lessonProgress) {
        final saved? => (jsonDecode(saved) as Map)['unsent'] as List,
        null => const [],
      },
    ];

    const spoken = ExerciseAttempt(
      lessonId: 'les',
      lessonVersion: 3,
      questionId: 'q18',
      draft: SpokenDraft('I rest'),
      hinted: false,
    );

    const finished = LessonSummary(
      lessonId: 'les',
      lessonVersion: 3,
      rightFirstTime: 1,
      counted: 1,
      pending: 0,
      seconds: 60,
      outline: LessonOutline(),
    );

    const watch = WatchState(
      videoId: 'v',
      positionSeconds: 5,
      ranges: [(0, 5)],
    );

    test(
      'a unit learns from the phone: kept, where it stopped, done',
      () async {
        expect(repository.onPhone('never'), const LessonOnPhone());

        // As the learner counts them: each of a text's questions is one.
        final total = LessonModel(
          remote.lesson,
        ).toEntity('seed').exercises.length;
        await repository.saveProgress(
          'les',
          const ExerciseProgress(done: {'q1', 'q2'}),
        );
        final phone = repository.onPhone('les');
        expect(phone.kept, isTrue);
        expect(phone.done, isFalse);
        expect(phone.resume, LessonResume(question: 3, share: 2 / total));

        remote.offline = true;
        await repository.completeLesson(finished);
        expect(repository.onPhone('les').done, isTrue, reason: 'still waiting');
        remote.offline = false;
        await repository.sendSaved();
        expect(repository.onPhone('les').done, isTrue, reason: 'sent');
      },
    );

    test('the reader remembers its settings and its tip', () async {
      expect(repository.readerPrefs, const ReaderPrefs());
      expect(repository.readerTipSeen, isFalse);

      const prefs = ReaderPrefs(size: ReaderTextSize.small);
      await repository.setReaderPrefs(prefs);
      await repository.setReaderTipSeen();

      expect(repository.readerPrefs, prefs);
      expect(repository.readerTipSeen, isTrue);
    });

    test('a star stays on the phone, and goes when it can', () async {
      const word = SavedWord(
        lessonId: 'les',
        span: ReaderSpan(
          id: 'sp',
          sentenceId: 's',
          wordIds: ['w'],
          kind: SpanKind.word,
          base: 'barn',
          arabic: 'a',
        ),
        sentence: ReaderSentence(
          id: 's',
          arabic: 'a',
          words: [
            ReaderWord(
              id: 'w',
              text: 'barn',
              start: Duration.zero,
              end: Duration(seconds: 1),
            ),
          ],
        ),
      );
      remote.offline = true;
      await repository.setWordSaved(word, saved: true);
      await settle();
      expect(repository.savedWords('les'), {'sp'});
      expect(remote.words, isEmpty);

      remote.offline = false;
      await repository.sendSaved();
      await settle();
      expect(remote.words.single['spanId'], 'sp');

      await repository.setWordSaved(word, saved: false);
      await settle();
      expect(repository.savedWords('les'), isEmpty);
      expect(remote.words.last['saved'], isFalse);
    });

    test('a vocabulary card is kept and sent like a span', () async {
      final card = vocabularyFromJson(
        asJsonMap(
          ApiClient.unwrap(
            jsonDecode(
              File(LessonFakeDataSource.vocabularyAsset).readAsStringSync(),
            ),
          ),
        ),
      )!.words.first;
      remote.offline = true;
      await repository.setVocabSaved('les', card, saved: true);
      await settle();
      expect(repository.savedWords('les'), {card.id});

      remote.offline = false;
      await repository.sendSaved();
      await settle();
      expect(remote.words.single['wordId'], card.id);
    });

    test('a sentence\'s best shadowing is kept and sent', () async {
      remote.offline = true;
      await repository.saveShadowingScore(
        const ShadowingScore(
          lessonId: 'les',
          sentenceId: 's1',
          heard: 5,
          total: 6,
        ),
      );
      await settle();
      expect(remote.shadowing, isEmpty);

      remote.offline = false;
      await repository.sendSaved();
      await settle();
      expect(remote.shadowing.single, {
        'sentenceId': 's1',
        'heard': 5,
        'total': 6,
      });
    });

    test('finishing the content goes with its version', () async {
      await repository.sendContentDone('les', 3);
      await settle();

      expect(remote.contentDone.single['lessonVersion'], 3);
    });

    test('watching stays on the phone for its video', () async {
      expect(repository.savedWatch('les'), isNull);

      await repository.saveWatch('les', watch);

      expect(repository.savedWatch('les'), watch);
      expect(repository.savedWatch('other'), isNull);
    });

    test('only the latest watching goes, once it can', () async {
      remote.offline = true;
      await repository.sendWatch('les', 3, watch);
      await settle();
      await repository.sendWatch(
        'les',
        3,
        const WatchState(videoId: 'v', positionSeconds: 9, ranges: [(0, 9)]),
      );
      await settle();

      remote.offline = false;
      await repository.sendSaved();
      await settle();

      expect(remote.watched, hasLength(1));
      expect(remote.watched.single['positionSeconds'], 9);
      expect(remote.watched.single['lessonVersion'], 3);
    });

    test(
      'the quality chosen is remembered, and is automatic at first',
      () async {
        expect(repository.videoQuality, VideoQuality.auto);

        await repository.setVideoQuality(VideoQuality.low);

        expect(repository.videoQuality, VideoQuality.low);
      },
    );

    test('completing a lesson sends its answers first', () async {
      await repository.saveAttempt(_attempt);
      await settle();
      remote.sent.clear();
      remote.offline = true;
      await repository.saveAttempt(_attempt);
      await settle();
      remote.offline = false;

      final result = await repository.completeLesson(finished);

      expect(remote.sent, hasLength(1));
      expect(result, const Ok(LessonResult(xp: 15)));
      expect(remote.completed.single['lessonVersion'], 3);
      expect(remote.completed.single['seconds'], 60);
    });

    group('a lesson of the server’s ends by its answers', () {
      const first = '01a1f24f-f290-7a84-98a0-59bfe7d9bdf4';
      const answer = ExerciseAttempt(
        lessonId: 'real',
        lessonVersion: 1,
        questionId: first,
        draft: ChoiceDraft('a'),
        hinted: false,
      );
      const done = LessonSummary(
        lessonId: 'real',
        lessonVersion: 1,
        rightFirstTime: 5,
        counted: 6,
        pending: 0,
        seconds: 90,
        outline: LessonOutline(),
      );

      setUp(() async {
        remote.lesson = asJsonMap(
          ApiClient.unwrap(
            jsonDecode(
              File(
                'test/fixtures/api/app_lesson_grammar.json',
              ).readAsStringSync(),
            ),
          ),
        );
        await repository.getLesson('real');
      });

      test(
        'with its answers there, it is done, with no call of its own',
        () async {
          await repository.saveAttempt(answer);

          final result = await repository.completeLesson(done);

          expect(
            result,
            const Ok(
              LessonResult(
                rightFirstTime: 5,
                counted: 6,
                seconds: 90,
                pending: 0,
              ),
            ),
          );
          expect(remote.sent.single['questionVersionId'], first);
          expect(remote.completed, isEmpty);
          expect(repository.onPhone('real').done, isTrue);
          expect(unsent(), isEmpty);
        },
      );

      group('today and the streak at its end', () {
        late LearnerDay day;
        late bool timeWent;
        late LessonRepositoryImpl timed;

        // What the client's interceptor does with a reply.
        void said(String fixture) {
          final reply = asJsonMap(ApiClient.unwrap(apiFixture(fixture)));
          day.read(
            dayFromJson(reply.readMap('today'))!,
            streak: reply.readMap('streak'),
          );
        }

        setUp(() {
          day = LearnerDay();
          timeWent = true;
          timed = LessonRepositoryImpl(
            remote,
            settings: settings,
            day: day,
            // The lesson's time goes, and the server answers with the day.
            sendTime: () async {
              if (timeWent) said('app_sync_goal_met');
              return timeWent;
            },
          );
          addTearDown(timed.dispose);
        });

        test('are the server’s: from where the lesson opened on them to '
            'where its replies left them', () async {
          said('app_progress_summary_before_goal');
          await timed.getLesson('real');
          await timed.saveAttempt(answer);

          final result =
              (await timed.completeLesson(done) as Ok<LessonResult>).value;

          expect(result.goal, const DailyGoal(before: 0, now: 10, target: 10));
          expect(result.goal?.justMet, isTrue);
          expect(result.streak, const StreakDays(before: 0, now: 1));
        });

        test('aren’t shown while the lesson’s time still waits: the '
            'day wouldn’t count it', () async {
          said('app_progress_summary_before_goal');
          await timed.getLesson('real');
          await timed.saveAttempt(answer);
          timeWent = false;

          final result =
              (await timed.completeLesson(done) as Ok<LessonResult>).value;

          expect(result.goal, isNull);
          expect(result.streak, isNull);
        });

        test('aren’t waited for long: a lesson’s time slow to go leaves '
            'the end its points alone', () async {
          final slow = LessonRepositoryImpl(
            remote,
            settings: settings,
            day: day,
            sendTime: () => Completer<bool>().future,
            dayWait: Duration.zero,
          );
          addTearDown(slow.dispose);
          said('app_sync_goal_met');
          await slow.getLesson('real');
          await slow.saveAttempt(answer);

          final result =
              (await slow.completeLesson(done) as Ok<LessonResult>).value;

          expect(result.goal, isNull);
          expect(result.rightFirstTime, 5);
        });

        test('opened before the server said anything, they stand where '
            'the reply left them', () async {
          await timed.getLesson('real');
          await timed.saveAttempt(answer);

          final result =
              (await timed.completeLesson(done) as Ok<LessonResult>).value;

          expect(result.goal, const DailyGoal(before: 10, now: 10, target: 10));
          expect(result.goal?.justMet, isFalse);
          expect(result.streak, const StreakDays(before: 1, now: 1));
        });

        test('opened on another day, it started this one from nothing, '
            'and the streak from where it was', () async {
          day.read(
            const ServerDay(
              localDate: '2026-12-05',
              learningSeconds: 900,
              goalMinutes: 10,
              goalMet: true,
              xp: 12,
            ),
            streak: const {
              'current': 0,
              'longest': 4,
              'freezes': {'available': 0, 'max': 3, 'nextGrantOn': null},
              'lastEvent': null,
            },
          );
          await timed.getLesson('real');
          await timed.saveAttempt(answer);

          final result =
              (await timed.completeLesson(done) as Ok<LessonResult>).value;

          expect(result.goal, const DailyGoal(before: 0, now: 10, target: 10));
          expect(result.streak, const StreakDays(before: 0, now: 1));
        });
      });

      test('its points are the server’s: each answer’s of the run, and the '
          'completion’s the first time', () async {
        // As the dev server gave them (2026-12-04): 2 for a first-try right
        // answer, 5 for the lesson done.
        remote.says = (attempt) => SyncResultModel(
          attemptId: '${attempt['clientAttemptId']}',
          status: SyncStatus.accepted,
          correct: true,
          xp: 2,
        );
        remote.lessonXp = const {'real': 5};
        await repository.saveAttempt(answer);

        final first = await repository.completeLesson(done);

        expect((first as Ok<LessonResult>).value.xp, 7);

        // Done again: the answers earn again, the completion doesn't.
        remote.lessonXp = const {};
        await repository.saveAttempt(answer);
        final again = await repository.completeLesson(done);

        expect((again as Ok<LessonResult>).value.xp, 2);
      });

      test(
        'points given before the app was closed are still the run’s',
        () async {
          remote.says = (attempt) => SyncResultModel(
            attemptId: '${attempt['clientAttemptId']}',
            status: SyncStatus.accepted,
            correct: true,
            xp: 2,
          );
          await repository.saveAttempt(answer);
          await settle();

          final reopened = LessonRepositoryImpl(remote, settings: settings);
          addTearDown(reopened.dispose);
          await reopened.getLesson('real');
          await reopened.saveAttempt(answer);
          final result = await reopened.completeLesson(done);

          expect((result as Ok<LessonResult>).value.xp, 4);
        },
      );

      test('with answers still on the phone its end waits for them, and it '
          'is done on the phone meanwhile', () async {
        remote.offline = true;
        await repository.saveAttempt(answer);

        expect(await repository.completeLesson(done), isA<Err<LessonResult>>());
        expect(
          repository.onPhone('real').done,
          isTrue,
          reason: 'finished with no connection: the next lesson opens',
        );
        expect(unsent(), hasLength(1), reason: 'only the answer waits');

        // Kept with the account's data, through a restart.
        final reopened = LessonRepositoryImpl(remote, settings: settings);
        addTearDown(reopened.dispose);
        expect(reopened.onPhone('real').done, isTrue);

        remote.offline = false;
        expect(await repository.completeLesson(done), isA<Ok<LessonResult>>());
        expect(remote.completed, isEmpty);
      });

      test('the server’s map sets the phone’s "done" right, once the '
          'answers have gone', () async {
        remote.offline = true;
        await repository.saveAttempt(answer);
        await repository.completeLesson(done);

        repository.mapRead(['real']);
        expect(
          repository.onPhone('real').done,
          isTrue,
          reason: 'its answers still wait: the map can’t know yet',
        );

        remote.offline = false;
        await repository.sendSaved();
        repository.mapRead(['another']);
        expect(repository.onPhone('real').done, isTrue, reason: 'not its map');

        repository.mapRead(['real']);
        expect(
          repository.onPhone('real').done,
          isFalse,
          reason: 'the map rules now, done or not',
        );
      });

      test('another account following finds none of it', () async {
        await repository.saveAttempt(answer);
        await repository.completeLesson(done);
        expect(repository.onPhone('real').done, isTrue);

        repository.forgetCompletions();

        expect(repository.onPhone('real').done, isFalse);
      });

      test('a lesson with no question to answer isn’t the phone’s to call '
          'done', () async {
        remote.lesson = {...remote.lesson, 'questions': const <Object?>[]};
        final empty = LessonRepositoryImpl(remote, settings: settings);
        addTearDown(empty.dispose);
        await empty.getLesson('real');

        expect(await empty.completeLesson(done), isA<Ok<LessonResult>>());
        expect(empty.onPhone('real').done, isFalse);
      });

      test('its end starts a new run', () async {
        await repository.saveAttempt(answer);
        await repository.completeLesson(done);
        await repository.saveAttempt(answer);
        await settle();

        expect(remote.sent.map((a) => a['runId']).toSet(), hasLength(2));
      });

      test('a spoken try of it is of its version, for the cloud; the '
          'mock\'s lessons are heard on the phone', () {
        expect(
          repository.speechTarget('real', questionId: first),
          const SpeechTarget.question(
            lessonVersionId: '01a1f24f-f2b6-7cd3-871b-7eb62e9b501b',
            questionVersionId: first,
          ),
        );
        expect(
          repository.speechTarget('real', itemId: 's2'),
          const SpeechTarget.sentence(
            lessonVersionId: '01a1f24f-f2b6-7cd3-871b-7eb62e9b501b',
            itemId: 's2',
          ),
        );
        expect(repository.speechTarget('les_grammar', itemId: 's2'), isNull);
      });

      test('its end reached goes as a position, once however often it is '
          'told, and waits for a connection (N-42)', () async {
        remote.offline = true;
        await repository.sendContentDone('real', 1);
        await repository.sendContentDone('real', 1);
        await settle();
        expect(remote.positions, isEmpty);

        remote.offline = false;
        await repository.sendSaved();

        expect(remote.contentDone, isEmpty, reason: 'no call of its own');
        final sent = remote.positions.single;
        expect(sent, {
          'lessonVersionId': '01a1f24f-f2b6-7cd3-871b-7eb62e9b501b',
          'part': 'content',
          'itemId': null,
          'positionMs': 0,
          'watchedPercent': 0,
          'contentDone': true,
          'savedAt': sent['savedAt'],
        });
        expect(DateTime.parse(sent['savedAt']! as String).isUtc, isTrue);
        expect(unsent(), isEmpty);
      });

      test('completed by its position, its answers there before: the points '
          'and the concepts missed are the end’s, once', () async {
        remote.positionReply = {
          'lessons': [
            {'lessonId': 'real', 'state': 'completed', 'xp': 5},
          ],
          'completedRuns': [
            {
              'runId': 'r1',
              'lessonId': 'real',
              'concepts': [
                {'id': 'c1', 'nameAr': 'المضارع البسيط', 'nameEn': 'Present'},
                {'id': 'c2', 'nameAr': 'الضمائر', 'nameEn': 'Pronouns'},
              ],
            },
          ],
        };
        remote.offline = true;
        await repository.saveAttempt(answer);
        await repository.sendContentDone('real', 1);
        await settle();
        remote.offline = false;

        final first = await repository.completeLesson(done);
        final value = (first as Ok<LessonResult>).value;
        expect(value.xp, 5);
        expect(value.concepts, ['المضارع البسيط', 'الضمائر']);

        // Another go whose end said nothing of them has none.
        remote.positionReply = const {};
        await repository.saveAttempt(answer);
        final again = await repository.completeLesson(done);
        expect((again as Ok<LessonResult>).value.concepts, isEmpty);
      });

      test('«اشرح لي» and the judging are off where its level’s map says so '
          '(N-42)', () async {
        remote.systemConfig = const {
          'aiEnabled': {'explain': true, 'grading': true},
        };
        final features = LevelFeatures();
        final subject = LessonRepositoryImpl(
          remote,
          settings: settings,
          features: features,
        );
        addTearDown(subject.dispose);
        Future<Lesson> open(String id) async =>
            (await subject.getLesson(id) as Ok<Lesson>).value;

        expect((await open('unknown')).explainEnabled, isTrue);
        features.tell(['on'], explain: true, speakAnswer: true);
        features.tell(['off'], explain: false, speakAnswer: false);
        expect((await open('on')).explainEnabled, isTrue);
        expect((await open('off')).explainEnabled, isFalse);
      });

      test('repeating after it sends nothing with no word heard', () async {
        await repository.saveShadowingScore(
          const ShadowingScore(
            lessonId: 'real',
            sentenceId: 's1',
            heard: 5,
            total: 6,
          ),
        );
        await settle();

        expect(remote.shadowing, isEmpty);
        expect(unsent(), isEmpty);
      });

      test('a saved sentence goes under the version it was saved from, its '
          'lesson never opened here', () async {
        await repository.saveShadowingScore(
          const ShadowingScore(
            lessonId: 'never-opened',
            lessonVersionId: 'v1',
            sentenceId: 'sp4',
            heard: 2,
            total: 3,
            words: [true, false, true],
          ),
        );
        await settle();

        expect(remote.shadowing, isEmpty);
        expect(remote.practices.single, containsPair('lessonVersionId', 'v1'));
        expect(remote.practices.single, containsPair('itemId', 'sp4'));
        expect(remote.practices.single, containsPair('heard', [0, 2]));
        expect(unsent(), isEmpty);
      });
    });

    group('on a slow line', () {
      late LessonRepositoryImpl phone;
      late DateTime now;

      setUp(() {
        now = DateTime(2026, 12, 30, 9);
        remote.asked = 0;
        phone = LessonRepositoryImpl(
          remote,
          settings: settings,
          now: () => now,
          patience: const Duration(milliseconds: 20),
        );
        addTearDown(phone.dispose);
      });

      Future<Lesson> open() async =>
          (await phone.getLesson('les') as Ok<Lesson>).value;

      test('a lesson opened before opens from the phone, and what came late '
          'at the next opening', () async {
        final version = (await open()).version;
        remote
          ..lesson = {...remote.lesson, 'version': version + 1}
          ..line = Completer();

        expect((await open()).version, version);

        remote.line!.complete();
        await pumpEventQueue();
        remote.offline = true;
        expect((await open()).version, version + 1);
      });

      test('one never opened waits for the server', () async {
        remote.line = Completer();
        final opening = open();
        await Future<void>.delayed(const Duration(milliseconds: 60));
        remote.line!.complete();
        expect((await opening).exercises, isNotEmpty);
      });

      test('one got ready ahead opens without asking, for a while', () async {
        await phone.loadAhead('les');
        expect(remote.asked, 1);
        await open();
        expect(remote.asked, 1);
        await open();
        expect(remote.asked, 2);

        await phone.loadAhead('les');
        now = now.add(const Duration(hours: 1));
        await open();
        expect(remote.asked, 4);
      });
    });

    test('a lesson gets ready ahead with its pictures and clips, not its '
        'video', () async {
      final folder = Directory.systemTemp.createTempSync('ahead');
      addTearDown(() => folder.deleteSync(recursive: true));
      final files = _Files();
      final ahead = MediaAhead(files, folder);
      remote.lesson = asJsonMap(
        ApiClient.unwrap(apiFixture('app_lesson_grammar_video')),
      );
      final phone = LessonRepositoryImpl(
        remote,
        settings: settings,
        ahead: ahead,
      );
      addTearDown(phone.dispose);

      await phone.loadAhead('les');
      await ahead.load(const []);

      final media = remote.lesson.readMap('media')!;
      final video = serverVideoId(remote.lesson);
      expect(files.asked, [
        for (final id in media.keys)
          if (id != video) ?media.readMap(id)!.readString('url'),
      ]);
      expect(video, isNotNull);
    });

    group('a star on a lesson of the server’s', () {
      late LessonRepositoryImpl texts;
      late SavedWord word;

      setUp(() async {
        remote.lesson = asJsonMap(
          ApiClient.unwrap(apiFixture('app_lesson_interactive_text')),
        );
        texts = LessonRepositoryImpl(remote, settings: settings);
        addTearDown(texts.dispose);
        final reader =
            ((await texts.getLesson('text')) as Ok<Lesson>).value.reader!;
        final span = reader.spans.first;
        word = SavedWord(
          lessonId: 'text',
          span: span,
          sentence: reader.sentences.firstWhere((s) => s.id == span.sentenceId),
        );
      });

      test('goes as its item and what was wanted last, and shows at '
          'once', () async {
        remote.offline = true;
        await texts.setWordSaved(word, saved: true);
        await texts.setWordSaved(word, saved: false);
        await texts.setWordSaved(word, saved: true);
        await settle();
        expect(texts.savedWords('text'), {word.span.id});
        expect(remote.words, isEmpty);

        remote.offline = false;
        await texts.sendSaved();
        await settle();

        expect(remote.words, [
          {'itemId': word.span.id, 'saved': true},
        ]);
        expect(jsonDecode(settings.wordBankSources!), {
          'text': [word.span.id],
        });
        expect(texts.savedWords('text'), {word.span.id});
      });

      test('the lesson’s end counts the words saved in it', () async {
        await texts.setWordSaved(word, saved: true);
        await settle();

        final end = await texts.completeLesson(
          const LessonSummary(
            lessonId: 'text',
            lessonVersion: 1,
            rightFirstTime: 0,
            counted: 0,
            pending: 0,
            seconds: 60,
            outline: LessonOutline(),
          ),
        );

        expect((end as Ok<LessonResult>).value.wordsSaved, 1);
      });

      test('its stars are the bank’s, with what was done since', () async {
        await settings.setWordBankSources(
          jsonEncode({
            'text': [word.span.id, 'sp9'],
            'other': ['x'],
          }),
        );
        expect(texts.savedWords('text'), {word.span.id, 'sp9'});

        remote.offline = true;
        await texts.setWordSaved(word, saved: false);
        expect(texts.savedWords('text'), {'sp9'});

        remote.offline = false;
        await texts.sendSaved();
        await settle();

        expect(remote.words.single, {'itemId': word.span.id, 'saved': false});
        expect(jsonDecode(settings.wordBankSources!), {
          'text': ['sp9'],
          'other': ['x'],
        });
      });
    });

    group('shadowing a lesson of the server’s', () {
      late LessonRepositoryImpl texts;
      late String version;

      setUp(() async {
        remote.lesson = asJsonMap(
          ApiClient.unwrap(apiFixture('app_lesson_interactive_text')),
        );
        version = remote.lesson['versionId']! as String;
        texts = LessonRepositoryImpl(remote, settings: settings);
        addTearDown(texts.dispose);
        await texts.getLesson('text');
      });

      test('a sentence’s best try goes as the places of its words heard, '
          'under the lesson’s version', () async {
        await texts.saveShadowingScore(
          const ShadowingScore(
            lessonId: 'text',
            sentenceId: 's2',
            heard: 4,
            total: 6,
            words: [true, true, false, true, true, false],
          ),
        );
        await settle();

        final practice = remote.practices.single;
        expect(practice['practiceId'], isNotEmpty);
        expect(practice['lessonVersionId'], version);
        expect(practice['itemId'], 's2');
        expect(practice['heard'], [0, 1, 3, 4]);
        expect(practice['practicedAt'], endsWith('Z'));
        expect(remote.shadowing, isEmpty, reason: 'not the mock’s own call');
        expect(unsent(), isEmpty);
      });

      test('offline it waits, and goes when it can', () async {
        remote.offline = true;
        await texts.saveShadowingScore(
          const ShadowingScore(
            lessonId: 'text',
            sentenceId: 's1',
            heard: 1,
            total: 6,
            words: [true, false, false, false, false, false],
          ),
        );
        await settle();
        expect(remote.practices, isEmpty);

        remote.offline = false;
        await texts.sendSaved();
        await settle();

        expect(remote.practices.single['heard'], [0]);
      });

      test('what the server keeps of its sentences, from any phone', () async {
        remote.bests = [
          for (final row in asJsonMap(
            ApiClient.unwrap(apiFixture('app_shadowing_bests')),
          ).readList('items')!)
            asJsonMap(row),
        ];

        final kept = await texts.shadowingBests('text');

        expect(kept, hasLength(4));
        expect(
          kept[2],
          const ShadowingBest(
            lessonId: '01a2160b-d9a5-7a4c-a3a5-47829fa48bc0',
            sentenceId: 's3',
            wordCount: 7,
            best: 4,
            last: 4,
          ),
        );
      });

      test('with none to be had, it is none', () async {
        remote.offline = true;

        expect(await texts.shadowingBests('text'), isEmpty);
      });
    });

    group('a star on a vocabulary card of the server’s', () {
      test('goes as the card’s id, and shows from the bank after', () async {
        remote.lesson = asJsonMap(
          ApiClient.unwrap(apiFixture('app_lesson_vocabulary')),
        );
        final cards = LessonRepositoryImpl(remote, settings: settings);
        addTearDown(cards.dispose);
        final barn = ((await cards.getLesson('farm')) as Ok<Lesson>)
            .value
            .vocabulary!
            .words
            .first;

        await cards.setVocabSaved('farm', barn, saved: true);
        await settle();

        expect(remote.words.single, {'itemId': barn.id, 'saved': true});
        expect(cards.savedWords('farm'), {barn.id});
        expect(jsonDecode(settings.wordBankSources!), {
          'farm': [barn.id],
        });
      });
    });

    test('a lesson of the server’s names its track, as the dev server '
        'gave it (2026-12-06)', () {
      final lesson = LessonModel(
        asJsonMap(ApiClient.unwrap(apiFixture('app_lesson_with_track'))),
      ).toEntity('seed');

      expect(lesson.trackId, '01a1f24f-ea3e-7693-b3a7-a60061ac9a53');
      expect(lesson.exercises, isNotEmpty);
    });

    group('a lesson of the server’s with typed questions', () {
      late LessonRepositoryImpl typed;

      setUp(() {
        remote.lesson = asJsonMap(
          ApiClient.unwrap(apiFixture('app_lesson_written_templates')),
        );
        typed = LessonRepositoryImpl(remote, settings: settings);
        addTearDown(typed.dispose);
      });

      Future<List<Exercise>> open() async =>
          ((await typed.getLesson('typed')) as Ok<Lesson>).value.exercises;

      test('opens with how long a word must be for a slip in it to be '
          'forgiven', () async {
        final listen = (await open())[1] as ListenWriteExercise;

        expect(listen.typoMinLetters, 5);
      });

      test('still opens when that can’t be asked, forgiving none', () async {
        remote.extrasFail = true;

        final exercises = await open();

        expect(exercises, hasLength(5));
        expect((exercises[1] as ListenWriteExercise).typoMinLetters, isNull);
      });

      test('opens with what a right answer earns, as the dev server’s '
          'settings say it: 2 at the first try, 1 after a hint', () async {
        remote.systemConfig = asJsonMap(
          ApiClient.unwrap(apiFixture('app_system_config_goals')),
        );

        final lesson = ((await typed.getLesson('typed')) as Ok<Lesson>).value;

        expect(lesson.xp, const AnswerXp(firstTry: 2, later: 1));
        expect(lesson.outline.earnsXp, isTrue);
      });

      test('kept with the lesson, they are there with no connection', () async {
        remote.systemConfig = asJsonMap(
          ApiClient.unwrap(apiFixture('app_system_config_goals')),
        );
        await typed.getLesson('typed');
        remote.offline = true;

        final kept = await LessonRepositoryImpl(
          remote,
          settings: settings,
        ).getLesson('typed');

        expect(
          (kept as Ok<Lesson>).value.xp,
          const AnswerXp(firstTry: 2, later: 1),
        );
      });

      test(
        'with no values from the server, an answer shows no points',
        () async {
          final lesson = ((await typed.getLesson('typed')) as Ok<Lesson>).value;

          expect(lesson.xp, isNull);
          expect(lesson.outline.earnsXp, isFalse);
        },
      );
    });

    group('a lesson of the server’s with a video', () {
      var now = DateTime.utc(2026, 11, 29, 13);
      late LessonRepositoryImpl videos;

      Map<String, Object?> fixture(String name) =>
          asJsonMap(ApiClient.unwrap(apiFixture(name)));

      setUp(() {
        now = DateTime.utc(2026, 11, 29, 13);
        remote
          ..lesson = fixture('app_lesson_interactive_video')
          ..resumed = fixture('app_lesson_resume_watching');
        videos = LessonRepositoryImpl(
          remote,
          settings: settings,
          now: () => now,
        );
        addTearDown(videos.dispose);
      });

      Future<Lesson> open() async =>
          ((await videos.getLesson('song')) as Ok<Lesson>).value;

      test(
        'opens with the share to watch, and what was watched before',
        () async {
          final video = (await open()).reader!.video!;

          expect(video.requiredPercent, 80);
          expect(video.video.sources, isEmpty);
          expect(video.savedWatch?.positionSeconds, 11);
          expect(video.savedWatch?.ranges, [(0, 10)], reason: '85% of 12.4s');
        },
      );

      test('still opens when neither can be asked', () async {
        remote.extrasFail = true;

        final video = (await open()).reader!.video!;

        expect(video.requiredPercent, 0);
        expect(video.savedWatch, isNull);
      });

      test('its address is asked once, and again before it runs out', () async {
        final video = (await open()).reader!.video!.video;

        expect(
          await videos.videoUrl('song', video, VideoQuality.auto),
          'https://v.example/a/master.m3u8',
        );
        expect(
          await videos.videoUrl('song', video, VideoQuality.low),
          'https://v.example/a/240/index.m3u8',
        );
        expect(remote.linksAsked, ['song'], reason: 'one address, any quality');

        now = DateTime.utc(2026, 11, 29, 14, 50);
        remote.link = (
          url: 'https://v.example/b/master.m3u8',
          expiresAt: DateTime.utc(2026, 11, 29, 17),
        );
        expect(
          await videos.videoUrl('song', video, VideoQuality.auto),
          'https://v.example/b/master.m3u8',
        );
        expect(remote.linksAsked, ['song', 'song']);
      });

      test('an address that stopped playing is asked for anew', () async {
        final video = (await open()).reader!.video!.video;
        await videos.videoUrl('song', video, VideoQuality.auto);
        remote.link = (
          url: 'https://v.example/b/master.m3u8?key=1',
          expiresAt: DateTime.utc(2026, 11, 29, 17),
        );

        expect(
          await videos.videoUrl('song', video, VideoQuality.high, fresh: true),
          'https://v.example/b/720/index.m3u8?key=1',
        );
        expect(remote.linksAsked, ['song', 'song']);
      });

      test('an address shaped another way plays as it came', () async {
        final video = (await open()).reader!.video!.video;
        remote.link = (url: 'https://v.example/a/video.mp4', expiresAt: null);

        expect(
          await videos.videoUrl('song', video, VideoQuality.low),
          'https://v.example/a/video.mp4',
        );
      });

      test('with no address to be had, it is none', () async {
        final video = (await open()).reader!.video!.video;
        remote.offline = true;

        expect(await videos.videoUrl('song', video, VideoQuality.auto), isNull);
      });

      test('its watching goes through the sync, only the latest', () async {
        await open();
        remote.offline = true;
        await videos.sendWatch(
          'song',
          1,
          const WatchState(videoId: 'v', positionSeconds: 4, ranges: [(0, 5)]),
        );
        await videos.sendWatch(
          'song',
          1,
          const WatchState(
            videoId: 'v',
            positionSeconds: 9,
            ranges: [(0, 5), (3, 10)],
          ),
        );
        await settle();
        expect(remote.positions, isEmpty);

        remote.offline = false;
        await videos.sendSaved();
        await settle();

        expect(remote.watched, isEmpty, reason: 'no call of its own');
        expect(remote.positions.single, {
          'lessonVersionId': '01a22204-1390-74d2-9d57-9bd2f8c22b7c',
          'part': 'content',
          'itemId': null,
          'positionMs': 9000,
          // Ten different seconds of 12.4, counted once.
          'watchedPercent': 80,
          'savedAt': '2026-11-29T13:00:00.000Z',
        });
        expect(unsent(), isEmpty);
      });
    });

    test('with no connection it waits, and goes with its one id', () async {
      remote.offline = true;
      final first = await repository.completeLesson(finished);
      final again = await repository.completeLesson(finished);
      expect(first, isA<Err<LessonResult>>());
      expect(again, isA<Err<LessonResult>>());

      remote.offline = false;
      await repository.sendSaved();
      await settle();

      expect(remote.completed, hasLength(1), reason: 'kept once');
      final id = remote.completed.single['completionId'];

      final late = await repository.completeLesson(finished);
      expect(late, isA<Ok<LessonResult>>());
      expect(remote.completed.last['completionId'], id);
    });

    test('a spoken answer judged now leaves nothing to send', () async {
      final result = await repository.reviewSpoken(spoken);
      await settle();

      expect(result, isA<Ok<Evaluation>>());
      expect(remote.reviewed.single['answer'], {
        'text': 'I rest',
        'typed': false,
      });
      expect(remote.sent, isEmpty);
    });

    test('a spoken answer the server missed goes with the others', () async {
      remote.offline = true;
      final result = await repository.reviewSpoken(spoken);
      await settle();
      expect(result, isA<Err<Evaluation>>());
      expect(unsent(), hasLength(1));

      remote.offline = false;
      await repository.sendSaved();

      expect(remote.sent.single['questionVersionId'], spoken.questionId);
      expect(unsent(), isEmpty);
    });

    test('an answer is sent, then no longer kept', () async {
      await repository.saveAttempt(_attempt);
      await repository.sendSaved();

      final sent = remote.sent.single;
      expect(sent['questionVersionId'], 'q1');
      expect(sent['answer'], {'optionId': 'o2'});
      expect(sent['hintsUsed'], 1);
      expect(sent['clientCreatedAt'], endsWith('Z'));
      await settle();
      expect(unsent(), isEmpty);
    });

    test(
      'offline it stays, and goes later under the same attempt id',
      () async {
        remote.offline = true;
        await repository.saveAttempt(_attempt);
        await settle();
        expect(remote.sent, isEmpty);
        final kept = (unsent().single! as Map)['request'] as Map;

        remote.offline = false;
        await repository.sendSaved();

        expect(remote.sent.single['clientAttemptId'], kept['clientAttemptId']);
        expect(remote.sent.single['clientAttemptId'], isNotEmpty);
      },
    );

    test('answers go in order and survive a new start', () async {
      remote.offline = true;
      await repository.saveAttempt(_attempt);
      await repository.saveAttempt(
        const ExerciseAttempt(
          lessonId: 'les',
          lessonVersion: 3,
          questionId: 'q2',
          draft: ChoiceDraft('o1'),
          hinted: false,
        ),
      );
      await settle();

      remote.offline = false;
      await LessonRepositoryImpl(remote, settings: settings).sendSaved();

      expect(remote.sent.map((a) => a['questionVersionId']), ['q1', 'q2']);
      expect(remote.batches, hasLength(1), reason: 'together');
    });

    test('sending twice at once sends each answer once', () async {
      remote.offline = true;
      await repository.saveAttempt(_attempt);
      await settle();
      remote.offline = false;

      await Future.wait([repository.sendSaved(), repository.sendSaved()]);

      expect(remote.sent, hasLength(1));
    });

    test('a lesson keeps its place and hints, each on its own', () async {
      expect(repository.progress('les'), const ExerciseProgress());

      await repository.saveProgress(
        'les',
        const ExerciseProgress(done: {'q1'}, hinted: {'q2'}),
      );

      expect(
        LessonRepositoryImpl(remote, settings: settings).progress('les'),
        const ExerciseProgress(done: {'q1'}, hinted: {'q2'}),
      );
      expect(repository.progress('other'), const ExerciseProgress());
    });

    test('clearing a lesson leaves its unsent answers', () async {
      remote.offline = true;
      await repository.saveAttempt(_attempt);
      await repository.saveProgress(
        'les',
        const ExerciseProgress(done: {'q1'}),
      );
      await settle();

      await repository.clearProgress('les');
      expect(repository.progress('les'), const ExerciseProgress());

      remote.offline = false;
      await repository.sendSaved();
      expect(remote.sent, hasLength(1));
    });

    test('an unreadable store starts empty', () async {
      await settings.setLessonProgress('{not json');

      expect(repository.progress('les'), const ExerciseProgress());
      await repository.saveAttempt(_attempt);
      await settle();
      expect(remote.sent, hasLength(1));
    });

    test('leaving the account forgets its progress, not its answers', () async {
      remote.offline = true;
      await repository.saveAttempt(_attempt);
      await repository.saveProgress(
        'les',
        const ExerciseProgress(done: {'q1'}),
      );

      await settings.clearAccountData();

      expect(settings.lessonProgress, isNull);
      expect(unsent(), hasLength(1));
    });

    group('a lesson begun on another phone (D-137)', () {
      // `app_lesson_resume_answering`: the interactive video's first
      // question answered on another phone, under its run.
      const otherRun = '212565b3-e86b-42ef-a8a5-31a4623a9a88';
      const answeredThere = '01a22204-138a-7423-8bf5-f880a8600f47';
      const left = [
        '01a22204-138a-717f-b98a-ef8179a86b50',
        '01a22204-138a-77ed-b215-d891de1f9e44',
        '01a22204-138a-77af-add9-9c2b77da2693',
      ];
      late LessonRepositoryImpl here;

      Map<String, Object?> fixture(String name) =>
          asJsonMap(ApiClient.unwrap(apiFixture(name)));

      Map<String, Object?> resumed({
        String version = '01a22204-1390-74d2-9d57-9bd2f8c22b7c',
        List<String> answered = const [answeredThere],
      }) => {
        ...fixture('app_lesson_resume_answering'),
        'run': {
          'runId': otherRun,
          'lessonVersionId': version,
          'answeredQuestionVersionIds': answered,
        },
      };

      setUp(() {
        remote
          ..lesson = fixture('app_lesson_interactive_video')
          ..resumed = fixture('app_lesson_resume_answering');
        here = LessonRepositoryImpl(remote, settings: settings);
        addTearDown(here.dispose);
      });

      ExerciseAttempt answer(String question) => ExerciseAttempt(
        lessonId: 'song',
        lessonVersion: 1,
        questionId: question,
        draft: const ChoiceDraft('a'),
        hinted: false,
      );

      const end = LessonSummary(
        lessonId: 'song',
        lessonVersion: 1,
        rightFirstTime: 2,
        counted: 3,
        pending: 0,
        seconds: 60,
        outline: LessonOutline(),
      );

      /// As the session ends a lesson: its progress cleared
      /// (`ExerciseCubit`), then its end asked for (`LessonCompleteCubit`).
      Future<Result<LessonResult>> finish() async {
        await here.clearProgress('song');
        return here.completeLesson(end);
      }

      test('carries on from its first question left, under that '
          'phone\u2019s run', () async {
        await here.getLesson('song');

        expect(
          here.progress('song'),
          const ExerciseProgress(
            done: {answeredThere},
            uncounted: {answeredThere},
          ),
          reason: 'answered there: done, and counted neither way here',
        );
        await here.saveAttempt(answer(left.first));
        await settle();
        expect(remote.sent.single['runId'], otherRun);
        expect(
          here.onPhone('song').resume,
          const LessonResume(question: 2, share: 1 / 4),
        );
      });

      test('a lesson with no video asks where it stopped too', () async {
        remote.lesson = fixture('app_lesson_grammar');
        final versionId = remote.lesson.readString('versionId')!;
        final first = [
          for (final question in remote.lesson.readList('questions')!)
            (question! as Map)['versionId'] as String,
        ].first;
        remote.resumed = resumed(version: versionId, answered: [first]);

        await here.getLesson('real');

        expect(here.progress('real').done, {first});
      });

      test('its end counts by the server\u2019s best, the phone knowing '
          'only its own answers', () async {
        await here.getLesson('song');
        for (final question in left.take(2)) {
          await here.saveAttempt(answer(question));
        }
        await settle();
        remote.lessonBest = const {'song': (right: 3, counted: 4)};
        await here.saveAttempt(answer(left.last));
        await settle();

        final result = await finish();

        expect(
          (result as Ok<LessonResult>).value,
          const LessonResult(
            rightFirstTime: 3,
            counted: 4,
            seconds: 60,
            pending: 0,
          ),
        );
        expect(remote.sent.map((a) => a['runId']).toSet(), {otherRun});
      });

      test('with no best given, its end counts the phone\u2019s own', () async {
        await here.getLesson('song');
        for (final question in left) {
          await here.saveAttempt(answer(question));
        }
        await settle();

        final result = await finish();

        expect((result as Ok<LessonResult>).value.counted, 3);
        expect(result.value.rightFirstTime, 2);
      });

      test('ended with no connection, it takes the server\u2019s best '
          'when the end is asked again', () async {
        await here.getLesson('song');
        remote.offline = true;
        for (final question in left) {
          await here.saveAttempt(answer(question));
        }
        await settle();

        expect(await finish(), const Err<LessonResult>(NetworkFailure()));

        remote
          ..offline = false
          ..lessonBest = const {'song': (right: 3, counted: 4)};
        final again = await here.completeLesson(end);

        expect((again as Ok<LessonResult>).value.counted, 4);
        expect(again.value.rightFirstTime, 3);
        expect(remote.sent.map((a) => a['runId']).toSet(), {otherRun});
        expect(unsent(), isEmpty);
      });

      test('a best kept from the carried run doesn\u2019t count for the '
          'next run, this phone\u2019s own', () async {
        await here.getLesson('song');
        remote.lessonBest = const {'song': (right: 3, counted: 4)};
        for (final question in left) {
          await here.saveAttempt(answer(question));
        }
        await settle();
        // Its end never asked for: the learner starts the lesson again.
        await here.clearProgress('song');
        remote.lessonBest = const {};

        await here.saveAttempt(answer(answeredThere));
        await settle();
        final result = await here.completeLesson(end);

        expect((result as Ok<LessonResult>).value.counted, 3);
        expect(remote.sent.last['runId'], isNot(otherRun));
      });

      test('a lesson of this phone\u2019s own run keeps its own count, '
          'a best given or not', () async {
        remote.resumed = fixture('app_lesson_resume_watching');
        await here.getLesson('song');
        remote.lessonBest = const {'song': (right: 1, counted: 4)};
        for (final question in [answeredThere, ...left]) {
          await here.saveAttempt(answer(question));
        }
        await settle();

        final result = await finish();

        expect((result as Ok<LessonResult>).value.rightFirstTime, 2);
        expect(remote.sent.map((a) => a['runId']), isNot(contains(otherRun)));
      });

      test('a run of another version starts over', () async {
        remote.resumed = resumed(version: 'an-older-version');

        await here.getLesson('song');

        expect(here.progress('song').isEmpty, isTrue);
      });

      test('a run with every question answered starts over', () async {
        remote.resumed = resumed(answered: [answeredThere, ...left]);

        await here.getLesson('song');

        expect(here.progress('song').isEmpty, isTrue);
      });

      test('the phone\u2019s own copy comes first', () async {
        await here.saveProgress('song', ExerciseProgress(done: {left.first}));

        await here.getLesson('song');

        expect(here.progress('song').done, {left.first});
      });

      test('opens from its start when where it stopped can\u2019t be '
          'asked', () async {
        remote.extrasFail = true;

        await here.getLesson('song');

        expect(here.progress('song').isEmpty, isTrue);
      });

      test('once its questions are through, a new run is this '
          'phone\u2019s own', () async {
        await here.getLesson('song');
        await here.clearProgress('song');
        remote.resumed = const {};

        await here.saveAttempt(answer(answeredThere));
        await settle();

        expect(remote.sent.single['runId'], isNot(otherRun));
      });
    });

    group('each answer is its learner\u2019s (B-28)', () {
      const ahmad = AuthTokens(
        accessToken: 'a1',
        refreshToken: 'r1',
        userId: 'user-ahmad',
      );
      const sara = AuthTokens(
        accessToken: 'a2',
        refreshToken: 'r2',
        userId: 'user-sara',
      );
      const guest = AuthTokens(
        accessToken: 'a3',
        refreshToken: 'r3',
        kind: AccountKind.guest,
        userId: 'user-guest',
      );

      late AppSessionController session;
      late LessonRepositoryImpl phone;

      setUp(() async {
        session = _session(settings);
        phone = LessonRepositoryImpl(
          remote,
          settings: settings,
          userId: () => session.userId,
        );
        addTearDown(phone.dispose);
        session.onGuestLeft(phone.forgetAnswers);
      });

      test('options keep one order for a learner on any phone', () async {
        Future<List<String>> order(LessonRepositoryImpl phone) async {
          final lesson = (await phone.getLesson('les') as Ok<Lesson>).value;
          return [
            for (final one in lesson.exercises.whereType<ChoiceExercise>())
              for (final option in one.options) '${one.id}/${option.id}',
          ];
        }

        await session.signIn(ahmad);
        final here = await order(phone);
        SharedPreferences.setMockInitialValues({});
        final other = LessonRepositoryImpl(
          remote,
          settings: SettingsStorageService(
            await SharedPreferences.getInstance(),
          ),
          userId: () => session.userId,
        );
        addTearDown(other.dispose);

        expect(here, isNotEmpty);
        expect(await order(other), here);
      });

      Future<void> answerOffline() async {
        await phone.getLesson('les');
        remote.offline = true;
        await phone.saveAttempt(_attempt);
        await settle();
        remote.offline = false;
      }

      test(
        'signed out, they wait; another learner sends only theirs',
        () async {
          await session.signIn(ahmad);
          await answerOffline();
          await session.signOut();
          expect(unsent(), hasLength(1), reason: 'kept for Ahmad');

          await session.signIn(sara);
          await answerOffline();
          await phone.sendSaved();

          expect(remote.sent, hasLength(1), reason: 'Sara\u2019s alone');
          expect(unsent(), hasLength(1), reason: 'Ahmad\u2019s waits');

          await session.signOut();
          await session.signIn(ahmad);
          await phone.sendSaved();

          expect(remote.sent, hasLength(2));
          expect(unsent(), isEmpty);
        },
      );

      test('a session that ended keeps them for its next sign-in', () async {
        await session.signIn(ahmad);
        await answerOffline();

        await session.expire();
        await session.signIn(ahmad);
        await phone.sendSaved();

        expect(remote.sent, hasLength(1));
      });

      test('a guest who signs out leaves nothing behind', () async {
        await session.signIn(guest);
        await answerOffline();

        await session.signOut();

        expect(unsent(), isEmpty);
      });

      test('a guest whose session ended keeps them', () async {
        await session.signIn(guest);
        await answerOffline();

        await session.expire();

        expect(unsent(), hasLength(1));
      });

      test('an account the server deleted forgets its own only', () async {
        await session.signIn(ahmad);
        await answerOffline();
        await session.signOut();
        await session.signIn(sara);
        await answerOffline();
        remote.refuseOnce = const ApiException(
          statusCode: 404,
          code: 'user.not_found',
        );

        await phone.sendSaved();

        expect(unsent(), hasLength(1), reason: 'Ahmad\u2019s stays');
      });

      test(
        'an answer kept with the account\u2019s data moves to its own place',
        () async {
          await session.signIn(ahmad);
          final store = LessonStoreModel(
            unsent: [
              {
                'id': 'old',
                'kind': 'answer',
                'lessonId': 'les',
                'request': {'clientAttemptId': 'old'},
              },
            ],
          );
          await settings.setLessonProgress(jsonEncode(store.toJson()));

          await phone.sendSaved();

          expect(remote.sent.single['clientAttemptId'], 'old');
          expect(unsent(), isEmpty);
        },
      );
    });

    test('a guest who becomes a member keeps what was not sent', () async {
      remote.offline = true;
      await repository.saveAttempt(_attempt);
      await repository.saveProgress(
        'les',
        const ExerciseProgress(done: {'q1'}),
      );
      await settle();

      await _session(settings).upgrade(_memberTokens);

      expect(repository.progress('les').done, {'q1'});
      remote.offline = false;
      await repository.sendSaved();
      expect(remote.sent, hasLength(1));
    });

    test('another account starts with its own progress', () async {
      remote.offline = true;
      await repository.saveAttempt(_attempt);
      await repository.saveProgress(
        'les',
        const ExerciseProgress(done: {'q1'}),
      );
      await settle();

      await _session(settings).signIn(_memberTokens);

      expect(settings.lessonProgress, isNull);
      expect(unsent(), hasLength(1), reason: 'the answer waits for its owner');
    });

    test('a lesson comes in this phone\'s order, steady', () async {
      final one = await repository.getLesson('les');
      final two = await repository.getLesson('les');

      expect((one as Ok<Lesson>).value, (two as Ok<Lesson>).value);
    });

    group('offline', () {
      Future<Lesson> open(String id) async =>
          ((await repository.getLesson(id)) as Ok<Lesson>).value;

      test('a lesson opened before opens again', () async {
        final online = await open('les');

        remote.offline = true;

        expect(await open('les'), online);
      });

      test('it survives a new start', () async {
        final online = await open('les');
        remote.offline = true;

        final again = LessonRepositoryImpl(remote, settings: settings);

        expect(((await again.getLesson('les')) as Ok<Lesson>).value, online);
      });

      test('a lesson never opened is a network failure', () async {
        remote.offline = true;

        expect(
          await repository.getLesson('never'),
          isA<Err<Lesson>>().having(
            (e) => e.failure,
            'failure',
            isA<NetworkFailure>(),
          ),
        );
      });

      test('online, a lesson not started takes the newer version', () async {
        await open('les');
        remote.lesson = {...sampleLessonJson(), 'version': 2};

        expect((await open('les')).version, 2);
      });

      test('a lesson in progress carries on with its version', () async {
        await open('les');
        await repository.saveProgress(
          'les',
          const ExerciseProgress(done: {'q1'}),
        );
        remote.lesson = {...sampleLessonJson(), 'version': 2};

        expect((await open('les')).version, 1);
      });

      test('a server failure is not treated as offline', () async {
        await open('les');
        remote.failWith = const ApiException(statusCode: 404);

        expect(await repository.getLesson('les'), isA<Err<Lesson>>());
      });

      test('an unreadable cache is no cache', () async {
        await settings.setLessonCache('{not json');
        remote.offline = true;

        expect(await repository.getLesson('les'), isA<Err<Lesson>>());
      });

      test(
        'only the last few are kept, and none in progress is lost',
        () async {
          await open('first');
          await repository.saveProgress(
            'first',
            const ExerciseProgress(done: {'q1'}),
          );
          for (final id in ['a', 'b', 'c', 'd', 'e', 'f']) {
            await open(id);
          }

          final kept = (jsonDecode(settings.lessonCache!) as Map).keys;
          expect(kept, containsAll(['first', 'f', 'e']));
          expect(kept, isNot(contains('a')));
          expect(kept, hasLength(5));
        },
      );

      test('leaving the account forgets the lessons', () async {
        await open('les');

        await settings.clearAccountData();

        expect(settings.lessonCache, isNull);
      });
    });

    group('judging and reporting', () {
      const report = ExerciseReport(
        lessonId: 'les',
        lessonVersion: 3,
        questionId: 'q1',
        reason: ProblemReason.alsoRight,
        draft: ChoiceDraft('o2'),
      );

      test('a review goes with the attempt\'s own id', () async {
        remote.offline = true;
        final id = await repository.saveAttempt(_attempt);
        remote.offline = false;

        final result = await repository.reviewAttempt(_attempt, id);

        expect((result as Ok<bool>).value, isTrue);
        expect(remote.reviewed.single['attemptId'], id);
      });

      test('the server may say it is wrong', () async {
        remote.reviewSays = false;

        final result = await repository.reviewAttempt(_attempt, 'a');

        expect((result as Ok<bool>).value, isFalse);
      });

      test('no connection for a review is a failure', () async {
        remote.offline = true;

        expect(await repository.reviewAttempt(_attempt, 'a'), isA<Err<bool>>());
      });

      test('a report goes with its context', () async {
        await repository.saveReport(report);
        await repository.sendSaved();

        expect(reports.sent.single, {
          'clientReportId': isNotEmpty,
          'reason': 'answer_also_correct',
          'questionVersionId': 'q1',
          'answer': {'optionId': 'o2'},
        });
        expect(remote.sent, isEmpty);
      });
    });

    group('the sync', () {
      const second = ExerciseAttempt(
        lessonId: 'les',
        lessonVersion: 3,
        questionId: 'q2',
        draft: ChoiceDraft('o1'),
        hinted: false,
      );

      /// Two answers kept with no connection, then the connection back.
      Future<void> keepTwo() async {
        remote.offline = true;
        await repository.saveAttempt(_attempt);
        await repository.saveAttempt(second);
        await settle();
        remote.offline = false;
      }

      SyncResultModel result(
        Map<String, Object?> attempt,
        SyncStatus status, {
        bool? correct,
      }) => SyncResultModel(
        attemptId: attempt['clientAttemptId']! as String,
        status: status,
        correct: correct,
      );

      for (final status in SyncStatus.values) {
        test('${status.name} takes the answer off the phone', () async {
          remote.says = (attempt) => result(attempt, status);
          await keepTwo();

          final outcome = await repository.sendSaved();

          expect(outcome.waiting, isFalse);
          expect(remote.batches, hasLength(1));
          expect(unsent(), isEmpty);
        });
      }

      test('an answer the reply leaves out waits for another send', () async {
        remote.says = (attempt) => attempt['questionVersionId'] == 'q1'
            ? result(attempt, SyncStatus.accepted)
            : null;
        await keepTwo();

        final outcome = await repository.sendSaved();

        expect(outcome.waiting, isTrue);
        expect(remote.batches.map((b) => b.length), [2, 1]);
        expect(unsent(), hasLength(1));
      });

      test('a reply with no result stops the round, and keeps all', () async {
        remote.says = (_) => null;
        await keepTwo();

        final outcome = await repository.sendSaved();

        expect(outcome.waiting, isTrue);
        expect(remote.batches, hasLength(1));
        expect(unsent(), hasLength(2));
      });

      test('a server error keeps the batch as it is for later', () async {
        await keepTwo();
        remote.refuseOnce = const ApiException(
          statusCode: 503,
          retryAfter: Duration(seconds: 30),
        );

        final outcome = await repository.sendSaved();

        expect(outcome.waiting, isTrue);
        expect(outcome.retryAfter, const Duration(seconds: 30));
        expect(unsent(), hasLength(2));

        expect((await repository.sendSaved()).waiting, isFalse);
        expect(remote.batches.last, remote.batches.first);
        expect(unsent(), isEmpty);
      });

      test('no connection is a wait too', () async {
        remote.offline = true;
        await repository.saveAttempt(_attempt);

        expect((await repository.sendSaved()).waiting, isTrue);
      });

      test('an answer the request names is dropped, the rest sent', () async {
        await keepTwo();
        remote.refuseOnce = const ApiException(
          statusCode: 400,
          code: 'validation.failed',
          fields: ['attempts[0].clientCreatedAt'],
        );

        final outcome = await repository.sendSaved();

        expect(outcome.waiting, isFalse);
        expect(remote.batches.map((b) => b.length), [2, 1]);
        expect(remote.sent.single['questionVersionId'], 'q2');
        expect(unsent(), isEmpty);
      });

      test('a request refused as a whole is not sent again', () async {
        await keepTwo();
        remote.refuseOnce = const ApiException(
          statusCode: 400,
          code: 'validation.failed',
          fields: ['sentAt'],
        );

        final outcome = await repository.sendSaved();
        await repository.sendSaved();

        expect(outcome.waiting, isFalse, reason: 'another try can\u2019t help');
        expect(remote.batches, hasLength(1));
        expect(unsent(), hasLength(2), reason: 'no answer is thrown away');
      });

      test('too many at once go in halves', () async {
        await keepTwo();
        remote.refuseOnce = const ApiException(
          statusCode: 413,
          code: 'sync.batch_too_large',
        );

        await repository.sendSaved();

        expect(remote.batches.map((b) => b.length), [2, 1, 1]);
        expect(unsent(), isEmpty);
      });

      test('more than 200 go in batches, the oldest first', () async {
        final store = LessonStoreModel(
          unsent: [
            for (var i = 0; i < 450; i++)
              {
                'id': 'a$i',
                'kind': 'answer',
                'lessonId': 'les',
                'request': {'clientAttemptId': 'a$i'},
              },
          ],
        );
        await settings.setLessonProgress(jsonEncode(store.toJson()));

        await repository.sendSaved();

        expect(remote.batches.map((b) => b.length), [200, 200, 50]);
        expect(remote.sent.first['clientAttemptId'], 'a0');
        expect(remote.sent.last['clientAttemptId'], 'a449');
      });

      test('an answer kept before the sync existed is dropped', () async {
        final store = LessonStoreModel(
          unsent: [
            {
              'id': 'old',
              'kind': 'answer',
              'lessonId': 'les',
              'request': {'attemptId': 'old', 'questionId': 'q1'},
            },
          ],
        );
        await settings.setLessonProgress(jsonEncode(store.toJson()));

        await repository.sendSaved();

        expect(remote.batches, isEmpty);
        expect(unsent(), isEmpty);
      });

      test('an account the server deleted ends the session', () async {
        var gone = 0;
        final repository = LessonRepositoryImpl(
          remote,
          settings: settings,
          // As the session's end does.
          onAccountGone: () async {
            gone++;
            await settings.clearAccountData();
          },
        );
        addTearDown(repository.dispose);
        await keepTwo();
        remote.refuseOnce = const ApiException(
          statusCode: 404,
          code: 'user.not_found',
        );

        await repository.sendSaved();
        await repository.sendSaved();

        expect(gone, 1);
        expect(remote.batches, hasLength(1));
        expect(unsent(), isEmpty);
      });

      test('the server\u2019s marking replaces the phone\u2019s', () async {
        await repository.saveProgress(
          'les',
          const ExerciseProgress(done: {'q1', 'q2'}, right: {'q1'}),
        );
        remote.says = (attempt) => result(
          attempt,
          SyncStatus.accepted,
          correct: attempt['questionVersionId'] == 'q2',
        );
        final verdicts = <AttemptVerdict>[];
        final listening = repository.verdicts.listen(verdicts.add);
        addTearDown(listening.cancel);

        await keepTwo();
        await repository.sendSaved();
        await settle();

        expect(repository.progress('les').right, {'q2'});
        expect(verdicts, const [
          AttemptVerdict(lessonId: 'les', questionId: 'q1', correct: false),
          AttemptVerdict(lessonId: 'les', questionId: 'q2', correct: true),
        ]);
      });

      test('a lesson\u2019s answers share its run, and a new start has a new '
          'one', () async {
        await keepTwo();
        await repository.sendSaved();
        final first = remote.sent.map((a) => a['runId']).toSet();
        expect(first, hasLength(1));

        await LessonRepositoryImpl(
          remote,
          settings: settings,
        ).saveAttempt(_attempt);
        await settle();
        expect(remote.sent.last['runId'], first.single, reason: 'carried on');

        await repository.clearProgress('les');
        await repository.saveAttempt(_attempt);
        await settle();
        expect(remote.sent.last['runId'], isNot(first.single));
      });

      test('an answer the server has no shape for is not kept', () async {
        await repository.saveAttempt(
          const ExerciseAttempt(
            lessonId: 'les',
            lessonVersion: 3,
            // The mock's corrections have no ids to send.
            questionId: 'q15',
            draft: CorrectionDraft(tokenId: 't2', replacement: "doesn't"),
            hinted: false,
          ),
        );
        await settle();

        expect(remote.batches, isEmpty);
        expect(unsent(), isEmpty);
      });

      test('a sentence said goes as the places of its words heard, and one '
          'skipped as skipped', () async {
        for (final draft in <ExerciseDraft>[
          const SpeechDraft([true, false, true]),
          const SkippedDraft(),
        ]) {
          await repository.saveAttempt(
            ExerciseAttempt(
              lessonId: 'les',
              lessonVersion: 3,
              questionId: 'q9',
              draft: draft,
              hinted: false,
            ),
          );
        }
        await settle();

        expect(remote.sent.map((attempt) => attempt['answer']), [
          {
            'heard': [
              [0, 2],
            ],
          },
          {'skipped': true},
        ]);
      });

      test('a lesson never opened has no answer to keep', () async {
        await repository.saveAttempt(
          const ExerciseAttempt(
            lessonId: 'unknown',
            lessonVersion: 1,
            questionId: 'q1',
            draft: ChoiceDraft('o1'),
            hinted: false,
          ),
        );
        await settle();

        expect(remote.batches, isEmpty);
      });
    });

    test('a failed fetch is a failure, not a throw', () async {
      remote.offline = true;

      expect(await repository.getLesson('never'), isA<Err<Lesson>>());
    });
  });
}

final class _Files implements MediaClient {
  final asked = <String>[];

  @override
  Future<Uint8List> fetch(
    Uri uri, {
    void Function(int received)? onReceived,
  }) async {
    asked.add('$uri');
    return Uint8List(4);
  }
}
