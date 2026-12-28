import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/audio/mic_cubit.dart';
import 'package:englizia/core/design_system/widgets/lesson_progress_bar.dart';
import 'package:englizia/core/design_system/widgets/question_scene.dart';
import 'package:englizia/core/design_system/widgets/spoken_line.dart';
import 'package:englizia/core/design_system/widgets/wave_bars.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/pages/exercise_page.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/feedback_sheet.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/mistakes_offer.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/shared/word_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

const _settled = Duration(seconds: 1);

/// What a question's screen does around the question: its scene, the guide's
/// words, the last question, the mistakes to go over, and a piece dragged.
void main() {
  setUpAll(initLocalizationForTests);

  late FakeLessonRepository lessons;
  late FakeClipPlayer player;
  late FakeSpeechListener speech;
  late ExerciseCubit onScreen;

  T first<T extends Exercise>() => sampleExercises().whereType<T>().first;

  final choice = first<MultipleChoiceExercise>();
  final wrongId = choice.options.firstWhere((o) => o.id != choice.answerId).id;

  MultipleChoiceExercise question(String id, {String? hint}) =>
      MultipleChoiceExercise(
        id: id,
        instruction: choice.instruction,
        before: choice.before,
        after: choice.after,
        options: choice.options,
        answerId: choice.answerId,
        hint: hint,
      );

  ExerciseCubit cubit(List<Exercise> exercises) {
    lessons = FakeLessonRepository(exercises: exercises);
    player = FakeClipPlayer();
    final subject = ExerciseCubit(
      lessons,
      player,
      FakeConnectivityService(),
      FakeSoundPlayer(),
      lessonId: 'les',
    );
    addTearDown(subject.close);
    return subject;
  }

  Future<void> answer(ExerciseCubit subject, {required bool right}) async {
    subject.updateDraft(ChoiceDraft(right ? choice.answerId : wrongId));
    await subject.check();
  }

  Future<ExerciseCubit> pump(
    WidgetTester tester,
    List<Exercise> exercises, {
    LayoutCase? layout,
    Size size = defaultViewport,
    bool screenReader = false,
    ValueChanged<LessonSummary>? onFinished,
  }) async {
    final subject = onScreen = cubit(exercises);
    speech = FakeSpeechListener();
    final mic = MicCubit(speech, FakeMicPermission());
    addTearDown(mic.close);
    await tester.pumpLocalized(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(accessibleNavigation: screenReader),
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: subject),
              BlocProvider.value(value: mic),
            ],
            child: ExercisePage(
              onExit: () {},
              onFinished: onFinished ?? (_) {},
              onExplain: (_) {},
            ),
          ),
        ),
      ),
      locale: layout?.locale ?? const Locale('ar'),
      size: layout?.size ?? size,
      themeMode: layout?.themeMode ?? ThemeMode.light,
    );
    await subject.start();
    await tester.settleEntrance(_settled);
    return subject;
  }

  Future<void> leave(WidgetTester tester) async {
    await onScreen.stopAudio();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(_settled);
  }

  /// Lets [time] pass in steps, as frames would.
  Future<void> pass(WidgetTester tester, Duration time) async {
    await tester.pump(time);
    await tester.settleEntrance(_settled);
  }

  String? said(WidgetTester tester) => tester
      .widgetList<SpokenLine>(find.byType(SpokenLine))
      .map((line) => line.text)
      .firstOrNull;

  group('the mistakes, before the end', () {
    test('a lesson all right ends with no offer', () async {
      final subject = cubit([question('a'), question('b')]);
      await subject.start();
      for (var i = 0; i < 2; i++) {
        await answer(subject, right: true);
        await subject.next();
      }

      expect(subject.state.finished, isTrue);
      expect(lessons.cleared, 1);
    });

    test('only what was wrong comes back, and nothing of it is sent or '
        'counted', () async {
      final subject = cubit([question('a'), question('b'), question('c')]);
      await subject.start();
      for (final right in [false, true, false]) {
        await answer(subject, right: right);
        await subject.next();
      }
      expect(subject.state.part, SittingPart.offer);
      expect(subject.state.question, isNull);
      expect(subject.state.mistakes.map((it) => it.id), ['a', 'c']);
      final sent = lessons.attempts.length;
      final counted = subject.state.right;
      final run = subject.state.rightInARow;

      await subject.reviewMistakes();
      expect(subject.state.question?.id, 'a');
      expect((subject.state.position, subject.state.total), (0, 2));
      await answer(subject, right: true);
      expect(subject.state.evaluation?.correct, isTrue);
      expect(subject.state.earned, isNull);
      await subject.next();
      expect(subject.state.question?.id, 'c');
      await answer(subject, right: false);
      await subject.next();

      expect(subject.state.finished, isTrue);
      expect(lessons.attempts, hasLength(sent));
      expect(subject.state.right, counted);
      expect(subject.state.rightInARow, run);
      expect(subject.summary.rightFirstTime, 1);
    });

    test('later goes to the end, once', () async {
      final subject = cubit([question('a')]);
      await subject.start();
      await answer(subject, right: false);
      await subject.next();
      expect(lessons.cleared, 0, reason: 'the lesson is still open');

      await subject.finish();
      await subject.finish();
      expect(subject.state.finished, isTrue);
      expect(lessons.cleared, 1);
    });

    testLayouts('the offer fits, says how many, and leads both ways', (
      tester,
      layout,
    ) async {
      var finished = 0;
      final subject = await pump(
        tester,
        [question('a')],
        layout: layout,
        onFinished: (_) => finished++,
      );
      await answer(subject, right: false);
      await subject.next();
      await tester.settleEntrance(_settled);
      expect(tester.takeException(), isNull);
      expect(find.byType(MistakesOffer), findsOneWidget);
      expect(find.text('lesson_mistakes_count'.plural(1)), findsOneWidget);

      await tester.tap(find.text('lesson_mistakes_now'.tr()));
      await tester.settleEntrance(_settled);
      expect(subject.state.reviewing, isTrue);
      expect(find.text('lesson_mistakes_label'.tr()), findsOneWidget);
      expect(finished, 0);

      // Leaving there is the lesson's end, not a lesson left.
      await tester.tap(find.byTooltip('lesson_exit'.tr()));
      await tester.settleEntrance(_settled);
      expect(finished, 1);
      expect(tester.takeException(), isNull);
      await leave(tester);
    });
  });

  group('the last question', () {
    testWidgets('says so once it is the last, and not before', (tester) async {
      final subject = await pump(tester, [question('a'), question('b')]);
      expect(find.text('lesson_last_question'.tr()), findsNothing);

      await answer(subject, right: true);
      await subject.next();
      await tester.settleEntrance(_settled);
      expect(find.text('lesson_last_question'.tr()), findsOneWidget);
      await leave(tester);
    });

    testWidgets('the bar never goes under its start on the way back', (
      tester,
    ) async {
      Widget bar(int position) =>
          Center(child: LessonProgressBar(position: position, total: 8));
      await tester.pumpLocalized(bar(8));
      await tester.pumpLocalized(bar(0));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('the guide on an answer', () {
    testWidgets('has a line for it, another for the next one', (tester) async {
      final subject = await pump(tester, [question('a'), question('b')]);
      final lines = <String?>[];
      for (var i = 0; i < 2; i++) {
        await answer(subject, right: true);
        await tester.settleEntrance(_settled);
        lines.add(said(tester));
        await subject.next();
        await tester.settleEntrance(_settled);
      }
      expect(lines, ['lesson_say_right_1'.tr(), 'lesson_say_right_2'.tr()]);
      await leave(tester);
    });

    testWidgets('a wrong one is told it is all right', (tester) async {
      final subject = await pump(tester, [question('a'), question('b')]);
      await answer(subject, right: false);
      await tester.settleEntrance(_settled);
      expect(
        find.descendant(
          of: find.byType(FeedbackSheet),
          matching: find.byType(SpokenLine),
        ),
        findsOneWidget,
      );
      expect(said(tester), 'lesson_say_wrong_1'.tr());
      await leave(tester);
    });
  });

  group('a learner gone still', () {
    testWidgets('hears a calm word, then of the hint, then nothing', (
      tester,
    ) async {
      await pump(tester, [question('a', hint: 'h'), question('b')]);
      await pass(tester, const Duration(seconds: 15));
      expect(said(tester), isNull);

      await pass(tester, const Duration(seconds: 5));
      expect(said(tester), 'lesson_still_1'.tr());

      await pass(tester, const Duration(seconds: 26));
      expect(said(tester), 'lesson_still_hint'.tr());

      await tester.tapAt(const Offset(5, 300));
      await tester.settleEntrance(_settled);
      expect(said(tester), isNull, reason: 'moving hushes it');
      await pass(tester, const Duration(minutes: 2));
      expect(said(tester), isNull, reason: 'twice a question at most');
      await leave(tester);
    });

    testWidgets('a touch starts the wait again', (tester) async {
      await pump(tester, [question('a'), question('b')]);
      await pass(tester, const Duration(seconds: 15));
      await tester.tapAt(const Offset(5, 300));
      await pass(tester, const Duration(seconds: 15));
      expect(said(tester), isNull);
      await pass(tester, const Duration(seconds: 6));
      expect(said(tester), isNotNull);
      await leave(tester);
    });

    testWidgets('is left alone once answered, and by a screen reader', (
      tester,
    ) async {
      final subject = await pump(tester, [question('a'), question('b')]);
      await answer(subject, right: true);
      await tester.settleEntrance(_settled);
      final verdict = said(tester);
      await pass(tester, const Duration(minutes: 1));
      expect(said(tester), verdict);
      await leave(tester);

      await pump(tester, [question('a'), question('b')], screenReader: true);
      await pass(tester, const Duration(minutes: 1));
      expect(said(tester), isNull);
      await leave(tester);
    });

    testWidgets('with no room for the guide, the word is under the bar', (
      tester,
    ) async {
      await pump(tester, [
        question('a'),
        question('b'),
      ], size: const Size(320, 480));
      await pass(tester, const Duration(seconds: 21));
      expect(said(tester), isNull);
      expect(find.text('lesson_still_1'.tr()), findsOneWidget);
      expect(tester.takeException(), isNull);
      await leave(tester);
    });
  });

  group('a piece held', () {
    Finder word(String text) => find.widgetWithText(WordChipButton, text);

    List<String> order(ExerciseCubit subject) =>
        (subject.state.draft! as SequenceDraft).chips
            .map((it) => it.text)
            .toList();

    Future<void> tapWord(WidgetTester tester, String text) async {
      await tester.tap(word(text).last);
      await tester.settleEntrance(_settled);
    }

    Future<TestGesture> hold(WidgetTester tester, Finder piece) async {
      final finger = await tester.startGesture(tester.getCenter(piece));
      await tester.pump(const Duration(milliseconds: 500));
      return finger;
    }

    testWidgets('goes where it is let go, before a word already there', (
      tester,
    ) async {
      final subject = await pump(tester, [
        first<WordOrderExercise>(),
        question('b'),
      ]);
      await tapWord(tester, 'feeds');
      await tapWord(tester, 'chickens');
      expect(order(subject), ['feeds', 'chickens']);

      final place = tester.getRect(word('feeds').first);
      final finger = await hold(tester, word('Sara').last);
      await finger.moveTo(place.centerLeft + const Offset(4, 0));
      await tester.pump(const Duration(milliseconds: 100));
      await finger.moveBy(const Offset(1, 0));
      await tester.settleEntrance(_settled);
      await finger.up();
      await tester.settleEntrance(_settled);

      expect(order(subject), ['Sara', 'feeds', 'chickens']);
      expect(tester.takeException(), isNull);
      await leave(tester);
    });

    testWidgets('let go away from the sentence, it goes back', (tester) async {
      final subject = await pump(tester, [
        first<WordOrderExercise>(),
        question('b'),
      ]);
      await tapWord(tester, 'feeds');
      final finger = await hold(tester, word('Sara').last);
      await finger.moveTo(const Offset(180, 90));
      await tester.pump(const Duration(milliseconds: 100));
      await finger.up();
      await tester.settleEntrance(_settled);

      expect(order(subject), ['feeds']);
      expect(tester.takeException(), isNull);
      await leave(tester);
    });
  });

  group('the scene', () {
    for (final exercise in sampleExercises()) {
      testLayouts('${exercise.runtimeType} ${exercise.id} fits', (
        tester,
        layout,
      ) async {
        await pump(tester, [exercise, question('end')], layout: layout);
        expect(tester.takeException(), isNull);
        await leave(tester);
      });
    }

    testWidgets('a tall phone has room for the guide, a short one not', (
      tester,
    ) async {
      SceneGuide guide() => tester
          .widget<SceneGuideScope>(find.byType(SceneGuideScope))
          .notifier!;
      await pump(tester, [question('a')], size: const Size(360, 760));
      expect(guide().shown, isTrue);
      await leave(tester);
      await pump(tester, [question('a')], size: const Size(320, 480));
      expect(guide().shown, isFalse);
      await leave(tester);
    });
  });

  testWidgets('speaking shows the time and the voice moving', (tester) async {
    await pump(tester, [first<RepeatSentenceExercise>(), question('b')]);
    expect(find.byType(VoiceWave), findsNothing);
    await tester.ensureVisible(find.byIcon(Icons.mic_rounded));
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.settleEntrance(_settled);
    expect(find.byType(VoiceWave), findsOneWidget);
    expect(find.byIcon(Icons.stop_rounded), findsWidgets);
    speech.finish();
    await tester.settleEntrance(_settled);
    expect(find.byType(VoiceWave), findsNothing);
    await leave(tester);
  });
}
