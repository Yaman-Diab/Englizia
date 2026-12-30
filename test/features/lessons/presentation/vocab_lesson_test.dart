import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/widgets/letter_panel.dart';
import 'package:englizia/core/network/api_client.dart';
import 'package:englizia/core/network/json_reader.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/data/datasources/lesson_remote_data_source.dart';
import 'package:englizia/features/lessons/data/models/vocabulary_model.dart';
import 'package:englizia/features/lessons/domain/entities/vocabulary.dart';
import 'package:englizia/features/lessons/presentation/vocabulary/cubit/vocab_lesson_cubit.dart';
import 'package:englizia/features/lessons/presentation/vocabulary/pages/vocab_lesson_page.dart';
import 'package:englizia/features/lessons/presentation/vocabulary/widgets/vocab_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

const _settled = Duration(seconds: 1);

final _content = vocabularyFromJson(
  asJsonMap(
    ApiClient.unwrap(
      jsonDecode(File(LessonFakeDataSource.vocabularyAsset).readAsStringSync()),
    ),
  ),
)!;

void main() {
  setUpAll(initLocalizationForTests);

  late FakeLessonRepository lessons;
  late FakeClipPlayer player;
  late FakeDeviceVolume volume;
  late FakeScreenAwake screen;

  setUp(() {
    lessons = FakeLessonRepository(exercises: const [])..vocabulary = _content;
    player = FakeClipPlayer(length: const Duration(milliseconds: 900));
    volume = FakeDeviceVolume();
    screen = FakeScreenAwake();
  });

  VocabLessonCubit cubit() {
    final subject = VocabLessonCubit(
      lessons,
      player,
      volume,
      screen: screen,
      lessonId: 'les',
    );
    addTearDown(subject.close);
    return subject;
  }

  group('the cards', () {
    test('the first word is said as it shows, with its ring', () async {
      final subject = cubit();
      await subject.start();
      await Future<void>.delayed(Duration.zero);

      expect(subject.state.load, LoadStatus.ready);
      expect(player.loaded.single, _content.words.first.audioUrl);
      expect(subject.state.wordRun?.length, const Duration(milliseconds: 900));
    });

    test('the next two cards’ sounds are asked for ahead', () async {
      final subject = cubit();
      await subject.start();
      subject.soundsAhead(2);

      expect(lessons.ahead, [
        for (final word in _content.words.skip(1).take(2))
          for (final url in [word.audioUrl, word.example?.audioUrl]) ?url,
      ]);
      expect(lessons.ahead, isNotEmpty);
    });

    test('a lesson with no cards says so', () async {
      lessons.vocabulary = null;
      final subject = cubit();
      await subject.start();

      expect(subject.state.load, LoadStatus.failure);
    });

    test('with the volume down nothing is said, and it says so', () async {
      volume = FakeDeviceVolume(muted: true);
      final subject = cubit();
      await subject.start();

      expect(subject.state.muted, isTrue);
      expect(player.loaded, isEmpty);

      volume.muted = false;
      await Future<void>.delayed(Duration.zero);
      expect(subject.state.muted, isFalse);
    });

    test('a sound that fails says so, and «إعادة» tries again', () async {
      player.fails = 1;
      final subject = cubit();
      await subject.start();
      await Future<void>.delayed(Duration.zero);

      expect(subject.state.audioFailed, isTrue);
      subject.next();
      expect(player.loaded, hasLength(1));

      await subject.retryAudio();
      expect(subject.state.audioFailed, isFalse);
      expect(player.loaded, hasLength(2));
    });

    test('«التالي» and the previous one say their word', () async {
      final subject = cubit();
      await subject.start();

      subject.next();
      await Future<void>.delayed(Duration.zero);
      expect(subject.state.index, 1);
      expect(player.loaded.last, _content.words[1].audioUrl);

      subject.previous();
      await Future<void>.delayed(Duration.zero);
      expect(subject.state.index, 0);
      expect(player.loaded.last, _content.words[0].audioUrl);

      subject.previous();
      expect(subject.state.index, 0);
    });

    test(
      'after the last card, the review, and the content is done once',
      () async {
        final subject = cubit();
        await subject.start();

        for (var i = 0; i < _content.words.length; i++) {
          subject.next();
        }
        expect(subject.state.review, isTrue);
        expect(lessons.contentDone, 1);

        subject
          ..again()
          ..next();
        for (var i = 1; i < _content.words.length; i++) {
          subject.next();
        }
        expect(lessons.contentDone, 1);
      },
    );

    test('«راجع البطاقات مرة أخرى» starts over', () async {
      final subject = cubit();
      await subject.start();
      for (var i = 0; i < _content.words.length; i++) {
        subject.next();
      }

      subject.again();

      expect(subject.state.review, isFalse);
      expect(subject.state.index, 0);
    });

    test('the example is said and its translation stays shown', () async {
      final subject = cubit();
      await subject.start();

      await subject.sayExample();
      expect(player.loaded.last, _content.words.first.example!.audioUrl);
      expect(subject.state.exampleRun, isNotNull);
      expect(subject.state.wordRun, isNull);

      subject.reveal();
      expect(subject.state.revealed, {0});
    });

    test('the star keeps the card in the word bank', () async {
      final subject = cubit();
      await subject.start();

      await subject.toggleSaved();
      expect(subject.state.saved, {_content.words.first.id});
      expect(subject.state.savedNotice, isTrue);
      expect(lessons.vocabSent.single.$2, isTrue);

      await subject.toggleSaved();
      expect(subject.state.saved, isEmpty);
      expect(lessons.vocabSent.last.$2, isFalse);
    });

    test('the review says a word without a ring', () async {
      final subject = cubit();
      await subject.start();

      await subject.sayWordAt(3);

      expect(player.loaded.last, _content.words[3].audioUrl);
      expect(subject.state.wordRun, isNull);
    });
  });

  group('how the cards show', () {
    const word = Duration(milliseconds: 900);

    Future<VocabLessonCubit> open([VocabPrefs? prefs]) async {
      if (prefs != null) lessons.vocabPrefs = prefs;
      final subject = VocabLessonCubit(
        lessons,
        player,
        volume,
        screen: screen,
        lessonId: 'les',
      );
      await subject.start();
      return subject;
    }

    testWidgets('a meaning to guess shows after a moment, or when asked', (
      tester,
    ) async {
      final subject = await open(const VocabPrefs(guessFirst: true));
      expect(subject.state.covered(0), isTrue);
      await tester.pump(VocabLessonCubit.guessHold);
      expect(subject.state.covered(0), isFalse);

      subject.next();
      expect(subject.state.covered(1), isTrue);
      subject.uncover();
      expect(subject.state.covered(1), isFalse);

      subject.previous();
      expect(subject.state.covered(0), isFalse, reason: 'shown already');
      unawaited(subject.close());
    });

    testWidgets('chosen while a card is read, it starts with the next', (
      tester,
    ) async {
      final subject = await open();
      await subject.setPrefs(const VocabPrefs(guessFirst: true));

      expect(lessons.vocabPrefs.guessFirst, isTrue, reason: 'kept');
      expect(subject.state.covered(0), isFalse);
      expect(subject.state.covered(1), isTrue);
      unawaited(subject.close());
    });

    testWidgets('slower: once by its button, or always', (tester) async {
      final subject = await open();
      await tester.pump();
      expect(player.lastSpeed, 1);

      await subject.sayWordSlowly();
      expect(player.lastSpeed, VocabLessonCubit.slowSpeed);
      expect(
        subject.state.wordRun?.length,
        const Duration(milliseconds: 1200),
        reason: 'the ring takes as long as the sound',
      );
      await subject.sayWord();
      expect(player.lastSpeed, 1);

      await subject.setPrefs(const VocabPrefs(slow: true));
      await subject.sayExample();
      expect(player.lastSpeed, VocabLessonCubit.slowSpeed);
      expect(subject.state.exampleRun?.speed, VocabLessonCubit.slowSpeed);
      unawaited(subject.close());
    });

    testWidgets('hands-free: each word and its example, to the review', (
      tester,
    ) async {
      final subject = await open();
      await tester.pump();
      player.loaded.clear();

      unawaited(subject.startHandsFree());
      await tester.pump();
      expect(player.loaded, [_content.words.first.audioUrl]);
      expect(screen.holds, 1, reason: 'nobody touches it meanwhile');
      await tester.pump(word);
      await tester.pump(VocabLessonCubit.handsFreeRest);
      expect(player.loaded.last, _content.words.first.example!.audioUrl);
      await tester.pump(word);
      await tester.pump(VocabLessonCubit.handsFreeRest);
      expect(subject.state.index, 1);

      for (var i = 0; i < 200 && !subject.state.review; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(subject.state.review, isTrue);
      expect(subject.state.handsFree, isFalse);
      expect(screen.holds, 0);
      expect(lessons.contentDone, 1);
      unawaited(subject.close());
    });

    testWidgets('hands-free stops at once, and a failed sound stops it', (
      tester,
    ) async {
      final subject = await open();
      await tester.pump();
      unawaited(subject.startHandsFree());
      await tester.pump();
      subject.stopHandsFree();
      expect(screen.holds, 0);
      final said = player.loaded.length;
      await tester.pump(const Duration(seconds: 20));
      expect(subject.state.handsFree, isFalse);
      expect(subject.state.index, 0);
      expect(player.loaded, hasLength(said));

      player.fails = 1;
      await subject.startHandsFree();
      expect(subject.state.handsFree, isFalse);
      expect(subject.state.audioFailed, isTrue);
      expect(screen.holds, 0);

      unawaited(subject.startHandsFree());
      await tester.pump();
      expect(screen.holds, 1);
      unawaited(subject.close());
      expect(screen.holds, 0, reason: 'left meanwhile');
    });

    testWidgets('a card gone to: those passed over come before the review', (
      tester,
    ) async {
      final subject = await open();
      final last = _content.words.length - 1;
      subject
        ..goTo(last)
        ..next();
      expect(subject.state.review, isFalse);
      expect(subject.state.index, 1, reason: 'the first not seen yet');
      for (var i = 1; i < last; i++) {
        expect(lessons.contentDone, 0);
        subject.next();
      }
      subject.next();
      expect(subject.state.review, isTrue);
      expect(lessons.contentDone, 1);
      unawaited(subject.close());
    });
  });

  group('page', () {
    var exits = 0;
    var started = 0;
    var words = 0;

    setUp(() {
      exits = 0;
      started = 0;
      words = 0;
    });

    Future<VocabLessonCubit> pump(
      WidgetTester tester, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      final subject = cubit();
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: VocabLessonPage(
            onExit: () => exits++,
            onStartExercises: () => started++,
            onShowWords: () async => words++,
          ),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await subject.start();
      await tester.pump();
      await tester.settleEntrance(_settled);
      return subject;
    }

    testLayouts('a card with no example and no sound shows neither', (
      tester,
      layout,
    ) async {
      lessons.vocabulary = const VocabContent(
        words: [
          VocabWord(
            id: 'w',
            word: 'between',
            arabic: 'بين',
            kind: VocabKind.preposition,
          ),
        ],
      );

      await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );

      expect(find.text('between'), findsWidgets);
      expect(find.text('vocab_kind_preposition'.tr()), findsOneWidget);
      expect(find.text('vocab_in_sentence'.tr()), findsNothing);
      expect(find.text('vocab_reveal'.tr()), findsNothing);
      expect(find.byTooltip('vocab_listen_word'.tr()), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('guess first: the word alone, then its meaning', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      lessons.vocabPrefs = const VocabPrefs(guessFirst: true);
      await pump(tester);
      final word = _content.words.first;
      Finder told(String text) =>
          find.bySemanticsLabel(RegExp(RegExp.escape(text)));

      expect(find.text('vocab_guess_show'.tr()), findsOneWidget);
      expect(
        told('vocab_card_covered_said'.tr(namedArgs: {'word': word.word})),
        findsOneWidget,
      );
      expect(told(word.arabic), findsNothing, reason: 'nor read out');

      await tester.tap(find.text('vocab_guess_show'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);
      expect(find.text('vocab_guess_show'.tr()), findsNothing);
      expect(told(word.arabic), findsWidgets);
      semantics.dispose();
    });

    testWidgets('hands-free: a touch anywhere stops it, and does no more', (
      tester,
    ) async {
      final subject = await pump(tester);
      await tester.tap(find.byTooltip('vocab_hands_free'.tr()));
      await tester.pump();
      expect(subject.state.handsFree, isTrue);
      expect(find.text('vocab_hands_free_hint'.tr()), findsOneWidget);

      await tester.tapAt(tester.getCenter(find.byType(VocabLessonPage)));
      await tester.pump();
      expect(subject.state.handsFree, isFalse);
      expect(subject.state.index, 0);
      expect(find.text('vocab_next'.tr()), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('the counter opens every word, to go to its card', (
      tester,
    ) async {
      final subject = await pump(tester);
      await tester.tap(
        find.text(
          'vocab_counter'.tr(
            namedArgs: {'at': '1', 'of': '${_content.words.length}'},
          ),
        ),
      );
      await tester.pump();
      await tester.settleEntrance(_settled);
      expect(find.text('vocab_all'.tr()), findsOneWidget);

      await tester.tap(find.text(_content.words[1].word).last);
      await tester.pump();
      await tester.settleEntrance(_settled);
      expect(find.text('vocab_all'.tr()), findsNothing);
      expect(subject.state.index, 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testLayouts('the choices, a covered card and hands-free fit', (
      tester,
      layout,
    ) async {
      lessons.vocabPrefs = const VocabPrefs(guessFirst: true);
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('vocab_settings'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);
      expect(find.text('vocab_guess_first'.tr()), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('reader_settings_done'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);

      await tester.tap(find.byTooltip('vocab_hands_free'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);
      expect(tester.takeException(), isNull);
      subject.stopHandsFree();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('an example with no translation offers none', (tester) async {
      lessons.vocabulary = const VocabContent(
        words: [
          VocabWord(
            id: 'w',
            word: 'barn',
            arabic: 'حظيرة',
            example: VocabExample(
              tokens: [
                VocabToken(id: 't0', text: 'The'),
                VocabToken(id: 't1', text: 'barn.'),
              ],
              highlighted: {'t1'},
            ),
          ),
        ],
      );

      await pump(tester);

      expect(find.text('vocab_in_sentence'.tr()), findsOneWidget);
      expect(find.text('barn.'), findsOneWidget);
      expect(find.text('vocab_reveal'.tr()), findsNothing);
    });

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(_settled);
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }

    Finder said(String text) => find.text(text);

    Finder top() => find.byWidgetPredicate(
      (widget) => widget is VocabCard && widget.onSave != null,
    );

    testWidgets('a card has its word, kind, meaning and example', (
      tester,
    ) async {
      await pump(tester);

      final first = _content.words.first;
      expect(find.descendant(of: top(), matching: said(first.word)), findsOne);
      expect(said('vocab_kind_noun'.tr()), findsWidgets);
      expect(said(first.arabic), findsWidgets);
      expect(said('vocab_reveal'.tr()), findsOneWidget);
      expect(said(first.example!.arabic!), findsNothing);
      expect(
        said('vocab_counter'.tr(namedArgs: {'at': '1', 'of': '6'})),
        findsOneWidget,
      );
      await leave(tester);
    });

    testWidgets('the translation shows when asked for', (tester) async {
      await pump(tester);

      await tester.tap(said('vocab_reveal'.tr()));
      await settle(tester);

      expect(said(_content.words.first.example!.arabic!), findsOneWidget);
      expect(said('vocab_reveal'.tr()), findsNothing);
      await leave(tester);
    });

    testWidgets('«التالي» moves on, and the previous one comes back', (
      tester,
    ) async {
      final subject = await pump(tester);

      await tester.tap(said('vocab_next'.tr()));
      await settle(tester);

      expect(subject.state.index, 1);
      expect(
        find.descendant(of: top(), matching: said(_content.words[1].word)),
        findsOne,
      );
      expect(
        said('vocab_counter'.tr(namedArgs: {'at': '2', 'of': '6'})),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('vocab_previous'.tr()));
      await settle(tester);
      expect(subject.state.index, 0);
      await leave(tester);
    });

    testWidgets('there is no previous card to the first', (tester) async {
      final subject = await pump(tester);

      await tester.tap(find.bySemanticsLabel('vocab_previous'.tr()));
      await settle(tester);

      expect(subject.state.index, 0);
      await leave(tester);
    });

    testWidgets('in Arabic, dragging right moves on and left comes back', (
      tester,
    ) async {
      final subject = await pump(tester);

      await tester.drag(top(), const Offset(220, 0));
      await settle(tester);
      expect(subject.state.index, 1);

      await tester.drag(top(), const Offset(-220, 0));
      await settle(tester);
      expect(subject.state.index, 0);
      await leave(tester);
    });

    testWidgets('in English, dragging left moves on', (tester) async {
      final subject = await pump(tester, locale: const Locale('en'));

      await tester.drag(top(), const Offset(-220, 0));
      await settle(tester);

      expect(subject.state.index, 1);
      await leave(tester);
    });

    testWidgets('a short drag springs back', (tester) async {
      final subject = await pump(tester);

      await tester.drag(top(), const Offset(60, 0));
      await settle(tester);

      expect(subject.state.index, 0);
      expect(tester.getTopLeft(top()).dx, moreOrLessEquals(20, epsilon: 1));
      await leave(tester);
    });

    testWidgets('back from «كلماتي», a word taken out of the bank there has '
        'no star here', (tester) async {
      final subject = await pump(tester);
      await tester.tap(find.bySemanticsLabel('reader_save'.tr()));
      await settle(tester);
      expect(subject.state.saved, isNotEmpty);

      // The bank names no word of this lesson any more.
      await tester.tap(said('reader_saved_show'.tr()));
      await settle(tester);

      expect(subject.state.saved, isEmpty);
      await leave(tester);
    });

    testWidgets('the star says it went to the word bank, with «اعرض»', (
      tester,
    ) async {
      await pump(tester);

      await tester.tap(find.bySemanticsLabel('reader_save'.tr()));
      await settle(tester);

      expect(said('reader_saved_notice'.tr()), findsOneWidget);
      await tester.tap(said('reader_saved_show'.tr()));
      expect(words, 1);
      await leave(tester);
    });

    testWidgets('a failed sound shows its strip, and «إعادة» clears it', (
      tester,
    ) async {
      player.fails = 1;
      await pump(tester);

      expect(said('vocab_audio_failed'.tr()), findsOneWidget);

      await tester.tap(said('vocab_retry'.tr()));
      await settle(tester);

      expect(said('vocab_audio_failed'.tr()), findsNothing);
      await leave(tester);
    });

    testWidgets('the volume note shows on the first card only', (tester) async {
      volume = FakeDeviceVolume(muted: true);
      final subject = await pump(tester);

      expect(said('vocab_muted'.tr()), findsOneWidget);

      subject.next();
      await settle(tester);
      expect(said('vocab_muted'.tr()), findsNothing);
      await leave(tester);
    });

    testWidgets('a word without a picture shows its first letter', (
      tester,
    ) async {
      final subject = await pump(tester);

      for (var i = 0; i < 5; i++) {
        subject.next();
      }
      await settle(tester);

      expect(
        find.descendant(of: top(), matching: find.byType(LetterPanel)),
        findsOneWidget,
      );
      await leave(tester);
    });

    testWidgets('the review lists the words and leads to the exercises', (
      tester,
    ) async {
      final subject = await pump(tester);
      await subject.toggleSaved();
      for (var i = 0; i < _content.words.length; i++) {
        subject.next();
      }
      await settle(tester);

      expect(said('vocab_review_title'.tr()), findsOneWidget);
      expect(said('vocab_review_counter'.tr()), findsOneWidget);

      await tester.tap(said(_content.words.first.word));
      await tester.pump();
      expect(player.loaded.last, _content.words.first.audioUrl);

      await tester.tap(said('vocab_start_exercises'.tr()));
      expect(started, 1);

      await tester.tap(said('vocab_again'.tr()));
      await settle(tester);
      expect(subject.state.review, isFalse);
      await leave(tester);
    });

    testWidgets('the way out', (tester) async {
      await pump(tester);

      await tester.tap(find.byIcon(Icons.close_rounded));

      expect(exits, 1);
      await leave(tester);
    });

    testWidgets('a reader hears the card whole', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);

      expect(
        find.bySemanticsLabel(RegExp('^barn، ${'vocab_kind_noun'.tr()}، ')),
        findsWidgets,
      );
      expect(find.bySemanticsLabel('vocab_reveal_said'.tr()), findsOneWidget);
      handle.dispose();
      await leave(tester);
    });

    testLayouts('every card and the review fit', (tester, layout) async {
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      for (var i = 0; i < _content.words.length; i++) {
        subject.reveal();
        await subject.toggleSaved();
        await settle(tester);
        expect(tester.takeException(), isNull);
        subject.next();
      }
      await settle(tester);
      expect(tester.takeException(), isNull);
      await leave(tester);
    });
  });
}
