import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/pages/exercise_page.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/fill_choices_body.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/bodies/spelling_body.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/word_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

const _settled = Duration(seconds: 1);

/// A lesson as the server sent it.
List<Exercise> _server(String name) => LessonModel(
  (ApiClient.unwrap(
            jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync()),
          )
          as Map)
      .cast<String, Object?>(),
).toEntity('seed').exercises;

/// «A ___ B ___ C …» with [answers], and [extra] words beside them.
FillChoicesExercise _words(
  List<String> answers, {
  List<String> extra = const [],
  String id = 'words',
}) => FillChoicesExercise(
  id: id,
  instruction: 'أكمل الجملة',
  segments: [for (var i = 0; i <= answers.length; i++) ' and '],
  blanks: [for (final answer in answers) FillBlank(answer: answer)],
  bank: [
    for (final (i, text) in [...answers, ...extra].indexed)
      WordChip(id: '$id-$i', text: text),
  ],
);

SpellingExercise _letters(
  String word, {
  String extra = '',
  String id = 'letters',
}) => SpellingExercise(
  id: id,
  instruction: 'اكتب الكلمة',
  word: word,
  image: '',
  alt: '',
  bank: [
    for (final (i, text) in '$word$extra'.split('').indexed)
      WordChip(id: '$id-$i', text: text),
  ],
);

void main() {
  setUpAll(initLocalizationForTests);

  Future<ExerciseCubit> pump(
    WidgetTester tester,
    List<Exercise> exercises, {
    Locale locale = const Locale('ar'),
    Size size = defaultViewport,
    bool reduce = false,
  }) async {
    final subject = ExerciseCubit(
      FakeLessonRepository(exercises: exercises),
      FakeClipPlayer(),
      FakeConnectivityService(),
      FakeSoundPlayer(),
      lessonId: 'les',
    );
    addTearDown(subject.close);
    await tester.pumpLocalized(
      MediaQuery(
        data: MediaQueryData(size: size, disableAnimations: reduce),
        child: BlocProvider.value(
          value: subject,
          child: ExercisePage(
            onExit: () {},
            onFinished: (_) {},
            onExplain: (_) {},
          ),
        ),
      ),
      locale: locale,
      size: size,
    );
    await subject.start();
    await tester.settleEntrance(_settled);
    return subject;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.settleEntrance(_settled);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(_settled);
  }

  List<WordChip?> chips(ExerciseCubit subject, int count) =>
      switch (subject.state.draft) {
        SlotsDraft(:final chips) => chips,
        _ => List.filled(count, null),
      };

  /// The answer as read, «·» for an empty slot.
  String read(ExerciseCubit subject, int count) =>
      [for (final chip in chips(subject, count)) chip?.text ?? '·'].join(' ');

  /// The blanks, then the words under them.
  Finder blank(int number) => find
      .descendant(
        of: find.byType(FillChoicesBody),
        matching: find.byWidgetPredicate(
          (widget) => '${widget.runtimeType}' == '_BlankBox',
        ),
      )
      .at(number - 1);

  Finder place(int number) => find
      .descendant(
        of: find.byType(SpellingBody),
        matching: find.byWidgetPredicate(
          (widget) => '${widget.runtimeType}' == '_LetterPlace',
        ),
      )
      .at(number - 1);

  Finder key(int at) => find
      .descendant(
        of: find.byType(SpellingBody),
        matching: find.byWidgetPredicate(
          (widget) => '${widget.runtimeType}' == '_LetterKey',
        ),
      )
      .at(at);

  Finder word(String text) => find.widgetWithText(WordChipButton, text);

  Future<void> tap(WidgetTester tester, Finder at) async {
    await tester.tap(at);
    await settle(tester);
  }

  /// Every place [text] shows: its card, its blank, or in the air.
  int shown(String text) => find
      .byWidgetPredicate((widget) => widget is Text && widget.data == text)
      .evaluate()
      .where((element) {
        final hidden = element.findAncestorWidgetOfExactType<Opacity>();
        return hidden == null || hidden.opacity > 0;
      })
      .length;

  group('words', () {
    testWidgets('one placed moves to another empty blank in two taps', (
      tester,
    ) async {
      final subject = await pump(tester, [
        _words(['one', 'two', 'three']),
      ]);
      await tap(tester, word('one'));
      expect(read(subject, 3), 'one · ·');

      await tap(tester, blank(1));
      expect(read(subject, 3), '· · ·');
      expect(tester.widget<WordChipButton>(word('one')).chosen, isTrue);

      await tap(tester, blank(3));
      expect(read(subject, 3), '· · one');
      expect(shown('one'), 1);

      // The blank it left takes the next word.
      await tap(tester, word('two'));
      expect(read(subject, 3), 'two · one');
      await leave(tester);
    });

    testWidgets('two placed change places', (tester) async {
      final subject = await pump(tester, [
        _words(['one', 'two']),
      ]);
      await tap(tester, word('two'));
      await tap(tester, word('one'));
      expect(read(subject, 2), 'two one');

      await tap(tester, blank(1));
      await tap(tester, blank(2));
      expect(read(subject, 2), '· ·', reason: 'a full blank gives its word');
      await tap(tester, blank(1));
      expect(read(subject, 2), 'one ·');
      await tap(tester, word('two'));
      expect(read(subject, 2), 'one two');

      await subject.check();
      await settle(tester);
      expect(subject.state.evaluation?.correct, isTrue);
      await leave(tester);
    });

    testWidgets('taken back, it stays in the bank for as long as wanted', (
      tester,
    ) async {
      final subject = await pump(tester, [
        _words(['one', 'two'], extra: ['four']),
      ]);
      await tap(tester, word('one'));
      await tap(tester, blank(1));
      // The blank it came from only waits for a word.
      await tap(tester, blank(1));
      expect(read(subject, 2), '· ·');
      expect(word('one'), findsOneWidget);

      // Another word takes its place in hand's stead.
      await tap(tester, word('four'));
      expect(read(subject, 2), 'four ·');
      expect(tester.widget<WordChipButton>(word('one')).chosen, isFalse);
      await tap(tester, blank(2));
      expect(read(subject, 2), 'four ·');
      await leave(tester);
    });

    testWidgets('with one blank nothing is offered to move', (tester) async {
      final subject = await pump(tester, [
        _words(['one'], extra: ['two']),
      ]);
      await tap(tester, word('one'));
      await tap(tester, blank(1));
      expect(tester.widget<WordChipButton>(word('one')).chosen, isFalse);
      await tap(tester, word('two'));
      expect(read(subject, 1), 'two');
      await leave(tester);
    });

    testWidgets('a word of several stays one', (tester) async {
      final subject = await pump(tester, [
        _words(['has been', 'going']),
      ]);
      await tap(tester, word('has been'));
      await tap(tester, blank(1));
      await tap(tester, blank(2));
      final moved = chips(subject, 2)[1]!;
      expect((moved.id, moved.text), ('words-0', 'has been'));
      await leave(tester);
    });

    testWidgets('moved while in the air, it is drawn once and lands', (
      tester,
    ) async {
      final subject = await pump(tester, [
        _words(['one', 'two', 'three']),
      ]);
      Future<void> frames(int count) async {
        for (var i = 0; i < count; i++) {
          await tester.pump(const Duration(milliseconds: 30));
          expect(shown('one'), 1, reason: 'one card, one place');
        }
      }

      await tester.tap(word('one'));
      await tester.pump();
      await frames(2);
      await tester.tap(blank(1));
      await tester.pump();
      await frames(2);
      await tester.tap(blank(3));
      await tester.pump();
      await frames(20);

      expect(read(subject, 3), '· · one');
      expect(tester.takeException(), isNull);
      await leave(tester);
    });

    testWidgets('two taps in one frame lose nothing', (tester) async {
      final subject = await pump(tester, [
        _words(['one', 'two', 'three']),
      ]);
      await tester.tap(word('one'));
      await tester.tap(word('two'));
      await settle(tester);
      expect(read(subject, 3), 'one two ·');

      await tester.tap(word('three'));
      await tester.tap(word('three'), warnIfMissed: false);
      await settle(tester);
      expect(read(subject, 3), 'one two three');
      await leave(tester);
    });

    testWidgets('it says what a blank would take', (tester) async {
      await pump(tester, [
        _words(['one', 'two']),
      ]);
      await tap(tester, word('one'));
      await tap(tester, blank(1));
      expect(
        find.bySemanticsLabel(
          'lesson_slot_put'.tr(namedArgs: {'word': 'one', 'number': '2'}),
        ),
        findsOneWidget,
      );
      await leave(tester);
    }, semanticsEnabled: true);
  });

  group('letters', () {
    testWidgets('one placed moves to another empty place in two taps', (
      tester,
    ) async {
      final subject = await pump(tester, [_letters('barn')]);
      await tap(tester, key(1));
      expect(read(subject, 4), 'a · · ·');

      await tap(tester, place(1));
      await tap(tester, place(2));
      expect(read(subject, 4), '· a · ·');

      // What it left is the first empty place again.
      await tap(tester, key(0));
      expect(read(subject, 4), 'b a · ·');
      await leave(tester);
    });

    testWidgets('an empty place tapped takes the next letter, then goes on', (
      tester,
    ) async {
      final subject = await pump(tester, [_letters('barn')]);
      await tap(tester, place(3));
      expect(read(subject, 4), '· · · ·');
      await tap(tester, key(2));
      await tap(tester, key(3));
      expect(read(subject, 4), '· · r n');
      await tap(tester, key(0));
      await tap(tester, key(1));
      expect(read(subject, 4), 'b a r n');

      await subject.check();
      await settle(tester);
      expect(subject.state.evaluation?.correct, isTrue);
      await leave(tester);
    });

    testWidgets('letters taken off the end are written again in order', (
      tester,
    ) async {
      final subject = await pump(tester, [_letters('barn', extra: 'ed')]);
      for (final at in [0, 1, 4, 5]) {
        await tap(tester, key(at));
      }
      expect(read(subject, 4), 'b a e d');
      await tap(tester, place(3));
      await tap(tester, place(4));
      await tap(tester, key(2));
      await tap(tester, key(3));
      expect(read(subject, 4), 'b a r n');
      await leave(tester);
    });

    testWidgets('of two same letters each keeps its own key', (tester) async {
      final subject = await pump(tester, [_letters('egg')]);
      await tap(tester, key(2));
      await tap(tester, place(1));
      await tap(tester, place(3));
      expect(chips(subject, 3)[2]?.id, 'letters-2');
      await tap(tester, key(1));
      expect(chips(subject, 3).map((chip) => chip?.id), [
        'letters-1',
        null,
        'letters-2',
      ]);
      await leave(tester);
    });

    testWidgets('a tap that comes twice takes it back once', (tester) async {
      final subject = await pump(tester, [_letters('barn')]);
      await tap(tester, key(0));
      await tester.tap(place(1));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(place(1));
      await settle(tester);
      expect(read(subject, 4), '· · · ·');
      await leave(tester);
    });
  });

  testWidgets('checked, nothing moves; the next question starts clean', (
    tester,
  ) async {
    final subject = await pump(tester, [
      _words(['one', 'two'], id: 'first'),
      _words(['red', 'blue', 'green'], id: 'second'),
      _letters('cat', id: 'third'),
    ]);
    await tap(tester, word('two'));
    await tap(tester, word('one'));
    await subject.check();
    await settle(tester);
    expect(subject.state.evaluation, const SlotsEvaluation([false, false]));
    await tester.tap(blank(1), warnIfMissed: false);
    await settle(tester);
    expect(read(subject, 2), 'two one');

    await subject.next();
    await settle(tester);
    expect(read(subject, 3), '· · ·');
    // Nothing of the last question is in hand.
    await tap(tester, blank(3));
    expect(read(subject, 3), '· · ·');
    await tap(tester, word('green'));
    expect(read(subject, 3), '· · green');
    await leave(tester);
  });

  testWidgets('under reduce motion a move shows where it landed', (
    tester,
  ) async {
    final subject = await pump(tester, [
      _words(['one', 'two']),
    ], reduce: true);
    await tap(tester, word('one'));
    await tap(tester, blank(1));
    await tap(tester, blank(2));
    expect(read(subject, 2), '· one');
    expect(shown('one'), 1);
    await leave(tester);
  });

  group('whatever is tapped, however fast', () {
    final questions = <String, Exercise>{
      for (final name in [
        'app_lesson_grammar',
        'app_lesson_interactive_text',
        'app_lesson_spelling',
      ])
        for (final exercise in _server(name))
          if (exercise is FillChoicesExercise || exercise is SpellingExercise)
            '$name ${exercise.id}': exercise,
      'five words': _words(['a1', 'b2', 'c3', 'd4', 'e5'], extra: ['f6']),
      'a long word': _letters('elephants', extra: 'oe'),
    };

    test('the server sent both kinds', () {
      expect(
        questions.values.whereType<FillChoicesExercise>().length > 1,
        isTrue,
      );
      expect(questions.values.whereType<SpellingExercise>().length > 1, isTrue);
    });

    for (final MapEntry(key: name, value: exercise) in questions.entries) {
      testWidgets('nothing is lost or doubled: $name', (tester) async {
        final (count, bank) = switch (exercise) {
          FillChoicesExercise(:final blanks, :final bank) => (
            blanks.length,
            bank,
          ),
          SpellingExercise(:final word, :final bank) => (word.length, bank),
          _ => throw StateError('neither'),
        };
        final letters = exercise is SpellingExercise;
        final subject = await pump(tester, [exercise]);
        final random = math.Random(7);
        for (var i = 0; i < 120; i++) {
          final slot = random.nextInt(count) + 1;
          final at = random.nextInt(bank.length);
          final target = random.nextBool()
              ? (letters ? place(slot) : blank(slot))
              : letters
              ? key(at)
              : word(bank[at].text);
          if (target.evaluate().isEmpty) continue;
          await tester.tap(target.first, warnIfMissed: false);
          await tester.pump(Duration(milliseconds: random.nextInt(140)));

          final placed = [for (final chip in chips(subject, count)) ?chip];
          expect(chips(subject, count), hasLength(count));
          expect(placed.toSet(), hasLength(placed.length));
          expect(bank, containsAll(placed));
          expect(tester.takeException(), isNull);
        }
        await settle(tester);

        // What shows is the answer: each slot's own card, and the rest below.
        final now = chips(subject, count);
        for (final (i, chip) in now.indexed) {
          if (chip == null) continue;
          expect(
            find.descendant(
              of: letters ? place(i + 1) : blank(i + 1),
              matching: find.text(chip.text),
            ),
            findsOneWidget,
          );
        }
        if (!letters) {
          for (final text in {for (final chip in bank) chip.text}) {
            expect(shown(text), bank.where((chip) => chip.text == text).length);
          }
        }
        await leave(tester);
      });
    }
  });

  testLayouts('a word and a letter in hand fit', (tester, layout) async {
    for (final exercise in [
      _words(['one', 'two', 'three'], extra: ['something longer']),
      _letters('elephants', extra: 'oe'),
    ]) {
      await pump(tester, [exercise], locale: layout.locale, size: layout.size);
      final words = exercise is FillChoicesExercise;
      final bank = words ? tester.getRect(find.byType(WordBank)) : null;
      await tap(tester, words ? word('something longer') : key(0));
      await tap(tester, words ? blank(1) : place(1));
      expect(tester.takeException(), isNull);
      if (bank != null) expect(tester.getRect(find.byType(WordBank)), bank);
      await leave(tester);
    }
  });
}
