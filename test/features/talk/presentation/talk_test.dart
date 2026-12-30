import 'dart:math';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/audio/cloud_speech_consent.dart';
import 'package:englizia/core/audio/mic_cubit.dart';
import 'package:englizia/core/audio/mic_permission.dart';
import 'package:englizia/core/audio/speech_target.dart';
import 'package:englizia/core/design_system/widgets/say_button.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/core/progress/stop_places.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/core/storage/settings_storage_service.dart';
import 'package:englizia/features/talk/domain/entities/talk.dart';
import 'package:englizia/features/talk/presentation/conversation/cubit/conversation_cubit.dart';
import 'package:englizia/features/talk/presentation/conversation/pages/conversation_page.dart';
import 'package:englizia/features/talk/presentation/conversation/widgets/chat_parts.dart';
import 'package:englizia/features/talk/presentation/conversation/widgets/summary_view.dart';
import 'package:englizia/features/talk/presentation/talk/cubit/talk_cubit.dart';
import 'package:englizia/features/talk/presentation/talk/pages/talk_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_talk_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';
import '../../../helpers/test_clock.dart';

/// Every clip in these tests plays this long.
const _clip = Duration(seconds: 1);

/// A written conversation's pauses, and the wait before notes are asked again.
const _hold = Duration(milliseconds: 100);

/// A shuffle that leaves everything in its place.
class _InOrder implements Random {
  @override
  int nextInt(int max) => max - 1;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

void main() {
  setUpAll(initLocalizationForTests);

  late FakeTalkRepository talk;
  late FakeClipPlayer player;
  late FakeConnectivityService connectivity;
  late StopPlaces places;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    places = StopPlaces(
      SettingsStorageService(await SharedPreferences.getInstance()),
    );
    talk = FakeTalkRepository();
    player = FakeClipPlayer(length: _clip);
    connectivity = FakeConnectivityService();
    addTearDown(connectivity.dispose);
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(_clip);
    await tester.pump(_clip);
    await tester.pump(const Duration(seconds: 2));
  }

  group('the tab', () {
    TalkCubit cubit() {
      final subject = TalkCubit(talk, connectivity);
      addTearDown(subject.close);
      return subject;
    }

    test(
      'kept scenarios show; with none and no connection, it says so',
      () async {
        final subject = cubit();
        await subject.start();
        expect(subject.state.load, LoadStatus.ready);

        talk
          ..home = null
          ..homeFailure = const NetworkFailure();
        final offline = cubit();
        await offline.start();
        expect(offline.state.load, LoadStatus.failure);
      },
    );

    test('offline nothing opens; today\'s AI conversations used up, '
        'only the written ones do', () async {
      final subject = cubit();
      await subject.start();
      final scenarios = [
        for (final unit in talk.home!.units) ...unit.scenarios,
      ];
      final ai = scenarios.first;
      final written = scenarios.firstWhere((s) => s.kind == TalkKind.written);
      final locked = scenarios.firstWhere((s) => s.locked);
      expect(subject.state.canOpen(ai), isTrue);
      expect(subject.state.canOpen(locked), isFalse);

      connectivity.online = false;
      await Future<void>.delayed(Duration.zero);
      expect(subject.state.canOpen(ai), isFalse);
      expect(subject.state.canOpen(written), isFalse);

      connectivity.online = true;
      talk.home = TalkHome(
        units: talk.home!.units,
        quotaLeft: 0,
        quotaTotal: 3,
      );
      await subject.refresh();
      expect(subject.state.canOpen(ai), isFalse);
      expect(subject.state.canOpen(written), isTrue);
    });

    Future<TalkCubit> pump(
      WidgetTester tester, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
      List<ScenarioCard>? opened,
      VoidCallback? onClosed,
    }) async {
      final subject = cubit();
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: Scaffold(
            body: TalkPage(
              onOpen: (scenario) async {
                opened?.add(scenario);
                onClosed?.call();
              },
            ),
          ),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await subject.start();
      await settle(tester);
      return subject;
    }

    testWidgets('the scenarios by unit, with what was done in each', (
      tester,
    ) async {
      await pump(tester);

      expect(
        find.text('talk_quota'.tr(namedArgs: {'left': '2', 'total': '3'})),
        findsOneWidget,
      );
      expect(
        find.text(
          'lesson_done_unit_title'.tr(
            namedArgs: {'unit': '3', 'title': 'البيت الجديد'},
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('الصندوق القابل للكسر'), findsOneWidget);
      expect(find.text('talk_new'.tr()), findsOneWidget);
      expect(
        find.text('talk_done_of'.tr(namedArgs: {'done': '2', 'total': '3'})),
        findsOneWidget,
      );
      expect(find.text('talk_kind_written'.tr()), findsOneWidget);
      final locked = find.text('talk_unlocks'.tr(namedArgs: {'unit': '5'}));
      await tester.scrollUntilVisible(
        locked,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(locked, findsOneWidget);
    });

    testWidgets('back from a conversation, the list is read again, so its '
        'best shows', (tester) async {
      await pump(
        tester,
        onClosed: () => talk.home = TalkHome(
          units: [
            for (final unit in talk.home!.units)
              TalkUnit(
                number: unit.number,
                title: unit.title,
                scenarios: [
                  for (final card in unit.scenarios)
                    card.bestDone == null && !card.locked
                        ? ScenarioCard(
                            id: card.id,
                            title: card.title,
                            character: card.character,
                            taskCount: card.taskCount,
                            kind: card.kind,
                            bestDone: 1,
                          )
                        : card,
                ],
              ),
          ],
          quotaLeft: talk.home!.quotaLeft,
          quotaTotal: talk.home!.quotaTotal,
        ),
      );
      expect(find.text('talk_new'.tr()), findsOneWidget);

      await tester.tap(find.text('talk_new'.tr()));
      await settle(tester);

      expect(find.text('talk_new'.tr()), findsNothing);
    });

    testWidgets('a scenario opens; a locked one doesn\'t', (tester) async {
      final opened = <ScenarioCard>[];
      await pump(tester, opened: opened);

      await tester.tap(find.text('الصندوق القابل للكسر'));
      final locked = find.text('حجز طاولة');
      await tester.scrollUntilVisible(
        locked,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(locked, warnIfMissed: false);
      await settle(tester);

      expect(opened.map((s) => s.id), ['sc_fragile_box']);
    });

    testWidgets('offline, it says so and nothing starts', (tester) async {
      final opened = <ScenarioCard>[];
      connectivity.online = false;
      await pump(tester, opened: opened);

      expect(find.text('talk_offline'.tr()), findsOneWidget);
      await tester.tap(find.text('الصندوق القابل للكسر'));
      await settle(tester);
      expect(opened, isEmpty);
    });

    testWidgets('none left today: the AI ones wait for tomorrow', (
      tester,
    ) async {
      talk.home = TalkHome(
        units: mockTalkHome().units,
        quotaLeft: 0,
        quotaTotal: 3,
      );
      await pump(tester);

      expect(find.text('talk_quota_tomorrow'.tr()), findsNWidgets(2));
    });

    testWidgets('no AI conversations to count: no line about them', (
      tester,
    ) async {
      talk.home = TalkHome(units: mockTalkHome().units);
      final subject = await pump(tester);

      expect(find.textContaining('محادثات ذكية متبقية'), findsNothing);
      expect(subject.state.quotaOut, isFalse);
    });

    testLayouts('a track with no conversations says so', (
      tester,
      layout,
    ) async {
      talk.home = const TalkHome(units: []);
      await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );

      expect(find.text('talk_empty'.tr()), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testLayouts('it fits', (tester, layout) async {
      for (final online in [true, false]) {
        connectivity.online = online;
        talk.home = TalkHome(
          units: mockTalkHome().units,
          quotaLeft: online ? 2 : 0,
          quotaTotal: 3,
        );
        await pump(
          tester,
          locale: layout.locale,
          size: layout.size,
          themeMode: layout.themeMode,
        );
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('a conversation', () {
    /// Puts «اختر ردك»'s replies as they were written.
    Random random = _InOrder();
    setUp(() => random = _InOrder());

    ConversationCubit cubit() => closeAtEnd(
      ConversationCubit(
        talk,
        player,
        scenarioId: 'sc_fragile_box',
        introDelay: Duration.zero,
        heardHold: _hold,
        replyDelay: _hold,
        notesRetry: _hold,
        notesTries: 2,
        random: random,
        places: places,
      ),
    );

    /// Lets a line play to its end.
    Future<void> heard() => later(_clip * 1.5);

    Future<ConversationCubit> chatting() async {
      final subject = cubit();
      await subject.start();
      await subject.begin();
      await heard();
      return subject;
    }

    Future<ConversationCubit> saidOneLine() async {
      final subject = await chatting();
      subject.sendTyped('Careful, please!');
      await later();
      await heard();
      return subject;
    }

    testOnClock('the intro plays by itself', () async {
      final subject = cubit();
      await subject.start();
      await later();

      expect(subject.state.stage, TalkStage.intro);
      expect(player.loaded, [mockScenario().intro.audioUrl]);
    });

    testOnClock('the character opens with its line, then it is the learner\'s '
        'turn', () async {
      final subject = cubit();
      await subject.start();
      await subject.begin();

      expect(subject.state.stage, TalkStage.chat);
      expect(subject.state.messages.single.line, mockScenario().opening.single);
      expect(subject.state.phase, TalkPhase.speaking);
      expect(subject.state.speaking, isTrue);

      await heard();
      expect(subject.state.phase, TalkPhase.turn);
      expect(subject.state.speaking, isFalse);
    });

    testOnClock(
      'a voice that fails leaves the text, and the turn comes',
      () async {
        player.fails = 9;
        final subject = await chatting();

        expect(subject.state.phase, TalkPhase.turn);
      },
    );

    testOnClock('what was heard is a draft: said again, or sent', () async {
      final subject = await chatting();

      subject.heard('Jake, this box is very fragile.');
      expect(subject.state.phase, TalkPhase.draft);
      subject.redo();
      expect(subject.state.phase, TalkPhase.turn);

      subject.heard('Jake, this box is very fragile.');
      final sent = subject.sendDraft();
      expect(subject.state.phase, TalkPhase.thinking);
      await sent;

      expect(talk.said.single, (
        0,
        'Jake, this box is very fragile.',
        SaidVia.mic,
      ));
      expect(subject.state.messages, hasLength(3));
      expect(subject.state.tasksDone, {'t_fragile'});
      expect(subject.state.turnsLeft, 6);
    });

    testOnClock(
      'a reply that fails can be asked again, for the same turn',
      () async {
        talk.failingTurns = 1;
        final subject = await chatting();

        expect(subject.sendTyped('Careful, please!'), isTrue);
        await later();
        expect(subject.state.phase, TalkPhase.failed);
        expect(subject.state.messages.last.mine, isTrue);

        await subject.retry();

        expect(talk.said.map((s) => s.$1), [0, 0]);
        expect(subject.state.phase, TalkPhase.speaking);
      },
    );

    for (final failure in const <Failure>[
      NetworkFailure(),
      ServerFailure(statusCode: 503),
    ]) {
      testOnClock(
        'a resend that fails too waits for another, and ending it keeps what '
        'was done: $failure',
        () async {
          final subject = await chatting();
          subject.sendTyped('Careful, please!');
          await later();
          await heard();
          final done = subject.state.tasksDone;
          expect(done, isNotEmpty);

          talk
            ..failingTurns = 3
            ..turnFailure = failure;
          subject.sendTyped('It is heavy.');
          await later();
          await subject.retry();
          await subject.retry();

          expect(subject.state.phase, TalkPhase.failed);
          expect(subject.state.messages.any((m) => m.closing), isFalse);
          subject.finish();
          await later();
          expect(subject.state.stage, TalkStage.summary);
          expect(subject.state.tasksDone, done);
          expect(talk.unavailable, isEmpty);
        },
      );
    }

    testOnClock('every task done, it ends', () async {
      final subject = await chatting();
      for (var turn = 0; turn < 3; turn++) {
        subject.sendTyped('Line $turn');
        await later();
        await heard();
      }

      expect(subject.state.allDone, isTrue);
      expect(subject.state.phase, TalkPhase.ended);
      expect(subject.sendTyped('One more'), isFalse);
    });

    testOnClock('a translation shows and hides', () async {
      final subject = await chatting();

      subject.toggleTranslation(0);
      expect(subject.state.translated, {0});
      subject.toggleTranslation(0);
      expect(subject.state.translated, isEmpty);
    });

    testOnClock('it can\'t start: said once, and the intro stays', () async {
      talk.startFailure = const RateLimitFailure();
      final subject = cubit();
      await subject.start();

      await subject.begin();

      expect(subject.state.stage, TalkStage.intro);
      expect(subject.state.startFailure, isA<RateLimitFailure>());
    });

    testOnClock('ending it ends it on the server, once', () async {
      final subject = await chatting();

      subject
        ..finish()
        ..finish();

      expect(talk.ended, ['conv_1']);
      expect(talk.runs, isEmpty);
      expect(subject.state.stage, TalkStage.summary);
    });

    testOnClock(
      'the assistant stopped on the way: the character takes its leave, '
      'and it ends with what was done',
      () async {
        final subject = await saidOneLine();
        talk.stopped = true;

        subject.sendTyped('And this one?');
        await later();

        expect(subject.state.phase, TalkPhase.ended);
        expect(subject.state.messages.last.closing, isTrue);
        expect(subject.state.tasksDone, {'t_fragile'});
        subject.finish();
        expect(subject.state.notes, isNotNull);
        await later();
        expect(talk.unavailable, ['conv_1']);
      },
    );

    testOnClock(
      'the scenario\'s suggestions stay when a reply brings none, and the '
      'server\'s end ends it',
      () async {
        talk.replies = [
          TalkReply(
            line: mockReplies().first.line,
            tasksDone: const {},
            turnsLeft: 4,
            over: true,
          ),
        ];
        final subject = await saidOneLine();

        expect(subject.state.suggestions, mockScenario().suggestions);
        expect(subject.state.phase, TalkPhase.ended);
      },
    );

    testOnClock(
      'the summary: the notes come with the conversation\'s end, asked '
      'again when it fails',
      () async {
        talk.notesAnswers = [const Err(NetworkFailure()), Ok(mockNotes())];
        final subject = await saidOneLine();

        subject.finish();
        expect(subject.state.notes!.status, NotesStatus.pending);
        await later(_hold * 3);

        expect(subject.state.notes!.status, NotesStatus.ready);
        expect(subject.state.notes!.notes, hasLength(2));
      },
    );

    testOnClock('notes that can\'t be reached come later', () async {
      talk.notesAnswers = [const Err(NetworkFailure())];
      final subject = await saidOneLine();
      subject.finish();
      await later(_hold * 4);

      expect(subject.state.notes!.status, NotesStatus.failed);
      expect(talk.ended, hasLength(2));
    });

    testOnClock('nothing said: no notes to wait for', () async {
      final subject = await chatting();

      subject.finish();
      await later();

      expect(subject.state.notes, isNull);
      expect(talk.ended, hasLength(1));
    });

    testOnClock('again: an AI one goes back to its intro', () async {
      final subject = await saidOneLine();
      subject.finish();

      await subject.restart();

      expect(subject.state.stage, TalkStage.intro);
      expect(subject.state.messages, isEmpty);
      expect(subject.state.tasksDone, isEmpty);
    });

    group('written', () {
      setUp(() => talk.scenario = mockWrittenScenario());

      testOnClock(
        'repeating: the words heard show, then the sentence goes, and '
        'the character answers',
        () async {
          final subject = await chatting();
          expect(subject.state.turnsLeft, 3);
          expect(subject.state.scriptTurn, isA<RepeatTurn>());

          subject.heard('how much is this');
          expect(subject.state.phase, TalkPhase.heard);
          expect(subject.state.heard, [true, true, true, true, false]);

          await later(_hold * 1.5);
          expect(subject.state.phase, TalkPhase.sent);
          expect(
            subject.state.messages.last.line.english,
            'How much is this bag?',
          );
          expect(subject.state.messages.last.via, SaidVia.mic);

          await later(_hold * 1.5);
          expect(
            subject.state.messages.last.line.english,
            'It\'s ten dollars.',
          );
          expect(subject.state.tasksDone, {'t_price'});
          expect(subject.state.turnsLeft, 2);
          expect(talk.said, isEmpty);
          expect(talk.starts, 0);
          expect(subject.sendTyped('Hi'), isFalse);
        },
      );

      Future<void> next(ConversationCubit subject) async {
        await later(_hold * 1.5);
        await heard();
      }

      testOnClock(
        'a reply that does no task goes on; the script\'s end ends it, '
        'and the run is kept for the server',
        () async {
          final subject = await chatting();
          subject.heard('How much is this bag?');
          await later(_hold * 1.5);
          await next(subject);

          subject.choose(1);
          await next(subject);
          expect(subject.state.messages.last.line.english, startsWith('Sorry'));
          expect(subject.state.tasksDone, {'t_price'});

          subject.choose(0);
          await next(subject);
          expect(subject.state.tasksDone, {'t_price', 't_bye'});
          expect(subject.state.phase, TalkPhase.ended);

          subject.finish();
          expect(subject.state.notes, isNull);
          expect(talk.runs, [
            {'t_price', 't_bye'},
          ]);
          expect(talk.ended, isEmpty);
        },
      );

      testOnClock(
        'left half done, it carries on with all that was said; ended, '
        'it starts again',
        () async {
          final left = await chatting();
          left.heard('How much is this bag?');
          await later(_hold * 1.5);
          await next(left);
          left.choose(2);
          await next(left);
          await heard();
          final before = left.state;
          expect(before.phase, TalkPhase.turn);

          final again = cubit();
          await again.start();
          expect(again.state.resumes, isTrue);
          await again.begin();
          expect(again.state.messages, before.messages);
          expect(again.state.tasksDone, before.tasksDone);
          expect(again.state.turn, before.turn);
          expect(again.state.turnsLeft, before.turnsLeft);
          expect(again.state.phase, TalkPhase.turn);

          again.choose(0);
          await next(again);
          again.finish();
          final fresh = cubit();
          await fresh.start();
          expect(fresh.state.resumes, isFalse);
        },
      );

      testOnClock('a sentence that can\'t be heard is let go: it goes as the '
          'learner\'s line, its task not done, and it goes on', () async {
        final subject = await chatting();

        subject.skipRepeat();
        expect(
          subject.state.messages.last.line.english,
          'How much is this bag?',
        );
        await next(subject);

        expect(subject.state.tasksDone, isEmpty);
        expect(subject.state.scriptTurn, isA<ChooseTurn>());
      });

      testOnClock(
        'a reply that doesn\'t fit is answered, then the character says '
        'its line again, and the turn stays',
        () async {
          final subject = await chatting();
          subject.heard('How much is this bag?');
          await later(_hold * 1.5);
          await next(subject);
          final said = subject.state.messages.length;

          subject.choose(2);
          await next(subject);
          await heard();

          expect(
            [
              for (final message in subject.state.messages.skip(said))
                message.line.english,
            ],
            ['I don\'t know.', 'Take your time.', 'It\'s ten dollars.'],
          );
          expect(subject.state.phase, TalkPhase.turn);
          expect(subject.state.scriptTurn, isA<ChooseTurn>());
          expect(subject.state.turnsLeft, 2);
          expect(subject.state.tasksDone, {'t_price'});
        },
      );

      testOnClock('a line cut short brings what follows it at once', () async {
        final subject = await chatting();
        subject.heard('How much is this bag?');
        await later(_hold * 1.5);
        await next(subject);

        subject.choose(2);
        await later(_hold * 1.5);
        expect(subject.state.messages.last.line.english, 'Take your time.');
        await subject.replay(0);

        expect(subject.state.messages.last.line.english, 'It\'s ten dollars.');
        expect(subject.state.phase, TalkPhase.turn);
      });

      testOnClock('nothing said leaves no run', () async {
        final subject = await chatting();

        subject.finish();

        expect(talk.runs, isEmpty);
      });

      test('the replies come in an order of chance', () {
        final orders = {
          for (var seed = 0; seed < 20; seed++)
            (mockWrittenScenario().shuffled(Random(seed)).script[1]
                    as ChooseTurn)
                .options
                .map((option) => option.said.english)
                .join('|'),
        };

        expect(orders.length, greaterThan(1));
      });

      testOnClock('again: it starts at once', () async {
        final subject = await chatting();
        subject.finish();

        await subject.restart();

        expect(subject.state.stage, TalkStage.chat);
        expect(subject.state.turn, 0);
      });
    });

    late FakeSpeechListener listener;

    Future<ConversationCubit> pump(
      WidgetTester tester, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
      VoidCallback? onClose,
      VoidCallback? onDone,
      MicAccess access = MicAccess.granted,
      CloudSpeechConsent consent = const NoCloudSpeechConsent(),
    }) async {
      listener = FakeSpeechListener()..says = 'Jake, this box is very fragile.';
      final subject = cubit();
      final mic = MicCubit(
        listener,
        FakeMicPermission(access: access),
        cloudConsent: consent,
      );
      addTearDown(mic.close);
      await tester.pumpLocalized(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: subject),
            BlocProvider.value(value: mic),
          ],
          child: ConversationPage(
            onClose: onClose ?? () {},
            onDone: onDone ?? () {},
          ),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await subject.start();
      await settle(tester);
      return subject;
    }

    /// «لم أسمعك» or the refusal covers the bar a moment.
    Future<void> startChat(WidgetTester tester) async {
      await tester.tap(find.text('talk_start'.tr()));
      await settle(tester);
    }

    testWidgets('the intro: who, the role and the tasks', (tester) async {
      await pump(tester);

      expect(find.text('Jake'), findsOneWidget);
      expect(find.text('talk_your_role'.tr()), findsOneWidget);
      expect(find.text('talk_ai_voice'.tr()), findsOneWidget);
      for (final task in mockScenario().tasks) {
        expect(find.text(task.text), findsOneWidget);
      }
    });

    testWidgets('spoken, read as a draft, sent: a task is done', (
      tester,
    ) async {
      await pump(tester);
      await startChat(tester);
      expect(find.text(mockScenario().opening.single.english), findsOneWidget);
      expect(find.text('talk_try_saying'.tr()), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('talk_speak'.tr()));
      await tester.pump();
      listener.finish();
      await tester.pump();

      expect(find.byType(DraftBubble), findsOneWidget);
      await tester.tap(find.text('talk_send'.tr()));
      await tester.pump();

      expect(find.text(mockReplies().first.line.english), findsOneWidget);
      expect(find.byType(TaskPanel), findsOneWidget);
      await settle(tester);
      expect(find.byType(TaskPanel), findsNothing);
    });

    testWidgets('«ساعدني» opens the nudge of this turn, stays while the '
        'learner speaks, and folds with the next reply', (tester) async {
      final subject = await pump(tester);
      await startChat(tester);
      expect(find.text('talk_hint'.tr()), findsNothing);

      subject.sendTyped('This box is fragile.');
      await settle(tester);
      final hint = mockReplies().first.hint!;
      expect(find.text(hint.arabic), findsNothing);
      await tester.tap(find.text('talk_hint'.tr()));
      await settle(tester);
      expect(find.text(hint.arabic), findsOneWidget);
      expect(find.text('${hint.starter} …'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('talk_speak'.tr()));
      await tester.pump();
      expect(find.text(hint.arabic), findsOneWidget);
      listener.finish();
      await tester.pump();
      await subject.sendDraft();
      await settle(tester);
      expect(find.byType(HintCard), findsNothing);
      expect(find.text('talk_hint'.tr()), findsOneWidget);
    });

    testLayouts('«ساعدني» open fits, with suggestions and with none', (
      tester,
      layout,
    ) async {
      talk.replies = [
        for (final (index, reply) in mockReplies().indexed)
          TalkReply(
            line: reply.line,
            tasksDone: const {},
            suggestions: index == 0 ? reply.suggestions : const [],
            hint: const TalkHint(
              arabic:
                  'اشكره على مساعدته، ثم اسأله إن كان يريد كوبًا من الماء '
                  'قبل أن يكمل نقل الصناديق.',
              starter: 'Thank you, would you',
            ),
            turnsLeft: 5,
          ),
      ];
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      await startChat(tester);
      for (var turn = 0; turn < 2; turn++) {
        subject.sendTyped('Line $turn');
        await settle(tester);
        await tester.tap(find.text('talk_hint'.tr()));
        await settle(tester);
        expect(find.byType(HintCard), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('the words show while they are said, then are the draft in '
        'their place; a voice playing stops first', (tester) async {
      await pump(tester);
      await startChat(tester);
      await tester.tap(find.bySemanticsLabel('talk_speak'.tr()));
      await tester.pump();
      expect(
        listener.targets.single,
        const SpeechTarget.conversation('conv_1'),
      );
      expect(
        find.descendant(
          of: find.byType(LiveBubble),
          matching: find.text('talk_listening'.tr()),
        ),
        findsOneWidget,
      );

      listener.onWords!('Jake, this box');
      await tester.pump();
      expect(find.text('Jake, this box'), findsOneWidget);
      // The clock's second keeps them.
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Jake, this box'), findsOneWidget);

      listener
        ..onWords!('Jake, this box is very fragile')
        ..onEnded!();
      await tester.pump();
      expect(find.text('Jake, this box is very fragile'), findsOneWidget);
      expect(find.byType(Suggestions), findsNothing);
      listener.finish();
      await tester.pump();
      expect(find.byType(LiveBubble), findsNothing);
      expect(find.byType(DraftBubble), findsOneWidget);
      expect(find.text('Jake, this box is very fragile.'), findsOneWidget);
      await settle(tester);
    });

    testWidgets('the cloud asks first; «no» still listens', (tester) async {
      final consent = FakeCloudSpeechConsent();
      await pump(tester, consent: consent);
      await startChat(tester);
      await tester.tap(find.bySemanticsLabel('talk_speak'.tr()));
      await settle(tester);
      expect(listener.targets, isEmpty);

      await tester.tap(find.text('cloud_speech_no'.tr()));
      await settle(tester);
      expect(consent.answers, [false]);
      expect(listener.listening, isTrue);
      listener.finish();
      await settle(tester);
    });

    testWidgets('a line isn\'t played into the open microphone', (
      tester,
    ) async {
      await pump(tester);
      await startChat(tester);
      await tester.tap(find.bySemanticsLabel('talk_speak'.tr()));
      await tester.pump();
      final played = player.loaded.length;
      await tester.tap(find.byType(SayButton).first);
      await tester.pump();
      expect(player.loaded, hasLength(played));
      listener.finish();
      await settle(tester);
    });

    testLayouts('the words so far fit', (tester, layout) async {
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      await startChat(tester);
      subject.sendTyped('Careful, please!');
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('talk_speak'.tr()));
      await tester.pump();
      expect(tester.takeException(), isNull);
      listener.onWords!(
        'Can you put it in the kitchen, next to the big window, and then '
        'come back for the other two boxes',
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LiveBubble), findsOneWidget);
      expect(tester.takeException(), isNull);
      listener.finish();
      await settle(tester);
    });

    testWidgets('typed instead, and translated', (tester) async {
      await pump(tester);
      await startChat(tester);

      await tester.tap(find.byTooltip('talk_type_instead'.tr()));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Careful, please!');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('talk_send'.tr()));
      await settle(tester);

      expect(talk.said.single.$3, SaidVia.keyboard);
      expect(find.bySemanticsLabel('talk_typed'.tr()), findsOneWidget);

      await tester.tap(find.text('talk_translate'.tr()).first);
      await tester.pump();
      expect(find.text(mockScenario().opening.single.arabic), findsOneWidget);
    });

    /// «اعرض المحادثة كاملة» is under the notes.
    Future<void> openFull(WidgetTester tester) async {
      final link = find.text('talk_show_full'.tr());
      await tester.scrollUntilVisible(
        link,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(link);
    }

    String summaryTitle() =>
        'talk_summary_title'.tr(namedArgs: {'name': 'Jake'});

    testWidgets('ending asks first, then the summary', (tester) async {
      await pump(tester);
      await startChat(tester);

      await tester.tap(find.byTooltip('talk_end_label'.tr()));
      await settle(tester);
      await tester.tap(find.text('talk_keep_on'.tr()));
      await settle(tester);
      expect(find.text(summaryTitle()), findsNothing);

      await tester.tap(find.byTooltip('talk_end_label'.tr()));
      await settle(tester);
      await tester.tap(find.text('talk_end_now'.tr()));
      await settle(tester);

      expect(find.text(summaryTitle()), findsOneWidget);
      expect(talk.ended.single, 'conv_1');
    });

    for (final (failure, text) in [
      (const RateLimitFailure(code: 'ai.daily_limit'), 'talk_quota_tomorrow'),
      (const ValidationFailure(code: 'ai.off'), 'talk_ai_unavailable'),
    ]) {
      testWidgets('the assistant can\'t answer: $text', (tester) async {
        talk.startFailure = failure;
        await pump(tester);
        await tester.tap(find.text('talk_start'.tr()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text(text.tr()), findsOneWidget);
      });
    }

    testWidgets('nothing can start: on at once', (tester) async {
      var done = 0;
      talk.scenario = mockScenario(canStart: false);
      await pump(tester, onDone: () => done++);

      expect(done, 1);
    });

    Future<ConversationCubit> summary(
      WidgetTester tester, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
      VoidCallback? onDone,
    }) async {
      final subject = await pump(
        tester,
        locale: locale,
        size: size,
        themeMode: themeMode,
        onDone: onDone,
      );
      await startChat(tester);
      for (final line in [
        'Jake, this box is very fragile, you put it slow.',
        'Can you put it in kitchen?',
      ]) {
        subject.sendTyped(line);
        await settle(tester);
      }
      subject.finish();
      await settle(tester);
      return subject;
    }

    testWidgets('the character\'s leave stays in the whole conversation', (
      tester,
    ) async {
      final subject = await pump(tester);
      await startChat(tester);
      subject.sendTyped('Jake, this box is very fragile.');
      await settle(tester);
      talk.stopped = true;
      subject.sendTyped('Can you put it in kitchen?');
      await settle(tester);
      expect(find.text('talk_closing_en'.tr()), findsOneWidget);

      subject.finish();
      await settle(tester);
      await openFull(tester);
      await settle(tester);

      expect(find.text('talk_full_title'.tr()), findsOneWidget);
      expect(find.text('talk_closing_en'.tr()), findsOneWidget);
    });

    testWidgets('the summary: tasks, better ways to say, and what is left '
        'leads', (tester) async {
      var done = 0;
      await summary(tester, onDone: () => done++);

      expect(
        find.text('talk_done_of'.tr(namedArgs: {'done': '2', 'total': '3'})),
        findsOneWidget,
      );
      expect(find.byType(BetterCard), findsNWidgets(2));
      expect(
        find.text(contentText('الصفة والظرف: slow و slowly')),
        findsOneWidget,
      );
      expect(find.text('talk_added_concepts'.tr()), findsOneWidget);
      final retry = tester.getTopLeft(find.text('talk_retry'.tr()));
      final finished = tester.getTopLeft(find.text('talk_finished'.tr()));
      expect(retry.dx, greaterThan(finished.dx));

      await tester.tap(find.text('talk_finished'.tr()));
      expect(done, 1);
    });

    testWidgets('nothing to say better: it says so', (tester) async {
      talk.notesAnswers = [const Ok(TalkNotes(status: NotesStatus.ready))];
      await summary(tester);

      expect(find.text('talk_all_clear'.tr()), findsOneWidget);
      expect(find.text('talk_better'.tr()), findsNothing);
    });

    testWidgets('a correction with no concept has no chip for one', (
      tester,
    ) async {
      talk.notesAnswers = [
        const Ok(
          TalkNotes(
            status: NotesStatus.ready,
            notes: [
              BetterSaying(
                said: 'He go home',
                before: 'He ',
                fix: 'goes',
                after: ' home',
              ),
            ],
          ),
        ),
      ];
      await summary(tester);

      expect(find.byType(BetterCard), findsOneWidget);
      expect(find.byType(ConceptTag), findsNothing);
      expect(find.text('talk_added_concepts'.tr()), findsNothing);
    });

    testWidgets('notes on their way, then not reached', (tester) async {
      talk.notesAnswers = [const Err(NetworkFailure())];
      final subject = await pump(tester);
      await startChat(tester);
      subject.sendTyped('Careful, please!');
      await settle(tester);
      subject.finish();
      await tester.pump();
      await tester.pump();

      expect(find.text('talk_notes_pending'.tr()), findsOneWidget);
      await settle(tester);
      expect(find.text('talk_notes_later'.tr()), findsOneWidget);
    });

    testWidgets('the whole conversation: a dotted line opens its better form', (
      tester,
    ) async {
      await summary(tester);

      await openFull(tester);
      await settle(tester);
      expect(find.text('talk_full_title'.tr()), findsOneWidget);
      expect(find.text('talk_better_form'.tr()), findsNothing);

      await tester.tap(find.text('Can you put it in kitchen?'));
      await settle(tester);
      expect(find.text('talk_better_form'.tr()), findsOneWidget);

      await tester.tap(find.byTooltip('common_back'.tr()));
      await settle(tester);
      expect(find.text(summaryTitle()), findsOneWidget);
    });

    testWidgets('written, the microphone refused: the sentence can be let '
        'go, so the turn is never stuck', (tester) async {
      talk.scenario = mockWrittenScenario();
      await pump(tester, access: MicAccess.denied);
      await startChat(tester);
      expect(find.text('talk_skip_sentence'.tr()), findsNothing);

      await tester.tap(find.bySemanticsLabel('talk_say_sentence'.tr()));
      await settle(tester);
      // Its word stands over the messages, clear of the way past it, and goes.
      final notice = find.text('lesson_mic_denied'.tr());
      expect(
        tester.getRect(find.byType(SnackBar)).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.text('talk_skip_sentence'.tr())).top,
        ),
      );
      await tester.pump(const Duration(seconds: 9));
      await settle(tester);
      expect(notice, findsNothing);
      await tester.tap(find.text('talk_skip_sentence'.tr()));
      await settle(tester);

      expect(find.byType(ChooseCards), findsOneWidget);
    });

    testWidgets('written, a phone that hears nothing: after the third try the '
        'sentence can be let go', (tester) async {
      talk.scenario = mockWrittenScenario();
      await pump(tester);
      listener.says = null;
      await startChat(tester);

      for (var tries = 0; tries < 3; tries++) {
        expect(find.text('talk_skip_sentence'.tr()), findsNothing);
        await tester.tap(find.bySemanticsLabel('talk_say_sentence'.tr()));
        await tester.pump();
        listener.finish();
        await settle(tester);
      }

      expect(find.text('talk_skip_sentence'.tr()), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('written: repeat, then choose a reply that flies in', (
      tester,
    ) async {
      talk.scenario = mockWrittenScenario();
      await pump(tester);
      await startChat(tester);
      expect(find.byType(RepeatCard), findsOneWidget);
      expect(find.text('talk_kind_written'.tr()), findsOneWidget);

      listener.says = 'How much is this bag';
      await tester.tap(find.bySemanticsLabel('talk_say_sentence'.tr()));
      await tester.pump();
      listener.finish();
      await tester.pump();
      expect(
        find.text('talk_heard'.plural(5, namedArgs: {'heard': '5'})),
        findsOneWidget,
      );
      await settle(tester);

      expect(find.byType(ChooseCards), findsOneWidget);
      await tester.tap(find.text('I\'ll take it, please.'));
      await tester.pump();
      expect(find.byType(FlyIn), findsOneWidget);
      await settle(tester);
      expect(find.text('Great choice! Here you are.'), findsOneWidget);
    });

    testLayouts('a reply that didn\'t arrive, then the character\'s leave, '
        'fit', (tester, layout) async {
      talk.failingTurns = 1;
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      await startChat(tester);
      subject.sendTyped('Careful, please!');
      await settle(tester);
      expect(find.text('talk_reply_failed'.tr()), findsOneWidget);
      expect(find.text('talk_resend'.tr()), findsOneWidget);
      expect(tester.takeException(), isNull);

      talk.stopped = true;
      await subject.retry();
      await settle(tester);
      expect(find.text('talk_closing_en'.tr()), findsOneWidget);
      expect(find.text('talk_reply_failed'.tr()), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testLayouts('every stage fits', (tester, layout) async {
      talk.failingTurns = 1;
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      expect(tester.takeException(), isNull);
      await startChat(tester);
      subject.heard('Jake, this box is very fragile.');
      await settle(tester);
      expect(tester.takeException(), isNull);
      await subject.sendDraft();
      await settle(tester);
      expect(tester.takeException(), isNull);
      await subject.retry();
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (var turn = 1; turn < 3; turn++) {
        await settle(tester);
        subject.sendTyped('Line $turn');
        await tester.pump();
      }
      await settle(tester);
      expect(find.byType(ChatEnded), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('talk_summary'.tr()));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await openFull(tester);
      await settle(tester);
      await tester.tap(find.text('Line 1'));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });

    testLayouts('a sentence to let go fits', (tester, layout) async {
      talk.scenario = mockWrittenScenario();
      await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
        access: MicAccess.denied,
      );
      await startChat(tester);
      await tester.tap(find.bySemanticsLabel('talk_say_sentence'.tr()));
      await settle(tester);

      expect(find.text('talk_skip_sentence'.tr()), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testLayouts('a written conversation and its summary fit', (
      tester,
      layout,
    ) async {
      talk.scenario = mockWrittenScenario();
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      await startChat(tester);
      subject.heard('How much is this');
      await tester.pump();
      expect(tester.takeException(), isNull);
      await settle(tester);
      expect(tester.takeException(), isNull);
      subject.choose(1);
      await settle(tester);
      subject.choose(1);
      await settle(tester);
      expect(find.byType(ChatEnded), findsOneWidget);
      expect(tester.takeException(), isNull);
      subject.finish();
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
