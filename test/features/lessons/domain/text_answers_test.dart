import 'dart:convert';
import 'dart:io';

import 'package:englizia/features/lessons/domain/services/text_answers.dart';
import 'package:flutter_test/flutter_test.dart';

/// The contract with the server (the backend's B-20): what its marker passes,
/// the phone's must pass, case by case, under the same ids.
void main() {
  final cases =
      jsonDecode(
            File(
              'test/fixtures/grading/text-answers.cases.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;

  test('the rules are the version this marker was written for', () {
    expect(cases['version'], 1);
  });

  group('normalize', () {
    for (final one in cases['normalize']! as List<Object?>) {
      final entry = one! as Map<String, Object?>;
      test('${entry['id']}', () {
        expect(normalizeAnswer(entry['text'] as String?), entry['normalized']);
      });
    }

    test('twice is once', () {
      for (final one in cases['normalize']! as List<Object?>) {
        final once = normalizeAnswer((one! as Map)['text'] as String?);
        expect(normalizeAnswer(once), once);
      }
    });

    test('an emoji is a space, and a joined pair its letters', () {
      expect(normalizeAnswer('ok 👍 then'), 'ok then');
      expect(normalizeAnswer('ﬁsh'), 'fish');
    });
  });

  group('match', () {
    for (final one in cases['match']! as List<Object?>) {
      final entry = one! as Map<String, Object?>;
      test('${entry['id']}', () {
        final expected = entry['expected']! as Map<String, Object?>;
        final typo = expected['typo'] as Map<String, Object?>?;

        final found = gradeText(
          entry['given'] as String?,
          (entry['accepted']! as List<Object?>).cast<String>(),
          entry['typoMinLetters'] as int?,
        );

        expect(found.correct, expected['correct']);
        expect(found.matchedIndex, expected['matchedIndex']);
        expect(
          found.typo == null
              ? null
              : {
                  'written': found.typo!.written,
                  'expected': found.typo!.expected,
                },
          typo,
        );
      });
    }
  });

  group('the readings of short forms (the document’s own examples)', () {
    test('each is written out, the first changing slowest', () {
      expect(readingsOf("he's here"), [
        "he's here",
        'he is here',
        'he has here',
      ]);
      expect(readingsOf('dont go'), ['dont go', 'do not go']);
      expect(readingsOf("i'd say he's"), [
        "i'd say he's",
        'i would say he is',
        'i would say he has',
        'i had say he is',
        'i had say he has',
      ]);
      expect(readingsOf("sara's cat"), ["sara's cat"]);
    });

    test('never more than 32 of one text', () {
      final many = List.filled(8, "he's").join(' ');
      expect(readingsOf(many), hasLength(32));
      expect(readingsOf(many).first, many);
    });
  });
}
