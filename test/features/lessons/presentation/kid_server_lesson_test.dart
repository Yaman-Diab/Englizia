import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/audio/mic_cubit.dart';
import 'package:englizia/core/design_system/widgets/blank_sentence.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/video/video_engine.dart';
import 'package:englizia/features/lessons/data/models/exercise_model.dart';
import 'package:englizia/features/lessons/data/models/server_lesson.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/exercise_answer.dart';
import 'package:englizia/features/lessons/domain/entities/kid_lesson.dart';
import 'package:englizia/features/lessons/presentation/kids/cubit/kid_lesson_cubit.dart';
import 'package:englizia/features/lessons/presentation/kids/pages/kid_lesson_page.dart';
import 'package:englizia/features/lessons/presentation/kids/widgets/kid_media_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

/// A kids' lesson of the dev server's (`test/fixtures/api`), as it is read.
Lesson _lesson(String name) => LessonModel(
  asJsonMap(
    ApiClient.unwrap(
      jsonDecode(File('test/fixtures/api/$name.json').readAsStringSync()),
    ),
  ),
).toEntity('seed');

const _clip = Duration(milliseconds: 300);

void main() {
  setUpAll(initLocalizationForTests);

  late FakeLessonRepository lessons;
  late FakeClipPlayer player;
  late FakeVideoEngine video;

  void open(String name) {
    final lesson = _lesson(name);
    lessons = FakeLessonRepository(exercises: lesson.exercises)
      ..kids = lesson.kids
      ..reader = lesson.reader
      ..vocabulary = lesson.vocabulary;
  }

  setUp(() {
    open('app_lesson_kids_letter');
    player = FakeClipPlayer(length: _clip);
    video = FakeVideoEngine();
  });

  KidLessonCubit cubit() => KidLessonCubit(
    lessons,
    player,
    FakeSoundPlayer(),
    video,
    lessonId: 'les_kid',
  );

  /// Answers the question on screen right, at the first press.
  void answer(KidLessonCubit subject) {
    switch (subject.state.question) {
      case final MatchingExercise question:
        for (final pair in question.pairs) {
          subject
            ..pickPicture(pair.id)
            ..pickWord(pair.id);
        }
      case final ChoiceExercise question:
        subject.pick(question.answerId);
      case _:
        fail('No question on screen');
    }
  }

  group('the cubit', () {
    test(
      'the letter’s lesson completes, each of its questions counted',
      () async {
        final subject = cubit();
        addTearDown(subject.close);
        await subject.start();
        expect(subject.state.current, isA<KidLetterStep>());

        subject.next();
        await Future<void>.delayed(KidLessonCubit.nextAfterPress * 2);
        while (subject.state.stage == KidStage.playing) {
          answer(subject);
          await Future<void>.delayed(KidLessonCubit.nextAfterWin * 1.2);
        }

        expect(subject.state.stage, KidStage.done);
        final summary = lessons.completions.single;
        expect((summary.counted, summary.rightFirstTime), (4, 4));
        expect(lessons.attempts.map((a) => a.questionId), [
          for (final question in lessons.exercises) question.id,
        ]);
      },
    );

    /// Waits, a clip at a time, until [done] or about 10 s.
    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 40 && !done(); i++) {
        await Future<void>.delayed(_clip);
      }
      expect(done(), isTrue);
    }

    test('a written dialogue: the child repeats, picks again after a reply '
        'that doesn’t suit, and the character closes it', () async {
      open('app_lesson_kids_dialogue');
      final subject = cubit();
      addTearDown(subject.close);
      await subject.start();

      final repeat = subject.state.current! as KidDialogueStep;
      await until(() => subject.state.dialogue.phase == KidTalkPhase.echo);
      expect(subject.state.dialogue.line, 'Hello! I am Sara.');
      // «ردّد ما تسمع», then the sentence.
      await until(() => player.loaded.contains(repeat.echo!.audioUrl));
      subject.tried();
      await until(() => subject.state.current != repeat);

      final choose = subject.state.current! as KidDialogueStep;
      await until(() => subject.state.dialogue.phase == KidTalkPhase.choose);
      subject.pickReply(1);
      await until(
        () =>
            subject.state.dialogue.phase == KidTalkPhase.choose &&
            subject.state.dialogue.line == 'A dog? No, I sell fruit!',
      );
      expect(subject.state.dialogue.refused, {1});
      subject.pickReply(1);
      expect(subject.state.dialogue.phase, KidTalkPhase.choose);

      subject.pickReply(0);
      await until(() => subject.state.dialogue.phase == KidTalkPhase.echo);
      subject.tried();
      await until(
        () => subject.state.dialogue.line == 'Here you are. Goodbye!',
      );
      await until(() => subject.state.current != choose);
      expect(subject.state.current, isA<KidQuestionStep>());
      expect(lessons.attempts, isEmpty, reason: 'a dialogue is no question');
    });

    test('a sentence to say counts when the phone heard enough of it, '
        'and for nothing when not', () async {
      final letter = asJsonMap(
        ApiClient.unwrap(
          jsonDecode(
            File(
              'test/fixtures/api/app_lesson_kids_letter.json',
            ).readAsStringSync(),
          ),
        ),
      );
      final json =
          asJsonMap(
              ApiClient.unwrap(
                jsonDecode(
                  File(
                    'test/fixtures/api/app_lesson_spoken_templates.json',
                  ).readAsStringSync(),
                ),
              ),
            )
            ..['content'] = letter['content']
            ..[ServerLessonExtras.speechPercent] = 70;
      json['media'] = {...json.readMap('media')!, ...letter.readMap('media')!};
      final lesson = LessonModel(json).toEntity('seed');
      lessons = FakeLessonRepository(exercises: lesson.exercises)
        ..kids = lesson.kids;
      final subject = cubit();
      addTearDown(subject.close);
      await subject.start();

      final speak = lesson.kids!.steps.whereType<KidSpeakStep>().toList();
      final last = speak.last;
      while (subject.state.stage == KidStage.playing) {
        switch (subject.state.current) {
          case KidLetterStep():
            subject.next();
            await Future<void>.delayed(KidLessonCubit.nextAfterPress * 2);
          case KidQuestionStep():
            answer(subject);
            await Future<void>.delayed(KidLessonCubit.nextAfterWin * 1.2);
          case final KidSpeakStep step:
            // All said well, but the last sentence: nothing heard.
            subject.tried(transcript: step == last ? '' : step.word.word);
            await Future<void>.delayed(KidLessonCubit.nextAfterWin * 1.2);
          case _:
            fail('Unexpected screen');
        }
      }

      final drafts = {
        for (final attempt in lessons.attempts)
          attempt.questionId: attempt.draft,
      };
      final shadowing = lesson.exercises.whereType<ShadowingExercise>().single;
      final repeats = lesson.exercises
          .whereType<RepeatSentenceExercise>()
          .toList();
      expect(drafts[shadowing.id], isA<ShadowingDraft>());
      expect(drafts[repeats.first.id], isA<SpeechDraft>());
      expect(drafts[repeats.last.id], const SkippedDraft());
      expect(subject.state.stage, KidStage.done);
    });

    test('a rule’s card says its examples one after the other', () async {
      open('app_lesson_kids_grammar');
      final subject = cubit();
      addTearDown(subject.close);
      await subject.start();

      final rule = subject.state.current! as KidRuleStep;
      await until(() => subject.state.ruleLine == 2);
      expect(player.loaded.take(3), [
        for (final line in rule.lines) line.audioUrl,
      ]);
      await until(() => subject.state.ruleLine == -1);
      subject.next();
      await until(() => subject.state.current is KidQuestionStep);
    });

    test('the story tells each page from its stretch of the one sound, and '
        'a marked word says its own', () async {
      open('app_lesson_kids_story');
      final subject = cubit();
      addTearDown(subject.close);
      await subject.start();
      await Future<void>.delayed(_clip);

      final story = subject.state.current! as KidStoryStep;
      expect(player.loaded.first, story.pages.first.audioUrl);
      expect(player.stretches.first, (
        const Duration(milliseconds: 300),
        const Duration(milliseconds: 2626),
      ));

      subject.openMarked(story.pages[1].markedFor('on')!);
      await Future<void>.delayed(Duration.zero);
      expect(player.stretches.last, (
        const Duration(milliseconds: 4267),
        const Duration(milliseconds: 4774),
      ));
    });

    test('the song asks for its video as it plays, slower first', () async {
      open('app_lesson_kids_song');
      final subject = cubit();
      addTearDown(subject.close);
      await subject.start();
      expect(subject.state.current, isA<KidSongStep>());

      await subject.playSong();

      expect(video.opened.single.url, lessons.videoLink);
      expect(video.opened.single.speed, KidSongStep.slow);
      expect(subject.state.song.status, KidVideoStatus.playing);
    });

    test('the song’s watching goes to the server as it ends, only what '
        'played (N-42)', () async {
      open('app_lesson_kids_song');
      final subject = cubit();
      addTearDown(subject.close);
      await subject.start();
      await subject.playSong();
      Future<void> at(int seconds, {bool ended = false}) async {
        video.report(
          VideoSnapshot(
            ready: true,
            playing: !ended,
            ended: ended,
            position: Duration(seconds: seconds),
            duration: const Duration(seconds: 13),
          ),
        );
        await Future<void>.delayed(Duration.zero);
      }

      for (var second = 0; second <= 6; second++) {
        await at(second);
      }
      expect(lessons.watchesSent, isEmpty);
      // The rest jumped over isn't watched.
      await at(12, ended: true);
      await Future<void>.delayed(Duration.zero);

      expect(lessons.watchesSent.single.ranges, [(0, 6)]);
      expect(lessons.contentDone, 0, reason: 'a video has its own share');
    });

    for (final (name, step) in [
      ('app_lesson_kids_story', KidStoryStep),
      ('app_lesson_kids_words', KidWordStep),
    ]) {
      test('$name: past its last $step the server is told, once', () async {
        open(name);
        final subject = cubit();
        addTearDown(subject.close);
        await subject.start();
        final last = subject.state.kids!.steps.lastIndexWhere(
          (s) => s.runtimeType == step,
        );
        for (var i = 0; subject.state.step <= last && i < 80; i++) {
          expect(lessons.contentDone, 0);
          final step = subject.state.step;
          if (subject.state.current is! KidStoryStep) {
            subject.next();
            await Future<void>.delayed(KidLessonCubit.nextAfterPress * 1.5);
          } else {
            subject.turnPage(1);
            await Future<void>.delayed(KidMediaSteps.pageTurn * 1.2);
            if (subject.state.wonFrom != null) {
              await until(() => subject.state.step > step);
            }
          }
        }

        expect(subject.state.step, last + 1);
        expect(lessons.contentDone, 1);
      });
    }

    test('a letter has no such end to tell of', () async {
      final subject = cubit();
      addTearDown(subject.close);
      await subject.start();
      subject.next();
      await Future<void>.delayed(KidLessonCubit.nextAfterPress * 2);

      expect(subject.state.step, greaterThan(0));
      expect(lessons.contentDone, 0);
    });

    test(
      'a song whose video can\'t be had ends, so the child goes on',
      () async {
        open('app_lesson_kids_song');
        lessons.videoLink = null;
        final subject = cubit();
        addTearDown(subject.close);
        await subject.start();

        await subject.playSong();

        expect(video.opened, isEmpty);
        expect(subject.state.song.status, KidVideoStatus.done);
      },
    );
  });

  group('the page', () {
    Future<KidLessonCubit> pump(
      WidgetTester tester, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      final subject = cubit();
      addTearDown(subject.close);
      final mic = MicCubit(FakeSpeechListener(), FakeMicPermission());
      addTearDown(mic.close);
      await tester.pumpLocalized(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: subject),
            BlocProvider.value(value: mic),
          ],
          child: KidLessonPage(onExit: () {}, onNext: () {}),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await subject.start();
      await tester.settleFrames();
      return subject;
    }

    /// The question of [type], on screen.
    Future<void> until<T extends Exercise>(
      WidgetTester tester,
      KidLessonCubit subject,
    ) async {
      if (subject.state.current is KidLetterStep) {
        subject.next();
        await tester.settleFrames();
      }
      while (subject.state.question is! T) {
        answer(subject);
        await tester.settleFrames();
      }
    }

    testWidgets('the letter’s card: both cases, and its words', (tester) async {
      await pump(tester);

      expect(find.text('A a'), findsWidgets);
      expect(find.bySemanticsLabel('ant'), findsOneWidget);
      expect(find.bySemanticsLabel('apple'), findsOneWidget);
    });

    testWidgets('a written question shows its words and no speaker; a heard '
        'one its speaker', (tester) async {
      final subject = await pump(tester);

      await until<ListenChooseExercise>(tester, subject);
      expect(find.bySemanticsLabel('kid_listen_again'.tr()), findsOneWidget);
      expect(find.byType(BlankSentence), findsNothing);

      // Its picture's word has no sound: it is written.
      await until<ImageChoiceExercise>(tester, subject);
      expect(find.bySemanticsLabel('kid_listen_again'.tr()), findsNothing);
      expect(find.text('Which one starts with A?'), findsOneWidget);

      await until<MultipleChoiceExercise>(tester, subject);
      expect(find.bySemanticsLabel('kid_listen_again'.tr()), findsNothing);
      expect(find.text('Which word starts with A?'), findsOneWidget);
    });

    testLayouts('every screen of a server’s lesson fits', (
      tester,
      layout,
    ) async {
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      expect(tester.takeException(), isNull);
      subject.next();
      await tester.settleFrames();
      while (subject.state.stage == KidStage.playing) {
        expect(tester.takeException(), isNull);
        answer(subject);
        await tester.settleFrames();
      }
      expect(subject.state.stage, KidStage.done);
      // The stars fill.
      await tester.settleFrames();
      expect(tester.takeException(), isNull);
    });

    testLayouts('the rule’s card fits', (tester, layout) async {
      open('app_lesson_kids_grammar');
      await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      expect(find.text('cat.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testLayouts('the written dialogue fits: a line to repeat, then pictures '
        'to pick', (tester, layout) async {
      open('app_lesson_kids_dialogue');
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      await tester.settleFrames();
      expect(find.text('Hello, Sara!'), findsOneWidget);
      subject.tried();
      await tester.settleFrames();
      await tester.settleFrames();
      expect(find.text('A dog, please.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testLayouts('the song: its still, played, and sung word by word', (
      tester,
      layout,
    ) async {
      open('app_lesson_kids_song');
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      final song = subject.state.current! as KidSongStep;
      expect(find.byType(KidSongScreen), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Image && widget.fit == BoxFit.cover,
        ),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('kid_play_song'.tr()));
      await tester.settleFrames();
      video.report(VideoSnapshot(position: song.lines[1][1].start));
      await tester.settleFrames();

      expect(subject.state.song.status, KidVideoStatus.playing);
      expect((subject.state.song.line, subject.state.song.word), (1, 1));
      expect(tester.takeException(), isNull);
    });
  });
}
