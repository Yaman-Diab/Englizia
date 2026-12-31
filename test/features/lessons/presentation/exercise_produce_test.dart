import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/audio/mic_cubit.dart';
import 'package:englizia/core/audio/mic_permission.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/design_system/widgets/app_button.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/presentation/exercise/cubit/exercise_cubit.dart';
import 'package:englizia/features/lessons/presentation/exercise/pages/exercise_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

const _settled = Duration(seconds: 1);

void main() {
  setUpAll(initLocalizationForTests);

  late FakeLessonRepository lessons;
  late FakeSpeechListener speech;
  late FakeMicPermission permission;
  late FakeSoundPlayer sounds;
  late MicCubit mic;
  late FakeCloudSpeechConsent consent;
  late List<Exercise> all;

  setUp(() {
    all = sampleExercises();
    lessons = FakeLessonRepository(exercises: all);
    speech = FakeSpeechListener();
    permission = FakeMicPermission();
    consent = FakeCloudSpeechConsent()..cloud = false;
    sounds = FakeSoundPlayer();
  });

  T first<T extends Exercise>() => all.whereType<T>().first;

  Future<ExerciseCubit> pump(
    WidgetTester tester, {
    required Exercise exercise,
    Exercise? then,
    Locale locale = const Locale('ar'),
    Size size = defaultViewport,
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    lessons.exercises = [exercise, ?then, all.first];
    final subject = ExerciseCubit(
      lessons,
      FakeClipPlayer(),
      FakeConnectivityService(),
      sounds,
      lessonId: 'les',
    );
    mic = MicCubit(speech, permission, cloudConsent: consent);
    addTearDown(subject.close);
    addTearDown(mic.close);
    await tester.pumpLocalized(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: subject),
          BlocProvider.value(value: mic),
        ],
        child: ExercisePage(
          onExit: () {},
          onFinished: (_) {},
          onExplain: (_) {},
        ),
      ),
      locale: locale,
      size: size,
      themeMode: themeMode,
    );
    await subject.start();
    await tester.settleEntrance(_settled);
    return subject;
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    // Clips that play by themselves end by their own timer.
    await tester.pump(const Duration(seconds: 5));
  }

  /// Says what [speech] was told to, through to the sheet.
  Future<void> say(WidgetTester tester, String words) async {
    speech.says = words;
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump();
    await tester.pump();
    speech.finish();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.settleEntrance(_settled);
  }

  group('repeating a sentence', () {
    test('a reader’s sentence plays as its stretch of the lesson’s '
        'sound', () async {
      final player = FakeClipPlayer();
      lessons.exercises = const [
        RepeatSentenceExercise(
          id: 'r',
          instruction: 'i',
          sentence: 'Her new school',
          audioUrl: 'https://example.com/lesson.mp3',
          passPercent: 70,
          audioFrom: Duration(milliseconds: 12911),
          audioTo: Duration(milliseconds: 17817),
        ),
      ];
      final subject = ExerciseCubit(
        lessons,
        player,
        FakeConnectivityService(),
        sounds,
        lessonId: 'les',
      );

      await subject.start();
      await Future<void>.delayed(Duration.zero);

      expect(player.loaded.single, 'https://example.com/lesson.mp3');
      expect(player.stretches.single, (
        const Duration(milliseconds: 12911),
        const Duration(milliseconds: 17817),
      ));
      await subject.close();
    });

    testWidgets('no check button: the end of the recording is the check', (
      tester,
    ) async {
      await pump(tester, exercise: first<RepeatSentenceExercise>());

      expect(find.text('lesson_check'.tr()), findsNothing);
      expect(find.text('lesson_mic_press'.tr()), findsOneWidget);
      await leave(tester);
    });

    testWidgets('heard enough: well done, sent, with the words counted', (
      tester,
    ) async {
      final subject = await pump(
        tester,
        exercise: first<RepeatSentenceExercise>(),
      );

      await say(tester, 'Sara feeds the chickens school');

      expect(subject.state.evaluation?.correct, isTrue);
      expect(find.text('lesson_fb_well_done'.tr()), findsOneWidget);
      expect(lessons.attempts.single.draft, isA<SpeechDraft>());
      expect(sounds.played, [AppSound.correct]);
      await leave(tester);
    });

    testWidgets('heard too little: neutral, nothing sent, and a new try', (
      tester,
    ) async {
      final subject = await pump(
        tester,
        exercise: first<RepeatSentenceExercise>(),
      );

      await say(tester, 'Sara school');

      expect(find.text('lesson_fb_try_title'.tr()), findsOneWidget);
      expect(find.text('lesson_fb_wrong'.tr()), findsNothing);
      expect(lessons.attempts, isEmpty);
      expect(sounds.played, isEmpty);
      expect(subject.state.done, isEmpty);

      await tester.tap(find.text('lesson_fb_try_again'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);
      await tester.settleEntrance(_settled);

      expect(subject.state.evaluation, isNull);
      expect(subject.state.draft, isNull);
      expect(mic.state.phase, MicPhase.idle);
      await leave(tester);
    });

    testWidgets('skipping moves on, counted nowhere, and told as '
        'skipped', (tester) async {
      final subject = await pump(
        tester,
        exercise: first<RepeatSentenceExercise>(),
      );
      await say(tester, 'Sara');

      await tester.tap(find.text('lesson_fb_skip'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);
      await tester.settleEntrance(_settled);

      expect(subject.state.index, 1);
      expect(lessons.attempts.single.draft, const SkippedDraft());
      expect(subject.state.uncounted, hasLength(1));
      await leave(tester);
    });

    testWidgets('a try lost on the way is not put on the voice', (
      tester,
    ) async {
      await pump(tester, exercise: first<RepeatSentenceExercise>());

      speech.lost = true;
      await say(tester, '');

      expect(find.text('lesson_mic_lost'.tr()), findsOneWidget);
      expect(find.text('lesson_mic_not_heard'.tr()), findsNothing);
      await leave(tester);
    });

    testWidgets('silence: not an attempt, and ready again', (tester) async {
      final subject = await pump(
        tester,
        exercise: first<RepeatSentenceExercise>(),
      );

      await say(tester, '');

      expect(find.text('lesson_mic_not_heard'.tr()), findsOneWidget);
      expect(subject.state.draft, isNull);
      expect(mic.state.phase, MicPhase.notHeard);
      await tester.tap(find.byIcon(Icons.mic_rounded));
      await tester.pump();
      await tester.pump();
      expect(mic.state.phase, MicPhase.listening);
      speech.finish();
      await tester.pump();
      await leave(tester);
    });

    testWidgets('a phone with no engine reads as not heard', (tester) async {
      await pump(tester, exercise: first<RepeatSentenceExercise>());
      speech.says = null;

      await tester.tap(find.byIcon(Icons.mic_rounded));
      await tester.pump();
      await tester.pump();
      speech.finish();
      await tester.pump();
      await tester.settleEntrance(_settled);

      expect(mic.state.phase, MicPhase.notHeard);
      await leave(tester);
    });

    testWidgets('the press that stops it ends the listening', (tester) async {
      await pump(tester, exercise: first<RepeatSentenceExercise>());
      await tester.tap(find.byIcon(Icons.mic_rounded));
      await tester.pump();
      await tester.pump();
      expect(mic.state.phase, MicPhase.listening);
      expect(find.text('lesson_mic_press'.tr()), findsNothing);

      await tester.pump(const Duration(seconds: 3));
      expect(mic.state.seconds, 3);
      expect(find.text('0:03'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.stop_rounded).last);
      await tester.pump();
      expect(speech.stops, 1);
      await tester.pump(const Duration(seconds: 2));
      await tester.settleEntrance(_settled);
      await leave(tester);
    });

    testWidgets('«لا أستطيع» skips the speech questions of this lesson only', (
      tester,
    ) async {
      final repeat = first<RepeatSentenceExercise>();
      final subject = await pump(tester, exercise: repeat, then: repeat);

      await tester.tap(find.text('lesson_mic_cant'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);

      expect(subject.state.question, all.first);
      // Each is told to the server as skipped, which completes the lesson
      // by an answer to every question.
      expect(lessons.attempts, isNotEmpty);
      expect(lessons.attempts.map((attempt) => attempt.draft).toSet(), {
        const SkippedDraft(),
      });
      expect(lessons.attempts.map((attempt) => attempt.questionId).toSet(), {
        repeat.id,
      });
      expect(lessons.saved['les']?.done, {repeat.id});
      expect(subject.state.uncounted, {repeat.id});
      await leave(tester);
    });

    group('the cloud\'s speech to text', () {
      const target = SpeechTarget.question(
        lessonVersionId: 'v1',
        questionVersionId: 'q1',
      );

      testWidgets('asks once before the first try it would hear', (
        tester,
      ) async {
        consent.cloud = true;
        lessons.target = target;
        await pump(tester, exercise: first<RepeatSentenceExercise>());

        await tester.tap(find.byIcon(Icons.mic_rounded));
        await tester.pump();
        await tester.settleEntrance(_settled);
        expect(find.text('cloud_speech_title'.tr()), findsOneWidget);
        expect(speech.targets, isEmpty);

        await tester.tap(find.text('cloud_speech_yes'.tr()));
        await tester.pump();
        await tester.settleEntrance(_settled);

        expect(consent.answers, [true]);
        expect(speech.targets, [target]);
        speech.finish();
        await tester.pump();
        await leave(tester);
      });

      testWidgets('closed with no answer, the phone hears this try', (
        tester,
      ) async {
        consent.cloud = true;
        lessons.target = target;
        await pump(tester, exercise: first<RepeatSentenceExercise>());
        await tester.tap(find.byIcon(Icons.mic_rounded));
        await tester.pump();
        await tester.settleEntrance(_settled);

        await tester.tapAt(const Offset(20, 40));
        await tester.pump();
        await tester.settleEntrance(_settled);

        expect(consent.answers, isEmpty);
        expect(mic.state.phase, MicPhase.listening);
        speech.finish();
        await tester.pump();
        await leave(tester);
      });
    });

    group('the permission', () {
      testWidgets('the first time, why comes first, then the system', (
        tester,
      ) async {
        permission.access = MicAccess.notAsked;
        await pump(tester, exercise: first<RepeatSentenceExercise>());

        await tester.tap(find.byIcon(Icons.mic_rounded));
        await tester.pump();
        await tester.settleEntrance(_settled);
        expect(find.text('lesson_mic_why_title'.tr()), findsOneWidget);
        expect(permission.requests, 0);

        await tester.tap(find.text('lesson_mic_why_continue'.tr()));
        await tester.pump();
        await tester.settleEntrance(_settled);

        expect(permission.requests, 1);
        expect(mic.state.phase, MicPhase.listening);
        speech.finish();
        await tester.pump();
        await leave(tester);
      });

      testWidgets('the scrim asks nothing', (tester) async {
        permission.access = MicAccess.notAsked;
        await pump(tester, exercise: first<RepeatSentenceExercise>());
        await tester.tap(find.byIcon(Icons.mic_rounded));
        await tester.pump();
        await tester.settleEntrance(_settled);

        await tester.tapAt(const Offset(20, 40));
        await tester.pump();
        await tester.settleEntrance(_settled);

        expect(permission.requests, 0);
        expect(mic.state.phase, MicPhase.idle);
        await leave(tester);
      });

      testWidgets('refused: the card, the settings and a way past', (
        tester,
      ) async {
        permission
          ..access = MicAccess.notAsked
          ..answer = MicAccess.denied;
        final subject = await pump(
          tester,
          exercise: first<RepeatSentenceExercise>(),
        );
        await tester.tap(find.byIcon(Icons.mic_rounded));
        await tester.pump();
        await tester.settleEntrance(_settled);
        await tester.tap(find.text('lesson_mic_why_continue'.tr()));
        await tester.pump();
        await tester.settleEntrance(_settled);

        expect(find.text('lesson_mic_denied'.tr()), findsOneWidget);

        await tester.tap(find.text('lesson_mic_open_settings'.tr()));
        await tester.pump();
        expect(permission.settingsOpened, 1);

        await tester.tap(find.text('lesson_mic_skip_speech'.tr()));
        await tester.pump();
        await tester.settleEntrance(_settled);
        expect(subject.state.speechOff, isTrue);
        expect(subject.state.index, 1);
        await leave(tester);
      });

      testWidgets('already refused: straight to the card', (tester) async {
        permission.access = MicAccess.denied;
        await pump(tester, exercise: first<RepeatSentenceExercise>());

        await tester.tap(find.byIcon(Icons.mic_rounded));
        await tester.pump();
        await tester.settleEntrance(_settled);

        expect(find.text('lesson_mic_why_title'.tr()), findsNothing);
        expect(find.text('lesson_mic_denied'.tr()), findsOneWidget);
        await leave(tester);
      });

      test('allowed in the settings, the microphone comes back', () async {
        permission.access = MicAccess.denied;
        final cubit = MicCubit(speech, permission)..showDenied();
        addTearDown(cubit.close);

        await cubit.recheck();
        expect(cubit.state.phase, MicPhase.denied);

        permission.access = MicAccess.granted;
        await cubit.recheck();
        expect(cubit.state.phase, MicPhase.idle);
      });
    });
  });

  group('writing what you hear', () {
    Future<ExerciseCubit> typed(WidgetTester tester, String text) async {
      final subject = await pump(
        tester,
        exercise: first<ListenWriteExercise>(),
      );
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      return subject;
    }

    Future<void> check(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(AppButton, 'lesson_check'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);
    }

    testWidgets('checking waits for something written', (tester) async {
      final subject = await typed(tester, '   ');

      expect(subject.state.canCheck, isFalse);
      await leave(tester);
    });

    testWidgets('the keyboard helps with nothing', (tester) async {
      await pump(tester, exercise: first<ListenWriteExercise>());

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.textCapitalization, TextCapitalization.none);
      await leave(tester);
    });

    testWidgets('a letter out in a long word is right, with a note', (
      tester,
    ) async {
      final subject = await typed(tester, 'We usually eat diner at seven');

      await check(tester);

      expect(subject.state.evaluation?.correct, isTrue);
      expect(find.text('lesson_fb_spelling'.tr()), findsOneWidget);
      await leave(tester);
    });

    testWidgets('another accepted form is right, and the first is shown', (
      tester,
    ) async {
      await typed(tester, 'we usually eat dinner at 7');

      await check(tester);

      expect(find.text('lesson_fb_other_form'.tr()), findsOneWidget);
      await leave(tester);
    });

    testWidgets('wrong: the right sentence', (tester) async {
      final subject = await typed(tester, 'We eat at seven');

      await check(tester);

      expect(subject.state.evaluation?.correct, isFalse);
      expect(find.text('lesson_fb_right_answer'.tr()), findsOneWidget);
      await leave(tester);
    });

    testWidgets('locked once checked', (tester) async {
      await typed(tester, 'We eat at seven');
      await check(tester);

      expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
      await leave(tester);
    });
  });

  group('typing into the blank', () {
    testWidgets('the keyboard opens by itself, and Enter checks', (
      tester,
    ) async {
      final subject = await pump(tester, exercise: first<FillTypedExercise>());

      expect(find.textContaining('(go)'), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.focusNode?.hasFocus, isTrue);

      await tester.enterText(find.byType(TextField), 'goes');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.settleEntrance(_settled);

      expect(subject.state.evaluation?.correct, isTrue);
      expect(field.focusNode?.hasFocus, isFalse);
      await leave(tester);
    });

    testWidgets('a letter out is wrong here: it is the rule itself', (
      tester,
    ) async {
      final subject = await pump(tester, exercise: first<FillTypedExercise>());

      await tester.enterText(find.byType(TextField), 'gos');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.settleEntrance(_settled);

      expect(subject.state.evaluation?.correct, isFalse);
      await leave(tester);
    });

    testWidgets('nothing typed, Enter does nothing', (tester) async {
      final subject = await pump(tester, exercise: first<FillTypedExercise>());

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(subject.state.checked, isFalse);
      await leave(tester);
    });
  });

  group('how much may be typed into the blank', () {
    FillTypedExercise blank(
      String id,
      List<String> accepted, {
      int? typoMinLetters,
    }) => FillTypedExercise(
      id: id,
      instruction: 'اكتب الفعل بالشكل الصحيح',
      accepted: accepted,
      typoMinLetters: typoMinLetters,
      before: 'She',
      after: 'every day.',
      baseWord: '(verb)',
    );

    final field = find.byType(TextField);

    String typed(WidgetTester tester) =>
        tester.widget<TextField>(field).controller!.text;

    Future<void> enter(WidgetTester tester) async {
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.settleEntrance(_settled);
    }

    testWidgets('all of the answer, and not a letter more', (tester) async {
      final subject = await pump(tester, exercise: blank('a', ['goes']));

      await tester.enterText(field, 'goes');
      expect(typed(tester), 'goes');
      await tester.pump();
      final width = tester.getSize(field).width;

      await tester.enterText(field, 'goess');
      await tester.pump();
      expect(typed(tester), 'goes');
      expect(subject.state.draft, const TextDraft('goes'));
      expect(tester.getSize(field).width, width);

      await enter(tester);
      expect(subject.state.evaluation?.correct, isTrue);
      await leave(tester);
    });

    testWidgets('letters taken back leave their room', (tester) async {
      final subject = await pump(tester, exercise: blank('a', ['goes']));

      await tester.enterText(field, 'gose');
      await tester.enterText(field, 'go');
      expect(typed(tester), 'go');
      await tester.enterText(field, 'goes');
      expect(typed(tester), 'goes');
      await enter(tester);
      expect(subject.state.evaluation?.correct, isTrue);
      await leave(tester);
    });

    testWidgets('pasted text is cut, and idle spaces take no room', (
      tester,
    ) async {
      await pump(tester, exercise: blank('a', ['is going']));

      await tester.enterText(field, 'is going to school');
      expect(typed(tester), 'is going');
      await tester.enterText(field, '');
      await tester.enterText(field, '  is   going');
      expect(typed(tester), 'is going');
      await leave(tester);
    });

    testWidgets('a short form can be written out', (tester) async {
      final subject = await pump(tester, exercise: blank('a', ["didn't go"]));

      await tester.enterText(field, 'did not go');
      expect(typed(tester), 'did not go');
      await enter(tester);
      expect(subject.state.evaluation?.correct, isTrue);
      await leave(tester);
    });

    testWidgets('each question has its own, and starts empty', (tester) async {
      final subject = await pump(
        tester,
        exercise: blank('a', ['goes']),
        then: blank('b', ['was studying']),
      );
      await tester.enterText(field, 'goes');
      await enter(tester);

      await subject.next();
      await tester.pump();
      await tester.settleEntrance(_settled);
      expect(subject.state.question?.id, 'b');
      expect(typed(tester), isEmpty);
      expect(subject.state.canCheck, isFalse);

      await tester.enterText(field, 'was studying');
      expect(typed(tester), 'was studying');
      await tester.enterText(field, 'was studyingg');
      expect(typed(tester), 'was studying');
      await leave(tester);
    });

    testWidgets('an incomplete answer is checked, spaces alone are not', (
      tester,
    ) async {
      final subject = await pump(tester, exercise: blank('a', ['goes']));

      await tester.enterText(field, '   ');
      await enter(tester);
      expect(subject.state.checked, isFalse);

      await tester.enterText(field, 'go');
      await enter(tester);
      expect(subject.state.evaluation?.correct, isFalse);
      await leave(tester);
    });

    testWidgets('after a wrong answer the same question starts afresh', (
      tester,
    ) async {
      final exercise = blank('a', ['goes']);
      final subject = await pump(tester, exercise: exercise);
      await tester.enterText(field, 'gone');
      await enter(tester);
      expect(subject.state.evaluation?.correct, isFalse);
      await leave(tester);

      // The lesson done again: nothing kept of the first run.
      lessons = FakeLessonRepository(exercises: all);
      final again = await pump(tester, exercise: exercise);
      expect(typed(tester), isEmpty);
      await tester.enterText(field, 'goess');
      expect(typed(tester), 'goes');
      await enter(tester);
      expect(again.state.evaluation?.correct, isTrue);
      await leave(tester);
    });

    testWidgets('Arabic letters count as English ones do', (tester) async {
      await pump(tester, exercise: blank('a', ['goes']));

      await tester.enterText(field, 'يذهبون');
      expect(typed(tester), 'يذهب');
      await leave(tester);
    });

    test('a question sent without its answer takes what the server does', () {
      expect(blank('a', ['?']).maxLetters, 200);
    });

    test('or what the server says of it (N-42)', () {
      const said = FillTypedExercise(
        id: 'a',
        instruction: '',
        accepted: ['?'],
        before: '',
        after: '',
        baseWord: '',
        mostLetters: 24,
      );
      expect(said.maxLetters, 24);
    });
  });

  group('ordering sentences', () {
    Future<void> place(WidgetTester tester, String text) async {
      await tester.tap(find.text(text).last);
      await tester.pump();
      await tester.settleEntrance(_settled);
    }

    testWidgets('a sentence goes to the first empty place, and back', (
      tester,
    ) async {
      final sounds = hearSounds();
      final exercise = first<SentenceOrderExercise>();
      final subject = await pump(tester, exercise: exercise);

      await place(tester, exercise.sentences.first);
      final slots = subject.state.draft! as SlotsDraft;
      expect(slots.chips.first?.text, exercise.sentences.first);
      expect(sounds.played, [AppSound.tap]);

      await tester.tap(find.text(exercise.sentences.first).first);
      await tester.pump();
      await tester.settleEntrance(_settled);
      expect((subject.state.draft! as SlotsDraft).chips.first, isNull);
      expect(sounds.played, [AppSound.tap, AppSound.tap]);
      await leave(tester);
    });

    testWidgets('all placed, it can be checked; each place has its verdict', (
      tester,
    ) async {
      final exercise = first<SentenceOrderExercise>();
      final subject = await pump(tester, exercise: exercise);
      final order = [
        exercise.sentences[1],
        exercise.sentences[0],
        exercise.sentences[2],
        exercise.sentences[3],
      ];

      for (final sentence in order) {
        await place(tester, sentence);
      }
      expect(subject.state.canCheck, isTrue);

      await tester.tap(find.widgetWithText(AppButton, 'lesson_check'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);

      expect(
        subject.state.evaluation,
        const SlotsEvaluation([false, false, true, true]),
      );
      await leave(tester);
    });
  });

  group('spelling', () {
    Future<void> letter(WidgetTester tester, String text) async {
      await tester.tap(find.text(text).last);
      await tester.pump();
      await tester.settleEntrance(_settled);
    }

    testWidgets('letters go to the first empty place, in order', (
      tester,
    ) async {
      final subject = await pump(tester, exercise: first<SpellingExercise>());

      for (final text in ['b', 'a', 'r', 'n']) {
        await letter(tester, text);
      }

      expect(
        (subject.state.draft! as SlotsDraft).chips.map((c) => c?.text).join(),
        'barn',
      );
      await subject.check();
      await tester.settleEntrance(_settled);
      expect(subject.state.evaluation?.correct, isTrue);
      await leave(tester);
    });

    testWidgets('a letter placed goes back with a tap', (tester) async {
      final subject = await pump(tester, exercise: first<SpellingExercise>());
      await letter(tester, 'e');

      await tester.tap(
        find.bySemanticsLabel(
          'lesson_letter'.tr(namedArgs: {'number': '1', 'letter': 'e'}),
        ),
      );
      await tester.pump();
      await tester.settleEntrance(_settled);

      expect((subject.state.draft! as SlotsDraft).chips.first, isNull);
      await leave(tester);
    });

    /// How much of what holds [of] shows: its nearest fade.
    double shown(WidgetTester tester, Finder of) => tester
        .widget<FadeTransition>(
          find.ancestor(of: of, matching: find.byType(FadeTransition)).first,
        )
        .opacity
        .value;

    Finder place(int number, {String? letter}) => find.descendant(
      of: find.bySemanticsLabel(
        letter == null
            ? 'lesson_letter_empty'.tr(namedArgs: {'number': '$number'})
            : 'lesson_letter'.tr(
                namedArgs: {'number': '$number', 'letter': letter},
              ),
      ),
      matching: find.byType(FadeTransition),
    );

    testWidgets('a letter fades into its place as its key fades out where it '
        'stands, with nothing flying', (tester) async {
      final sounds = hearSounds();
      await pump(tester, exercise: first<SpellingExercise>());
      await tester.tap(find.text('b').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // The place's letter and the key's: no third one in the air.
      expect(find.text('b'), findsNWidgets(2));
      expect(shown(tester, find.text('b').first), closeTo(.5, .05));
      expect(shown(tester, find.text('b').last), closeTo(.5, .05));

      await tester.pump(const Duration(milliseconds: 100));
      expect(shown(tester, find.text('b').first), 1);
      expect(shown(tester, find.text('b').last), 0);
      expect(sounds.played, [AppSound.letterIn]);
      await leave(tester);
    });

    testWidgets('a letter taken back leaves its place at once, and its key '
        'fades back in', (tester) async {
      final sounds = hearSounds();
      await pump(tester, exercise: first<SpellingExercise>());
      await letter(tester, 'e');
      sounds.played.clear();

      await tester.tap(
        find.bySemanticsLabel(
          'lesson_letter'.tr(namedArgs: {'number': '1', 'letter': 'e'}),
        ),
      );
      await tester.pump();

      expect(tester.widget<FadeTransition>(place(1).first).opacity.value, 0);
      await tester.pump(const Duration(milliseconds: 50));
      expect(shown(tester, find.text('e')), closeTo(.5, .05));
      await tester.pump(const Duration(milliseconds: 50));
      expect(shown(tester, find.text('e')), 1);
      expect(sounds.played, [AppSound.letterOut]);
      await leave(tester);
    });

    testWidgets('each letter rings a step higher than the one before, by its '
        'place', (tester) async {
      final sounds = hearSounds();
      await pump(tester, exercise: first<SpellingExercise>());
      for (final text in ['b', 'a', 'r']) {
        await letter(tester, text);
      }
      // The second letter back, then another one in its place.
      await tester.tap(
        find.bySemanticsLabel(
          'lesson_letter'.tr(namedArgs: {'number': '2', 'letter': 'a'}),
        ),
      );
      await tester.pump();
      await tester.settleEntrance(_settled);
      await letter(tester, 'e');

      expect(sounds.played, [
        AppSound.letterIn,
        AppSound.letterIn,
        AppSound.letterIn,
        AppSound.letterOut,
        AppSound.letterIn,
      ]);
      expect(
        [
          for (final (i, sound) in sounds.played.indexed)
            if (sound == AppSound.letterIn) sounds.steps[i],
        ],
        [0, 1, 2, 1],
      );
      await leave(tester);
    });

    testWidgets('of two same letters, the one taken back goes back to its own '
        'key', (tester) async {
      final spelling = first<SpellingExercise>();
      final subject = await pump(
        tester,
        exercise: SpellingExercise(
          id: spelling.id,
          instruction: spelling.instruction,
          word: 'add',
          image: '',
          alt: '',
          bank: const [
            WordChip(id: 'd1', text: 'd'),
            WordChip(id: 'a1', text: 'a'),
            WordChip(id: 'd2', text: 'd'),
            WordChip(id: 'x1', text: 'x'),
          ],
        ),
      );
      List<String?> placed() =>
          (subject.state.draft! as SlotsDraft).chips.map((c) => c?.id).toList();

      // The second d first, then the first one.
      await letter(tester, 'd');
      expect(placed(), ['d2', null, null]);
      await tester.tap(find.text('d').at(1));
      await tester.pump();
      await tester.settleEntrance(_settled);
      expect(placed(), ['d2', 'd1', null]);

      await tester.tap(
        find.bySemanticsLabel(
          'lesson_letter'.tr(namedArgs: {'number': '1', 'letter': 'd'}),
        ),
      );
      await tester.pump();
      await tester.settleEntrance(_settled);

      expect(placed(), [null, 'd1', null]);
      // The place left; the d2 key shows again, the d1 key stays used.
      expect(find.text('d'), findsNWidgets(3));
      expect(shown(tester, find.text('d').at(1)), 0);
      expect(shown(tester, find.text('d').at(2)), 1);
      await leave(tester);
    });

    testWidgets('a wrong letter is marked, and the word shown', (tester) async {
      final subject = await pump(tester, exercise: first<SpellingExercise>());
      for (final text in ['b', 'e', 'r', 'n']) {
        await letter(tester, text);
      }

      await subject.check();
      await tester.settleEntrance(_settled);

      expect(
        subject.state.evaluation,
        const SlotsEvaluation([true, false, true, true]),
      );
      expect(find.text('lesson_fb_right_answer'.tr()), findsOneWidget);
      await leave(tester);
    });
  });

  testLayouts('every produce template fits', (tester, layout) async {
    for (final exercise in all.where(
      (e) =>
          e is RepeatSentenceExercise ||
          e is TypedExercise ||
          e is SentenceOrderExercise ||
          e is SpellingExercise,
    )) {
      lessons.saved.clear();
      await pump(
        tester,
        exercise: exercise,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      expect(tester.takeException(), isNull);
      await leave(tester);
    }
  });

  testWidgets('under reduce motion the words simply show', (tester) async {
    lessons.exercises = [first<RepeatSentenceExercise>(), all.first];
    final subject = ExerciseCubit(
      lessons,
      FakeClipPlayer(),
      FakeConnectivityService(),
      sounds,
      lessonId: 'les',
    );
    mic = MicCubit(speech, permission);
    addTearDown(subject.close);
    addTearDown(mic.close);
    await tester.pumpLocalized(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: subject),
            BlocProvider.value(value: mic),
          ],
          child: ExercisePage(
            onExit: () {},
            onFinished: (_) {},
            onExplain: (_) {},
          ),
        ),
      ),
    );
    await subject.start();
    await tester.settleEntrance(_settled);

    await say(tester, 'Sara feeds the chickens before school');

    expect(subject.state.evaluation?.correct, isTrue);
    expect(tester.takeException(), isNull);
    await leave(tester);
  });
}
