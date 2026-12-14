import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/features/lessons/domain/entities/concept.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/pages/exercise_page.dart';
import 'package:englizia/features/lessons/presentation/exercise/widgets/session/exercise_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_concept_repository.dart';
import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

extension on ExerciseCubit {
  void select(String id) => updateDraft(ChoiceDraft(id));
}

void main() {
  setUpAll(initLocalizationForTests);

  late FakeLessonRepository lessons;
  late FakeConceptRepository concepts;
  late SilentQuestion silent;
  String? track = 'track_1';

  setUp(() {
    lessons = FakeLessonRepository(exercises: sampleChoiceExercises());
    final bank = mockConcepts();
    silent = SilentQuestion(
      conceptId: bank.due[1].id,
      trackId: 'track_1',
      question: bank.due[1].question!,
    );
    concepts = FakeConceptRepository(bank: bank)..silent = [silent];
    track = 'track_1';
  });

  ExerciseCubit cubit() {
    final subject = ExerciseCubit(
      lessons,
      FakeClipPlayer(),
      FakeConnectivityService(),
      FakeSoundPlayer(),
      lessonId: 'les',
      concepts: concepts,
      trackId: () => track,
    );
    addTearDown(subject.close);
    return subject;
  }

  /// Answers each of the lesson's own questions, and moves on.
  Future<void> answerLesson(ExerciseCubit subject) async {
    while (!subject.state.finished && !subject.state.atSilent) {
      subject.select((subject.state.question! as ChoiceExercise).answerId);
      await subject.check();
      await subject.next();
    }
  }

  ChoiceExercise silentQuestion() => silent.question as ChoiceExercise;

  group('the mistake bank’s silent questions', () {
    test('come after the lesson’s own, once its bank was asked for', () async {
      final subject = cubit();
      await subject.start();
      final own = subject.state.questions.length;

      expect(concepts.fetches, 1, reason: 'asked for as the lesson opens');
      await answerLesson(subject);

      expect(subject.state.finished, isFalse);
      expect(subject.state.atSilent, isTrue);
      expect(subject.state.question, silent.question);
      expect(subject.state.questions, hasLength(own + 1));
      expect(subject.state.lessonCount, own);
      expect(subject.state.position, own, reason: 'the bar stays full');
    });

    test(
      'an answer goes to the bank, and counts nothing in the lesson',
      () async {
        final subject = cubit();
        await subject.start();
        await answerLesson(subject);
        final before = subject.summary;
        final attempts = lessons.attempts.length;

        subject.select(silentQuestion().answerId);
        await subject.check();

        expect(subject.state.evaluation?.correct, isTrue);
        expect(concepts.silentAnswers.single.$1, silent.conceptId);
        expect(concepts.silentAnswers.single.$2, isA<ChoiceDraft>());
        expect(lessons.attempts, hasLength(attempts), reason: 'not a lesson’s');
        expect(subject.summary.counted, before.counted);
        expect(subject.summary.rightFirstTime, before.rightFirstTime);

        await subject.next();
        expect(subject.state.finished, isTrue);
      },
    );

    test('skipped, it is left for another day', () async {
      final subject = cubit();
      await subject.start();
      await answerLesson(subject);

      await subject.skipQuestion();

      expect(subject.state.finished, isTrue);
      expect(concepts.silentAnswers, isEmpty);
      expect(subject.summary.counted, subject.state.lessonCount);
    });

    test('a report goes to the bank', () async {
      final subject = cubit();
      await subject.start();
      await answerLesson(subject);
      subject.updateDraft(const ChoiceDraft('a'));
      await subject.check();

      await subject.report(ProblemReason.question);

      expect(concepts.reports.single, (
        silent.conceptId,
        ProblemReason.question,
        const ChoiceDraft('a'),
      ));
      expect(lessons.reports, isEmpty);
    });

    test('none of another track, and none with no track known', () async {
      track = 'track_2';
      final other = cubit();
      await other.start();
      await answerLesson(other);
      expect(other.state.finished, isTrue);

      track = null;
      final none = cubit();
      await none.start();
      await answerLesson(none);
      expect(none.state.finished, isTrue);
    });

    test('«اشرح لي» is the lesson’s own questions’', () async {
      lessons.explainEnabled = true;
      final subject = cubit();
      await subject.start();
      expect(subject.state.explains, isTrue);

      await answerLesson(subject);

      expect(subject.state.explains, isFalse);
    });

    testWidgets('«أبلغ عن مشكلة» shows only where a report has somewhere '
        'to go', (tester) async {
      Future<void> pumpChecked({required bool reports}) async {
        lessons.canReport = reports;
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
        );
        await subject.start();
        subject.select((subject.state.question! as ChoiceExercise).answerId);
        await subject.check();
        await tester.settleEntrance(const Duration(seconds: 1));
      }

      await pumpChecked(reports: true);
      expect(find.byTooltip('lesson_report'.tr()), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));

      await pumpChecked(reports: false);
      expect(find.byTooltip('lesson_report'.tr()), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('the bar counts the lesson’s questions alone', (tester) async {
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
      await answerLesson(subject);
      await tester.settleEntrance(const Duration(seconds: 1));

      final bar = tester.widget<ExerciseTopBar>(find.byType(ExerciseTopBar));
      expect(bar.total, subject.state.lessonCount);
      expect(bar.position, subject.state.lessonCount);
      expect(tester.takeException(), isNull);
      await subject.stopAudio();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
