import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/widgets/lesson_progress_bar.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/domain/entities/concept.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/pages/exercise_page.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/cheering_progress_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_concept_repository.dart';
import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

const _settled = Duration(seconds: 1);

/// «She ___ tea.», whose right answer is `yes`.
MultipleChoiceExercise _choice(int n) => MultipleChoiceExercise(
  id: 'q$n',
  instruction: 'اختر الكلمة المناسبة',
  before: 'She ',
  after: ' tea.',
  options: const [
    ExerciseOption(id: 'yes', text: 'drinks'),
    ExerciseOption(id: 'no', text: 'drink'),
  ],
  answerId: 'yes',
);

List<Exercise> _choices(int count) => [
  for (var n = 1; n <= count; n++) _choice(n),
];

const _pairs = [
  MatchPair(id: 'cat', meaning: 'قطة'),
  MatchPair(id: 'dog', meaning: 'كلب'),
];

const _matching = MatchingExercise(
  id: 'match',
  instruction: 'طابق',
  pairs: _pairs,
  meaningsShown: _pairs,
  wordsShown: _pairs,
  pictures: false,
);

const _repeat = RepeatSentenceExercise(
  id: 'repeat',
  instruction: 'كرّر الجملة',
  sentence: 'She drinks tea',
  audioUrl: '',
  passPercent: 60,
);

const _speak = SpeakAnswerExercise(
  id: 'speak',
  instruction: 'أجب عن السؤال',
  ask: 'What do you drink?',
);

void main() {
  setUpAll(initLocalizationForTests);

  late FakeLessonRepository lessons;

  setUp(() => lessons = FakeLessonRepository(exercises: _choices(8)));

  ExerciseCubit cubit({FakeConceptRepository? concepts}) {
    final subject = ExerciseCubit(
      lessons,
      FakeClipPlayer(),
      FakeConnectivityService(),
      FakeSoundPlayer(),
      lessonId: 'les',
      concepts: concepts,
      trackId: () => 'track_1',
    );
    addTearDown(subject.close);
    return subject;
  }

  Future<void> answer(ExerciseCubit subject, {required bool right}) async {
    subject.updateDraft(ChoiceDraft(right ? 'yes' : 'no'));
    await subject.check();
  }

  /// Answers one question after the other, and gives the run after each.
  Future<List<int>> play(ExerciseCubit subject, List<bool> answers) async {
    final runs = <int>[];
    for (final right in answers) {
      await answer(subject, right: right);
      runs.add(subject.state.rightInARow);
      await subject.next();
      expect(subject.state.rightInARow, runs.last, reason: 'moving on');
    }
    return runs;
  }

  group('the run of right answers', () {
    test('grows with each, lights up at three and stays lit', () async {
      final subject = cubit();
      await subject.start();
      final lit = <bool>[];
      for (var n = 1; n <= 5; n++) {
        await answer(subject, right: true);
        lit.add(subject.state.cheering);
        await subject.next();
      }

      expect(ExerciseState.cheerFrom, 3);
      expect(lit, [false, false, true, true, true]);
    });

    test('a wrong answer ends it at once, and it starts over', () async {
      final subject = cubit();
      await subject.start();

      expect(await play(subject, [true, true, true, false, true, true, true]), [
        1,
        2,
        3,
        0,
        1,
        2,
        3,
      ]);
    });

    test('never lights up when right and wrong take turns', () async {
      final subject = cubit();
      await subject.start();

      expect(
        await play(subject, [true, false, true, true, false, true, true]),
        [1, 0, 1, 2, 0, 1, 2],
      );
    });

    test('choosing, changing and checking again count once', () async {
      final subject = cubit();
      await subject.start();
      subject
        ..updateDraft(const ChoiceDraft('yes'))
        ..updateDraft(const ChoiceDraft('no'))
        ..updateDraft(const ChoiceDraft('yes'));
      expect(subject.state.rightInARow, 0, reason: 'nothing checked yet');

      await Future.wait([subject.check(), subject.check()]);
      await subject.check();
      subject.updateDraft(const ChoiceDraft('no'));
      await subject.check();

      expect(subject.state.rightInARow, 1);
      expect(lessons.attempts, hasLength(1));
    });

    test('is still lit at the lesson’s end', () async {
      lessons.exercises = _choices(3);
      final subject = cubit();
      await subject.start();
      await play(subject, [true, true, true]);

      expect(subject.state.finished, isTrue);
      expect(subject.state.cheering, isTrue);
    });

    test('starts from nothing when the lesson is opened again', () async {
      final first = cubit();
      await first.start();
      await play(first, [true, true, true]);

      final again = cubit();
      await again.start();
      expect(again.state.index, 3, reason: 'carries on');
      expect(again.state.rightInARow, 0);

      await first.start();
      expect(first.state.rightInARow, 0);
    });

    test('a matching with a mistake on the way ends it', () async {
      lessons.exercises = [..._choices(2), _matching];
      final subject = cubit();
      await subject.start();
      await play(subject, [true, true]);
      subject.updateDraft(
        const PairsDraft(total: 2, matched: {'cat', 'dog'}, mistakes: {'cat'}),
      );
      await subject.check();

      expect(subject.state.checked, isTrue);
      expect(subject.state.rightInARow, 0);
    });

    test('a sentence not heard well waits for the next try', () async {
      lessons.exercises = [..._choices(2), _repeat];
      final subject = cubit();
      await subject.start();
      await play(subject, [true, true]);

      for (var i = 0; i < 2; i++) {
        subject.updateDraft(const SpeechDraft([false, false, false]));
        await subject.check();
        expect(subject.state.rightInARow, 2);
        subject.retrySpeech();
      }
      subject.updateDraft(const SpeechDraft([true, true, true]));
      await subject.check();

      expect(subject.state.rightInARow, 3, reason: 'once, whatever the tries');
    });

    test('skipping neither adds to it nor ends it', () async {
      lessons.exercises = [..._choices(2), _repeat, _choice(3)];
      final subject = cubit();
      await subject.start();
      await play(subject, [true, true]);
      await subject.skipQuestion();
      expect(subject.state.rightInARow, 2);

      expect(await play(subject, [true]), [3]);
    });

    for (final (what, said, run) in [
      ('answered', const SpokenAnswered(), 3),
      ('off topic', const SpokenOffTopic(), 2),
      ('to be judged later', const ReviewLater(), 2),
      ('with none left today', const ReviewQuotaOut(), 2),
    ]) {
      test('the assistant’s word: $what', () async {
        lessons
          ..exercises = [..._choices(2), _speak]
          ..spokenReview = Ok(said);
        final subject = cubit();
        await subject.start();
        await play(subject, [true, true]);
        subject.updateDraft(const SpokenDraft('I drink tea', typed: true));
        final waiting = subject.stream.firstWhere(
          (state) => state.evaluation is ReviewPending,
        );
        await subject.check();
        expect((await waiting).rightInARow, 2, reason: 'not before its word');

        expect(subject.state.rightInARow, run);
      });
    }

    for (final (what, said, run) in <(String, Result<bool>, int)>[
      ('right', const Ok(true), 3),
      ('wrong', const Ok(false), 0),
      ('not judged', const Err(NetworkFailure()), 2),
    ]) {
      test('an order the server finds $what', () async {
        final order = sampleExercises().whereType<WordOrderExercise>().first;
        lessons
          ..exercises = [..._choices(2), order]
          ..review = said;
        final subject = cubit();
        await subject.start();
        await play(subject, [true, true]);
        subject.updateDraft(
          SequenceDraft([
            for (final word in 'the chickens Sara feeds before school'.split(
              ' ',
            ))
              order.bank.firstWhere((chip) => chip.text == word),
          ], needed: order.answerWords.length),
        );
        await subject.check();

        expect(lessons.reviews, hasLength(1));
        expect(subject.state.rightInARow, run);
      });
    }

    test('the server’s later marking changes nothing on the screen', () async {
      final subject = cubit();
      await subject.start();
      await play(subject, [true, true, true]);
      lessons.serverVerdicts.add(
        const AttemptVerdict(lessonId: 'les', questionId: 'q1', correct: false),
      );
      await pumpEventQueue();

      expect(subject.state.right, isNot(contains('q1')));
      expect(subject.state.cheering, isTrue);
    });

    test('a silent question wrong ends it too', () async {
      lessons.exercises = _choices(3);
      final subject = cubit(
        concepts: FakeConceptRepository(bank: mockConcepts())
          ..silent = [
            SilentQuestion(
              conceptId: 'c',
              trackId: 'track_1',
              question: _choice(9),
            ),
          ],
      );
      await subject.start();
      await play(subject, [true, true, true]);
      expect(subject.state.atSilent, isTrue);
      expect(subject.state.cheering, isTrue);

      await answer(subject, right: false);
      expect(subject.state.cheering, isFalse);
    });
  });

  group('the bar', () {
    Future<ExerciseCubit> pump(
      WidgetTester tester, {
      LayoutCase layout = const (
        locale: Locale('ar'),
        size: defaultViewport,
        themeMode: ThemeMode.light,
      ),
      bool reduce = false,
      ValueChanged<LessonSummary>? onFinished,
    }) async {
      final subject = cubit();
      await tester.pumpLocalized(
        MediaQuery(
          data: MediaQueryData(size: layout.size, disableAnimations: reduce),
          child: BlocProvider.value(
            value: subject,
            child: ExercisePage(
              onExit: () {},
              onFinished: onFinished ?? (_) {},
              onExplain: (_) {},
            ),
          ),
        ),
        locale: layout.locale,
        themeMode: layout.themeMode,
        size: layout.size,
      );
      await subject.start();
      await tester.settleEntrance(_settled);
      return subject;
    }

    Future<void> step(
      WidgetTester tester,
      ExerciseCubit subject, {
      required bool right,
      bool goOn = true,
    }) async {
      await answer(subject, right: right);
      await tester.settleEntrance(_settled);
      if (!goOn) return;
      await subject.next();
      await tester.settleFrames();
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(_settled);
    }

    final cheer = find.byType(CheeringProgressBar);
    final guide = find.descendant(of: cheer, matching: find.byType(Mascot));
    final bar = find.byType(LessonProgressBar);

    /// What is said under the bar, or null.
    String? said(WidgetTester tester) => switch (find
        .descendant(of: cheer, matching: find.byType(Text))
        .evaluate()
        .toList()) {
      [final only] => (only.widget as Text).textSpan!.toPlainText(),
      _ => null,
    };
    Finder words() => find.descendant(of: cheer, matching: find.byType(Text));
    MascotExpression face(WidgetTester tester) =>
        tester.widget<Mascot>(guide).expression;

    Color fill(WidgetTester tester) => tester
        .widgetList<DecoratedBox>(
          find.descendant(of: bar, matching: find.byType(DecoratedBox)),
        )
        .map((box) => (box.decoration as BoxDecoration).color!)
        // The line of light on it is see-through.
        .lastWhere((color) => color.a == 1);

    testLayouts('lights up, rides along and goes back', (tester, layout) async {
      final subject = await pump(tester, layout: layout);
      final colors = tester.element(bar).colors;
      final place = tester.getRect(bar);
      final below = tester.getRect(find.text('اختر الكلمة المناسبة'));

      await step(tester, subject, right: true);
      await step(tester, subject, right: true);
      expect(guide, findsNothing);
      expect(words(), findsNothing);
      expect(fill(tester), colors.primary.fill);

      await step(tester, subject, right: true, goOn: false);
      expect(guide, findsOneWidget);
      expect(words(), findsOneWidget);
      expect(
        said(tester),
        '${'lesson_in_a_row'.tr(args: ['3'])} · ${'lesson_cheer_1'.tr()}',
      );
      expect(fill(tester), colors.success.fill);
      expect(tester.getRect(bar), place, reason: 'the bar stays as it was');

      final before = tester.getCenter(guide).dx;
      await subject.next();
      await tester.settleFrames();
      final rtl = layout.locale.languageCode == 'ar';
      final tip = LessonProgressBar.tip(place.width, 3, 8);
      expect(
        tester.getCenter(guide).dx,
        moreOrLessEquals(rtl ? place.right - tip : place.left + tip),
        reason: 'over the end of the filled part',
      );
      expect(tester.getCenter(guide).dx, isNot(before));

      // Clear of the question, the buttons and each other.
      final line = tester.getRect(words());
      expect(line.top, greaterThanOrEqualTo(place.bottom));
      expect(line.bottom, lessThanOrEqualTo(below.top));
      expect(tester.getRect(guide).bottom, lessThanOrEqualTo(line.top));
      expect(line.left, greaterThanOrEqualTo(place.left));
      expect(line.right, lessThanOrEqualTo(place.right));
      expect(tester.getRect(find.text('اختر الكلمة المناسبة')), below);

      await step(tester, subject, right: false, goOn: false);
      await tester.settleFrames();
      expect(guide, findsNothing);
      expect(words(), findsNothing);
      expect(fill(tester), colors.primary.fill);
      expect(tester.getRect(bar), place);
      expect(tester.takeException(), isNull);
      await leave(tester);
    });

    testWidgets('comes and goes over some frames, not in one', (tester) async {
      final subject = await pump(tester);
      final colors = tester.element(bar).colors;
      for (var i = 0; i < 2; i++) {
        await step(tester, subject, right: true);
      }

      await answer(subject, right: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(guide, findsOneWidget);
      expect(
        fill(tester),
        isNot(anyOf(colors.primary.fill, colors.success.fill)),
      );
      await tester.settleEntrance(_settled);
      await subject.next();
      await tester.settleFrames();

      await answer(subject, right: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(face(tester), MascotExpression.understand, reason: 'then down');
      expect(
        fill(tester),
        isNot(anyOf(colors.primary.fill, colors.success.fill)),
      );
      await tester.settleFrames();
      expect(guide, findsNothing);
      await leave(tester);
    });

    testWidgets('says how many, and the guide answers each', (tester) async {
      lessons.exercises = _choices(13);
      final subject = await pump(tester);
      final faces = <MascotExpression>[];
      final lines = <String?>[];
      for (var n = 1; n <= 11; n++) {
        await step(tester, subject, right: true, goOn: false);
        if (n < 3) {
          expect(said(tester), isNull);
        } else {
          lines.add(said(tester));
          faces.add(face(tester));
          expect(said(tester), startsWith('$n على التوالي · '));
        }
        await subject.next();
        await tester.settleFrames();
        if (n >= 3) {
          expect(face(tester), MascotExpression.focused, reason: 'watching');
          expect(said(tester), lines.last, reason: 'stays while answering');
        }
      }

      expect({...faces}, hasLength(3));
      expect({for (final line in lines) line!.split(' · ').last}, hasLength(5));
      for (var i = 1; i < faces.length; i++) {
        expect(faces[i], isNot(faces[i - 1]), reason: 'a new face each time');
      }
      await leave(tester);
    });

    testWidgets('a screen reader hears it as a sentence', (tester) async {
      final semantics = tester.ensureSemantics();
      final subject = await pump(tester);
      for (var i = 0; i < 3; i++) {
        await step(tester, subject, right: true);
      }

      expect(
        find.bySemanticsLabel('3 إجابات صحيحة على التوالي. أنت رائع!'),
        findsOneWidget,
      );
      await leave(tester);
      semantics.dispose();
    });

    testWidgets('changes at once under reduce motion', (tester) async {
      final subject = await pump(tester, reduce: true);
      final colors = tester.element(bar).colors;
      for (var i = 0; i < 3; i++) {
        await answer(subject, right: true);
        await tester.pump();
        await tester.pump();
        if (i < 2) await subject.next();
      }

      expect(guide, findsOneWidget);
      expect(fill(tester), colors.success.fill);
      await leave(tester);
    });

    testWidgets('it keeps still while a question is answered', (tester) async {
      final subject = await pump(tester);
      for (var i = 0; i < 3; i++) {
        await step(tester, subject, right: true);
      }

      expect(guide, findsOneWidget);
      expect(tester.widget<Mascot>(guide).animate, isFalse);
      await leave(tester);
    });

    testWidgets('the praise keeps to its room in the largest text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final subject = cubit();
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: ExercisePage(
            onExit: () {},
            onFinished: (_) {},
            onExplain: (_) {},
          ),
        ),
        size: narrowViewport,
      );
      await subject.start();
      await tester.settleEntrance(_settled);
      for (var i = 0; i < 3; i++) {
        await step(tester, subject, right: true);
      }

      final line = tester.getRect(words());
      final place = tester.getRect(bar);
      expect(line.top, greaterThanOrEqualTo(place.bottom));
      expect(
        line.bottom,
        lessThanOrEqualTo(
          tester.getRect(find.text('اختر الكلمة المناسبة')).top,
        ),
      );
      expect(line.width, lessThanOrEqualTo(place.width));
      await leave(tester);
    });

    testWidgets('a lesson can end lit', (tester) async {
      lessons.exercises = _choices(3);
      LessonSummary? ended;
      final subject = await pump(tester, onFinished: (it) => ended = it);
      for (var i = 0; i < 3; i++) {
        await step(tester, subject, right: true);
      }

      expect(ended?.rightFirstTime, 3);
      expect(tester.takeException(), isNull);
      await leave(tester);
    });
  });
}
