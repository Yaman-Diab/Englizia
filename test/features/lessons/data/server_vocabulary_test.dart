import 'dart:convert';
import 'dart:io';

import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/kid_lesson.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';
import 'package:flutter_test/flutter_test.dart';

/// The server's vocabulary lesson (the backend's note N-1c), from what the
/// dev server answered for «كلمات المزرعة» (2026-12-01).

Map<String, Object?> _farm() => asJsonMap(
  ApiClient.unwrap(
    jsonDecode(
      File('test/fixtures/api/app_lesson_vocabulary.json').readAsStringSync(),
    ),
  ),
);

/// The lesson with its first card changed by [change].
Lesson _with(void Function(Map<String, Object?> item) change) {
  final json = _farm();
  change(asJsonMap(asJsonMap(json['content']).readList('items')!.first));
  return LessonModel(json).toEntity('seed');
}

void main() {
  test('its cards, in their order, and its questions', () {
    final lesson = LessonModel(_farm()).toEntity('seed');
    final words = lesson.vocabulary!.words;

    expect(words.map((word) => word.word), [
      'barn',
      'chicken',
      'feed',
      'field',
      'early',
      'busy',
    ]);
    expect(lesson.exercises.map((e) => e.runtimeType), [
      ImageChoiceExercise,
      ImageChoiceExercise,
      ListenChooseExercise,
      ListenChooseExercise,
      MatchingExercise,
      MatchingExercise,
    ]);
    // How the kids' screens would show it, read on a kids' track alone: a
    // card for each pictured word.
    expect(
      lesson.kids!.steps.whereType<KidWordStep>().map((s) => s.word.word),
      ['barn', 'chicken', 'feed', 'early', 'busy'],
    );
    expect(lesson.reader, isNull);
  });

  test('a card: its word, kind, meaning, picture, sound and example', () {
    final barn = LessonModel(_farm()).toEntity('seed').vocabulary!.words.first;

    expect(barn.id, '01a21920-a662-7b27-8983-04c0a7eaf158');
    expect(barn.kind, VocabKind.noun);
    expect(barn.arabic, 'حظيرة');
    expect(barn.imageUrl, endsWith('.webp'));
    expect(barn.audioUrl, endsWith('.mp3'));
    final example = barn.example!;
    expect(example.english, 'The cows sleep in the barn.');
    expect(example.arabic, 'تنام الأبقار في الحظيرة.');
    expect(example.audioUrl, endsWith('.mp3'));
    // «barn.», the sixth of what lies between the spaces.
    expect(example.highlighted, {'t5'});
    expect(example.tokens[5].text, 'barn.');
  });

  test('a card may lack its picture, and an example its sound', () {
    final words = LessonModel(_farm()).toEntity('seed').vocabulary!.words;

    expect(words.firstWhere((w) => w.word == 'field').imageUrl, isNull);
    final early = words.firstWhere((w) => w.word == 'early');
    expect(early.kind, VocabKind.adverb);
    expect(early.example!.audioUrl, isNull);
    expect(early.example!.arabic, isNotNull);
  });

  test('a card with no example, no sound, or an example untranslated', () {
    final bare = _with(
      (item) => item
        ..['example'] = null
        ..['wordAudioMediaId'] = null,
    ).vocabulary!.words.first;
    expect(bare.example, isNull);
    expect(bare.audioUrl, isNull);

    final untranslated = _with(
      (item) => asJsonMap(item['example'])['translationAr'] = null,
    ).vocabulary!.words.first;
    expect(untranslated.example!.arabic, isNull);
    expect(untranslated.example!.english, 'The cows sleep in the barn.');
  });

  test('every kind the server names has its badge; another has none', () {
    VocabKind? kind(String? pos) =>
        _with((item) => item['pos'] = pos).vocabulary!.words.first.kind;

    expect(
      [
        'noun',
        'verb',
        'adjective',
        'adverb',
        'preposition',
        'pronoun',
        'conjunction',
        'phrase',
      ].map(kind),
      VocabKind.values.toSet(),
    );
    expect(kind(null), isNull);
    expect(kind('interjection'), isNull);
  });

  test('a phrase of two words marks both', () {
    final example = _with(
      (item) => asJsonMap(item['example'])['highlight'] = [3, 5],
    ).vocabulary!.words.first.example!;

    expect(example.highlighted, {'t3', 't5'});
  });

  test('with no cards it can’t be read, and the page says so', () {
    final json = _farm();
    asJsonMap(json['content'])['items'] = const <Object?>[];

    expect(LessonModel(json).toEntity('seed').vocabulary, isNull);
  });
}
