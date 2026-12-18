import 'dart:convert';
import 'dart:io';

import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/kid_lesson.dart';
import 'package:flutter_test/flutter_test.dart';

/// The dev server's kids' track (`test/fixtures/api`).
Map<String, Object?> _data(String name) => asJsonMap(
  ApiClient.unwrap(
    jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync()),
  ),
);

Lesson _lesson(String name) => LessonModel(_data(name)).toEntity('seed');

/// Where the dev server keeps the media named [id].
String _media(Map<String, Object?> json, String id) =>
    json.readMap('media')!.readMap(id)!.readString('url')!;

void main() {
  group('a lesson of the server’s on the kids’ screens', () {
    test('the letter’s card, then each question, in their order', () {
      final json = _data('app_lesson_kids_letter');
      final lesson = _lesson('app_lesson_kids_letter');
      final kids = lesson.kids!;

      expect(kids.steps.map((s) => s.runtimeType), [
        KidLetterStep,
        KidQuestionStep,
        KidQuestionStep,
        KidQuestionStep,
        KidQuestionStep,
      ]);
      expect(
        kids.steps.whereType<KidQuestionStep>().map((s) => s.id),
        lesson.exercises.map((e) => e.id),
      );
      final letter = kids.steps.first as KidLetterStep;
      expect((letter.letter, letter.small), ('A', 'a'));
      expect(
        letter.audioUrl,
        _media(json, '01a274e4-9bc0-7c97-bffb-3ba5a55da1a8'),
      );
      expect(letter.videoUrl, isNull);
      expect(letter.words.map((w) => (w.word, w.lit)), [
        ('ant', (start: 0, length: 1)),
        ('apple', (start: 0, length: 1)),
      ]);
      expect(letter.words.every((w) => w.image.isNotEmpty), isTrue);
      expect(letter.words.every((w) => w.audioUrl != null), isTrue);
      // Its end pictures the letter's words; the guide has no recorded lines.
      expect(kids.words, letter.words);
      expect(kids.voice, const KidVoice());
    });

    test('a word’s card for each word, its «هذه تفاحة» said first', () {
      final json = _data('app_lesson_kids_words');
      final kids = _lesson('app_lesson_kids_words').kids!;
      final cards = kids.steps.whereType<KidWordStep>().toList();
      final items = asJsonMap(json['content']).readList('items')!;

      expect(cards, hasLength(items.length));
      expect(
        kids.steps.skip(cards.length),
        everyElement(isA<KidQuestionStep>()),
      );
      final first = asJsonMap(items.first);
      expect(cards.first.id, first['id']);
      expect(
        cards.first.instructionAudioUrl,
        _media(json, first.readString('introAudioMediaId')!),
      );
      expect(
        (cards.first.word.word, cards.first.word.arabic),
        ('apple', 'تفاحة'),
      );
      expect(
        cards.first.word.audioUrl,
        _media(json, first.readString('wordAudioMediaId')!),
      );
      expect(kids.words, [for (final card in cards) card.word]);
    });

    test('the story: a page for each sentence, a stretch of its one sound, '
        'its words timed from the page’s start', () {
      final json = _data('app_lesson_kids_story');
      final kids = _lesson('app_lesson_kids_story').kids!;
      final story = kids.steps.first as KidStoryStep;
      final sound = _media(json, '01a2160b-e0da-71ed-bef3-c16e12989f79');

      expect(story.pages.map((p) => p.sentence), [
        'This is my ball.',
        'It is on the chair.',
        'Now it is under the chair.',
        'Look! It is in the box.',
      ]);
      expect(story.pages.every((p) => p.audioUrl == sound), isTrue);
      final first = story.pages.first;
      expect(first.stretch, (
        from: const Duration(milliseconds: 300),
        to: const Duration(milliseconds: 2626),
      ));
      expect(first.words.map((w) => w.start.inMilliseconds), [
        0,
        594,
        1140,
        1816,
      ]);
      expect(first.marked, isEmpty);

      final second = story.pages[1];
      final on = second.markedFor('on')!;
      expect((on.arabic, on.image, on.audioUrl), ('على', second.image, sound));
      expect(on.stretch, (
        from: const Duration(milliseconds: 4267),
        to: const Duration(milliseconds: 4774),
      ));
      expect(second.markedFor('chair.'), isNull);
      expect(kids.steps.skip(1), everyElement(isA<KidQuestionStep>()));
      expect(kids.words, isEmpty);
    });

    test('the song: each sentence a line lit word by word, its still in '
        'the video’s place', () {
      final json = _data('app_lesson_kids_song');
      final lesson = _lesson('app_lesson_kids_song');
      final song = lesson.kids!.steps.first as KidSongStep;
      final sentences = json.readMap('content')!.readList('sentences')!;

      expect(song.videoUrl, isNull, reason: 'asked for as it plays');
      expect(song.videoLength, const Duration(milliseconds: 12444));
      expect(song.pictures, isEmpty);
      expect(
        song.poster,
        _media(
          json,
          json
              .readMap('content')!
              .readMap('media')!
              .readString('posterMediaId')!,
        ),
      );
      expect(song.lines, hasLength(sentences.length));
      expect(song.lines.first.map((w) => w.text), [
        'The',
        'sun',
        'is',
        'yellow.',
      ]);
      expect(song.lines.first.first.start, const Duration(milliseconds: 300));
      expect(song.lines[1].first.start, const Duration(milliseconds: 3311));
      expect(lesson.reader?.video, isNotNull, reason: 'the video it plays');
      expect(
        lesson.kids!.steps.skip(1).map((s) => s.id),
        lesson.exercises.map((e) => e.id),
      );
    });

    test('a rule’s card and a dialogue aren’t drawn there yet: their '
        'questions are', () {
      for (final name in [
        'app_lesson_kids_grammar',
        'app_lesson_kids_dialogue',
      ]) {
        final lesson = _lesson(name);

        expect(
          lesson.kids!.steps.map((s) => s.id),
          lesson.exercises.map((e) => e.id),
          reason: name,
        );
      }
    });

    test('a question the kids’ screens can’t ask is left out of them', () {
      final json = _data('app_lesson_kids_letter');
      final questions = json.readList('questions')!;
      asJsonMap(questions.first)['template'] = 'gap_typing';

      final kids = LessonModel(json).toEntity('seed').kids!;

      expect(
        kids.steps.map((s) => s.id),
        isNot(contains(asJsonMap(questions.first)['versionId'])),
      );
      expect(kids.steps.whereType<KidQuestionStep>(), hasLength(3));
    });

    test('a learner’s lesson is read as ever: an unpictured word has no '
        'card, a text with no pictures is no story', () {
      final words = _data('app_lesson_kids_words');
      final items = asJsonMap(words['content']).readList('items')!;
      asJsonMap(items.first)['imageMediaId'] = null;

      final lesson = LessonModel(words).toEntity('seed');
      expect(lesson.vocabulary!.words, hasLength(items.length));
      expect(
        lesson.kids!.steps.whereType<KidWordStep>(),
        hasLength(items.length - 1),
      );
      expect(lesson.kids!.words, hasLength(items.length - 1));

      final text = _lesson('app_lesson_interactive_text');
      expect(text.reader, isNotNull);
      expect(text.kids?.steps.whereType<KidStoryStep>() ?? const [], isEmpty);
    });

    test('with nothing they can show, none', () {
      final json = _data('app_lesson_kids_grammar')..['questions'] = const [];

      expect(LessonModel(json).toEntity('seed').kids, isNull);
    });
  });
}
