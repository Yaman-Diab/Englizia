import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/app/shell/tab_shell.dart';
import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/core/design_system/widgets/note_box.dart';
import 'package:englizia/core/design_system/widgets/say_button.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/reader_content.dart';
import 'package:englizia/features/practice/domain/entities/word_bank.dart';
import 'package:englizia/features/practice/presentation/practice/cubit/practice_cubit.dart';
import 'package:englizia/features/practice/presentation/practice/pages/practice_page.dart';
import 'package:englizia/features/practice/presentation/practice/widgets/word_garden.dart';
import 'package:englizia/features/practice/presentation/review/cubit/review_cubit.dart';
import 'package:englizia/features/practice/presentation/review/pages/review_page.dart';
import 'package:englizia/features/practice/presentation/widgets/word_parts.dart';
import 'package:englizia/features/practice/presentation/words/cubit/my_words_cubit.dart';
import 'package:englizia/features/practice/presentation/words/pages/my_words_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_practice_repository.dart';
import '../../../helpers/fakes.dart';
import '../../../helpers/notifications.dart';
import '../../../helpers/pump_app.dart';

final _today = DateTime(2026, 11, 2, 10);
const _settled = Duration(seconds: 1);

void main() {
  setUpAll(initLocalizationForTests);

  late FakePracticeRepository practice;
  late FakeClipPlayer player;

  setUp(() {
    practice = FakePracticeRepository(bank: mockBank(_today), now: _today);
    player = FakeClipPlayer();
  });

  WordBank laterBank() => practice.bank!.copyWith(
    words: [
      for (final word in practice.bank!.words)
        word.copyWith(dueAt: DateTime(2026, 11, 3)),
    ],
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(_settled);
  }

  Finder said(String text) => find.text(text);

  group('the tab', () {
    PracticeCubit cubit() {
      final subject = PracticeCubit(practice, now: () => _today);
      addTearDown(subject.close);
      return subject;
    }

    test('the bank, what is due, and the badge with the concepts', () async {
      final subject = cubit();
      await subject.start();

      expect(subject.state.load, LoadStatus.ready);
      expect(subject.state.due, 9);
      expect(subject.state.badge, 12);
    });

    test('the server’s concepts, counted by the mistake bank, show on the '
        'row and the badge; none to see is no row', () async {
      int? concepts = 2;
      final subject = PracticeCubit(
        practice,
        now: () => _today,
        conceptsDue: () async => concepts,
      );
      addTearDown(subject.close);
      await subject.start();

      expect(subject.state.bank!.conceptsDue, 2);
      expect(subject.state.badge, 11);

      concepts = null;
      await subject.refresh();
      expect(subject.state.bank!.conceptsDue, isNull);
      expect(subject.state.badge, 9);
    });

    test('the kept bank shows at once; offline it stays', () async {
      practice.failure = const NetworkFailure();
      final subject = cubit();
      await subject.start();

      expect(subject.state.load, LoadStatus.ready);
    });

    test('nothing kept and no connection says so', () async {
      practice
        ..bank = null
        ..failure = const NetworkFailure();
      final subject = cubit();
      await subject.start();

      expect(subject.state.load, LoadStatus.failure);
    });

    ReaderContent? opened;
    setUp(() => opened = null);

    Future<PracticeCubit> pump(
      WidgetTester tester, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
      void Function()? onReview,
      void Function()? onWords,
    }) async {
      final subject = cubit();
      final notifications = await inAppNotifications();
      await tester.pumpLocalized(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: subject),
            BlocProvider.value(value: notifications),
          ],
          child: BlocSelector<PracticeCubit, PracticeState, int>(
            selector: (state) => state.badge,
            builder: (context, badge) => TabShell(
              current: AppTab.practice,
              badges: {AppTab.practice: badge},
              onSelect: (_) {},
              child: PracticePage(
                onReview: () async => onReview?.call(),
                onWords: () async => onWords?.call(),
                onConcepts: () async {},
                onSentences: (sentences) => opened = sentences,
              ),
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

    testWidgets('the saved sentences open with their lessons; with none, '
        'no row leads there', (tester) async {
      await pump(tester);
      final row = said('practice_sentences_title'.tr());
      await tester.ensureVisible(row);
      await tester.tap(row);
      expect(opened?.sentences, hasLength(12));
      expect(opened?.sources.first.title, isNotEmpty);

      practice.bank = practice.bank!.copyWith(words: const []);
      await pump(tester);
      expect(said('practice_sentences_title'.tr()), findsNothing);
    });

    testWidgets('the bank, its boxes, and the way to review', (tester) async {
      var reviews = 0;
      var lists = 0;
      await pump(tester, onReview: () => reviews++, onWords: () => lists++);

      expect(said('practice_words_count'.plural(12)), findsOneWidget);
      expect(find.bySemanticsLabel('practice_due'.plural(9)), findsOneWidget);
      expect(find.byType(StrengthChart), findsOneWidget);
      expect(said('practice_concepts'.plural(3)), findsOneWidget);
      expect(said('practice_sentences'.plural(12)), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'tab_with_badge'.tr(
            namedArgs: {'tab': 'tab_practice'.tr(), 'count': '12'},
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(said('practice_review'.tr()));
      await tester.tap(said('practice_all_words'.tr()));
      await settle(tester);
      expect(reviews, 1);
      expect(lists, 1);
    });

    testWidgets('nothing due: the guide asleep, and reviewing anyway', (
      tester,
    ) async {
      practice.bank = laterBank();
      await pump(tester);

      expect(said('practice_none_due'.tr()), findsOneWidget);
      expect(said('practice_review_anyway'.tr()), findsOneWidget);
      expect(said('practice_review'.tr()), findsNothing);
    });

    testWidgets('a new learner learns where words come from', (tester) async {
      practice.bank = const WordBank(words: []);
      await pump(tester);

      expect(said('practice_new'.tr()), findsOneWidget);
      expect(said('practice_review'.tr()), findsNothing);
      expect(said('practice_concepts'.plural(0)), findsNothing);
    });

    testLayouts('it fits', (tester, layout) async {
      for (final bank in [
        mockBank(_today),
        laterBank(),
        const WordBank(words: []),
      ]) {
        practice.bank = bank;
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

  group('a review', () {
    ReviewCubit cubit() {
      final subject = ReviewCubit(practice, player, now: () => _today)..start();
      addTearDown(subject.close);
      return subject;
    }

    test('from «تدرّب» it starts at once from the bank kept; from home it '
        'asks for the bank first', () async {
      final kept = practice.bank!;
      final atOnce = ReviewCubit(practice, player, now: () => _today);
      addTearDown(atOnce.close);
      unawaited(atOnce.start());
      expect(atOnce.state.load, LoadStatus.ready);
      expect(atOnce.state.words, isNotEmpty);

      // Home's count is the server's: a word due there and not on the phone.
      practice.bank = kept.copyWith(words: kept.words.take(2).toList());
      final fromHome = ReviewCubit(practice, player, now: () => _today);
      addTearDown(fromHome.close);
      final starting = fromHome.start(refresh: true);
      expect(fromHome.state.load, LoadStatus.loading);
      await starting;

      expect(fromHome.state.load, LoadStatus.ready);
      expect(fromHome.state.words, hasLength(2));
    });

    test('with no bank on the phone it is asked for, and a failure with '
        'nothing to review says so', () async {
      final bank = practice.bank;
      practice.bank = null;
      practice.failure = const NetworkFailure();
      final subject = ReviewCubit(practice, player, now: () => _today);
      addTearDown(subject.close);

      await subject.start();
      expect(subject.state.load, LoadStatus.failure);
      expect(subject.state.failure, isA<NetworkFailure>());

      practice
        ..bank = bank
        ..failure = null;
      await subject.start(refresh: true);
      expect(subject.state.load, LoadStatus.ready);
      expect(subject.state.words, isNotEmpty);
    });

    test(
      'from home with the server out of reach, the bank kept serves',
      () async {
        practice.failure = const ServerFailure();
        final subject = ReviewCubit(practice, player, now: () => _today);
        addTearDown(subject.close);

        await subject.start(refresh: true);

        expect(subject.state.load, LoadStatus.ready);
        expect(subject.state.words, isNotEmpty);
      },
    );

    test('a card turns with its sound, once', () {
      final sounds = FakeSoundPlayer();
      final subject = ReviewCubit(
        practice,
        player,
        now: () => _today,
        sounds: sounds,
      )..start();
      addTearDown(subject.close);

      subject
        ..flip()
        ..flip();

      expect(sounds.played, [AppSound.cardFlip]);
    });

    test(
      'it takes the words due, and turning comes before answering',
      () async {
        final subject = cubit();

        expect(subject.state.words, hasLength(9));
        await subject.answer(known: true);
        expect(practice.answers, isEmpty);

        subject.flip();
        await subject.answer(known: true);
        final first = subject.state.words.first;
        expect(practice.answers.single, (first.id, true));
        expect(
          subject.state.flash,
          ReviewFlash(known: true, days: [1, 3, 7, 14, 30][first.box]),
        );

        subject.next();
        expect(subject.state.index, 1);
        expect(subject.state.flipped, isFalse);
      },
    );

    test('«لم أعرفها» comes back tomorrow, and the end counts', () async {
      final subject = cubit();
      final total = subject.state.words.length;

      for (var i = 0; i < total; i++) {
        subject.flip();
        await subject.answer(known: i.isEven);
        if (i == 1) {
          expect(subject.state.flash, const ReviewFlash(known: false, days: 1));
        }
        subject.next();
      }

      expect(subject.state.done, isTrue);
      expect(subject.state.known, (total + 1) ~/ 2);
    });

    test('the last card answered ends the session with its sound', () async {
      final sounds = FakeSoundPlayer();
      final subject = ReviewCubit(
        practice,
        player,
        now: () => _today,
        sounds: sounds,
      );
      await subject.start();
      addTearDown(subject.close);
      final total = subject.state.words.length;

      for (var i = 0; i < total; i++) {
        subject.flip();
        await subject.answer(known: true);
        expect(sounds.played, isNot(contains(AppSound.lessonComplete)));
        subject.next();
      }

      expect(subject.state.done, isTrue);
      expect(sounds.played.last, AppSound.lessonComplete);
      expect(
        sounds.played.where((s) => s == AppSound.lessonComplete),
        hasLength(1),
      );
    });

    test('the word and its sentence are said', () async {
      final subject = cubit();

      await subject.sayWord();
      await subject.saySentence();

      expect(player.loaded, [
        subject.state.word!.audioUrl,
        subject.state.word!.sentenceAudioUrl,
      ]);
    });

    test('a span’s sentence is its stretch of the lesson’s sound', () async {
      final first = practice.bank!.words.first;
      practice.bank = practice.bank!.copyWith(
        words: [
          BankWord(
            id: first.id,
            word: first.word,
            arabic: first.arabic,
            box: first.box,
            dueAt: first.dueAt,
            sentenceAudioUrl: 'https://example.com/lesson.mp3',
            sentenceFrom: const Duration(milliseconds: 18467),
            sentenceTo: const Duration(milliseconds: 22319),
          ),
        ],
      );
      final subject = cubit();

      await subject.saySentence();

      expect(player.loaded.single, 'https://example.com/lesson.mp3');
      expect(player.stretches.single, (
        const Duration(milliseconds: 18467),
        const Duration(milliseconds: 22319),
      ));
    });

    test('«راجع على أي حال» is practice alone: each card keeps its day, '
        'and says how far that is', () async {
      practice.bank = laterBank();
      final subject = cubit();
      final card = subject.state.word!;

      expect(subject.state.free, isTrue);
      subject.flip();
      await subject.answer(known: true);

      expect(subject.state.flash, const ReviewFlash(known: true, days: 1));
      expect(
        practice.bank!.words.firstWhere((word) => word.id == card.id),
        card,
      );
    });

    test('leaving sends what waits', () async {
      await cubit().close();

      expect(practice.sends, 1);
    });

    Future<ReviewCubit> pump(
      WidgetTester tester, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
      VoidCallback? onExit,
    }) async {
      final subject = cubit();
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: ReviewPage(onExit: onExit ?? () {}),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await settle(tester);
      return subject;
    }

    testWidgets('the face, then the back, by the button or the card', (
      tester,
    ) async {
      final subject = await pump(tester);
      final word = subject.state.word!;

      expect(said(word.word), findsOneWidget);
      expect(said('practice_tap_meaning'.tr()), findsOneWidget);
      expect(said(word.arabic), findsNothing);

      await tester.tap(said(word.word));
      await settle(tester);

      expect(said(word.arabic), findsOneWidget);
      expect(said('practice_known'.tr()), findsOneWidget);
      expect(said('practice_again'.tr()), findsOneWidget);
      expect(
        said('practice_from'.tr(namedArgs: {'title': word.lessonTitle!})),
        findsOneWidget,
      );
    });

    testWidgets('an answer leaves its line, then the next card', (
      tester,
    ) async {
      final subject = await pump(tester);
      await tester.tap(said('practice_flip'.tr()));
      await settle(tester);

      await tester.tap(said('practice_again'.tr()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(said('practice_see_in'.plural(1)), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(subject.state.index, 1);
      expect(said('practice_flip'.tr()), findsOneWidget);
    });

    testWidgets('a word from a video shows its clip, not yet to open', (
      tester,
    ) async {
      final subject = await pump(tester);
      while (subject.state.word?.moment == null) {
        subject.flip();
        await subject.answer(known: true);
        subject.next();
      }
      subject.flip();
      await settle(tester);

      expect(said('practice_watch_clip'.tr()), findsOneWidget);
      expect(said('practice_soon'.tr()), findsOneWidget);
    });

    testWidgets('the end, and «انتهيت»', (tester) async {
      var exits = 0;
      final subject = await pump(tester, onExit: () => exits++);
      while (!subject.state.done) {
        subject.flip();
        await subject.answer(known: true);
        subject.next();
      }
      await settle(tester);

      expect(said('practice_done'.plural(9)), findsOneWidget);
      expect(said('practice_done_up'.plural(9)), findsOneWidget);
      expect(said('practice_done_again'.plural(0)), findsOneWidget);

      await tester.tap(said('practice_finish'.tr()));
      expect(exits, 1);
    });

    testWidgets('after «راجع على أي حال» the end counts the cards, and '
        'claims no move', (tester) async {
      practice.bank = laterBank();
      final subject = await pump(tester);
      while (!subject.state.done) {
        subject.flip();
        await subject.answer(known: true);
        subject.next();
      }
      await settle(tester);

      final cards = subject.state.answers.length;
      expect(said('practice_done'.plural(cards)), findsOneWidget);
      expect(said('practice_done_up'.plural(cards)), findsNothing);
      expect(said('practice_done_again'.plural(0)), findsNothing);
    });

    testLayouts('face, back and end fit', (tester, layout) async {
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      subject.flip();
      await settle(tester);
      expect(tester.takeException(), isNull);
      while (!subject.state.done) {
        subject.flip();
        await subject.answer(known: false);
        subject.next();
      }
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('a word’s back', () {
    final word = BankWord(
      id: 'bw_bigger',
      word: 'bigger',
      arabic: 'أكبر',
      kind: WordKind.word,
      note: 'bigger صيغة المقارنة من big.',
      sentence: 'The barn is bigger than the house.',
      highlighted: const {3},
      box: 1,
      dueAt: _today,
    );

    Future<void> pump(
      WidgetTester tester,
      BankWord word, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
    }) => tester.pumpLocalized(
      Scaffold(
        body: SingleChildScrollView(
          child: WordBack(word: word, onSayWord: () {}, onSaySentence: () {}),
        ),
      ),
      locale: locale,
      size: size,
      themeMode: themeMode,
    );

    testWidgets('the team’s note, under the meaning and over the sentence', (
      tester,
    ) async {
      await pump(tester, word);

      expect(find.byType(NoteBox), findsOneWidget);
      final note = tester.getRect(said(word.note!));
      expect(note.top, greaterThan(tester.getRect(said('أكبر')).bottom));
      expect(
        note.bottom,
        lessThan(tester.getRect(find.byType(RichText).last).top),
      );
    });

    testWidgets('none written, no box', (tester) async {
      await pump(
        tester,
        BankWord(
          id: word.id,
          word: word.word,
          arabic: word.arabic,
          box: word.box,
          dueAt: word.dueAt,
        ),
      );

      expect(find.byType(NoteBox), findsNothing);
    });

    testLayouts('with its note it fits', (tester, layout) async {
      await pump(
        tester,
        word,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('my words', () {
    MyWordsCubit cubit() {
      final subject = MyWordsCubit(practice, player, now: () => _today)
        ..start();
      addTearDown(subject.close);
      return subject;
    }

    test('filters and search, in English or Arabic', () {
      final subject = cubit();
      expect(subject.shown, hasLength(12));

      subject.setFilter(WordFilter.due);
      expect(subject.shown, hasLength(9));
      subject.setFilter(WordFilter.learning);
      expect(subject.shown, hasLength(11));
      expect(subject.shown.every((w) => w.box <= 4), isTrue);
      subject.setFilter(WordFilter.firm);
      expect(subject.shown.single.box, 5);

      subject
        ..setFilter(WordFilter.all)
        ..search('BA');
      expect(subject.shown.map((w) => w.word), ['barn', 'basket']);
      subject.search('حظيرة');
      expect(subject.shown.single.word, 'barn');

      subject.closeSearch();
      expect(subject.shown, hasLength(12));
    });

    test('removing takes it out at once', () async {
      final subject = cubit();
      final barn = subject.state.words.firstWhere((w) => w.word == 'barn');

      await subject.remove(barn);

      expect(subject.state.words.contains(barn), isFalse);
      expect(practice.removed, [barn.id]);
    });

    test('the bank kept on the phone at once, then the server\u2019s, after '
        'what the phone still holds has gone', () async {
      final all = practice.bank!;
      practice
        ..server = all
        ..bank = all.copyWith(words: all.words.take(3).toList());
      final order = <String>[];
      final subject = MyWordsCubit(
        practice,
        player,
        now: () => _today,
        sendFirst: () async => order.add('sent'),
      );
      addTearDown(subject.close);

      final started = subject.start();
      expect(subject.state.words, hasLength(3));
      expect(subject.state.loading, isFalse);
      await started;

      expect(order, ['sent']);
      expect(subject.state.words, hasLength(12));
    });

    test('nothing kept: it waits for the server\u2019s', () async {
      practice.nothingKept = true;
      final subject = MyWordsCubit(practice, player, now: () => _today);
      addTearDown(subject.close);

      final started = subject.start();
      expect(subject.state.loading, isTrue);
      await started;

      expect(subject.state.loading, isFalse);
      expect(subject.state.words, hasLength(12));
    });

    test('no connection: the kept one stays', () async {
      practice.failure = const NetworkFailure();
      final subject = MyWordsCubit(practice, player, now: () => _today);
      addTearDown(subject.close);

      await subject.start();

      expect(subject.state.loading, isFalse);
      expect(subject.state.words, hasLength(12));
    });

    test('a word taken out while the bank was on its way stays out', () async {
      practice.server = practice.bank;
      final subject = MyWordsCubit(practice, player, now: () => _today);
      addTearDown(subject.close);

      final started = subject.start();
      final barn = subject.state.words.firstWhere((w) => w.word == 'barn');
      await subject.remove(barn);
      await started;

      expect(subject.state.words.map((w) => w.word), isNot(contains('barn')));
    });

    Future<MyWordsCubit> pump(
      WidgetTester tester, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      final subject = cubit();
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: MyWordsPage(onBack: () {}),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await settle(tester);
      return subject;
    }

    testWidgets('searching takes the title\'s place, and finds nothing too', (
      tester,
    ) async {
      await pump(tester);
      expect(said('practice_my_words'.tr()), findsOneWidget);

      await tester.tap(find.byTooltip('practice_search'.tr()));
      await settle(tester);
      expect(said('practice_my_words'.tr()), findsNothing);

      await tester.enterText(find.byType(TextField), 'ba');
      await settle(tester);
      expect(said('barn'), findsOneWidget);
      expect(said('chicken'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await settle(tester);
      expect(said('practice_no_results'.tr()), findsOneWidget);
    });

    testWidgets('a filter chip narrows the list', (tester) async {
      await pump(tester);

      await tester.tap(said('practice_filter_firm'.tr()));
      await settle(tester);

      expect(said('chicken'), findsNothing);
      expect(said('basket'), findsOneWidget);
    });

    testWidgets('a word\'s sheet, and removing it after asking', (
      tester,
    ) async {
      final sounds = hearSounds();
      final subject = await pump(tester);

      await tester.tap(said('barn'));
      await settle(tester);
      expect(said('حظيرة'), findsWidgets);

      await tester.tap(said('practice_delete'.tr()));
      await settle(tester);
      expect(said('practice_delete_body'.tr()), findsOneWidget);

      await tester.tap(said('practice_cancel'.tr()));
      await settle(tester);
      expect(said('practice_delete'.tr()), findsOneWidget);

      await tester.tap(said('practice_delete'.tr()));
      await settle(tester);
      expect(sounds.played, isEmpty, reason: 'only asked, nothing gone');
      await tester.tap(said('practice_delete_confirm'.tr()));
      await settle(tester);

      expect(sounds.played, [AppSound.remove]);
      expect(practice.removed.single, 'bw_barn');
      expect(subject.state.words.any((w) => w.word == 'barn'), isFalse);
      expect(said('barn'), findsNothing);
    });

    testWidgets('a row says the word', (tester) async {
      await pump(tester);

      await tester.tap(find.byType(SayButton).first);
      await tester.pump();

      expect(player.loaded, isNotEmpty);
      await tester.pump(const Duration(seconds: 5));
    });

    testLayouts('the list, the search and the sheet fit', (
      tester,
      layout,
    ) async {
      final subject = await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      subject.openSearch();
      await settle(tester);
      expect(tester.takeException(), isNull);
      subject.closeSearch();
      await settle(tester);
      await tester.tap(said('barn'));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
