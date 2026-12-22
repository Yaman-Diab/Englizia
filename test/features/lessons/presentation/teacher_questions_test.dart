import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/l10n/clock_format.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:englizia/features/lessons/presentation/grammar/cubit/teacher_questions_cubit.dart';
import 'package:englizia/features/lessons/presentation/grammar/widgets/teacher_questions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_teacher_questions.dart';
import '../../../helpers/pump_app.dart';

const _settled = Duration(milliseconds: 600);

LessonQuestions _lesson({
  AskBlock? block,
  DateTime? bannedUntil,
  int maxLength = 500,
  int? leftToday,
  int unread = 0,
  List<TeacherQuestion> items = const [],
}) => LessonQuestions(
  maxLength: maxLength,
  block: block,
  bannedUntil: bannedUntil,
  leftToday: leftToday,
  unread: unread,
  items: items,
);

void main() {
  setUpAll(initLocalizationForTests);

  late FakeTeacherQuestions questions;
  setUp(() => questions = FakeTeacherQuestions());

  TeacherQuestionsCubit cubit() {
    final subject = TeacherQuestionsCubit(questions, lessonId: 'les');
    addTearDown(subject.close);
    return subject;
  }

  final answered = askedQuestion(replies: [teacherReply()], canFollowUp: true);
  final unread = askedQuestion(replies: [teacherReply()], unread: true);

  group('the private questions', () {
    test('a new one goes with where the video was, and stays', () async {
      final subject = cubit();
      await subject.load();

      final asking = subject.ask(
        '  why?  ',
        videoPosition: const Duration(minutes: 2, seconds: 14),
      );
      expect(subject.state.newQuestions.single.text, 'why?');
      await asking;

      final sent = questions.sent.single;
      expect(sent.text, 'why?');
      expect(sent.videoPosition, const Duration(minutes: 2, seconds: 14));
      expect(subject.state.outgoing, isEmpty);
      expect(subject.state.items.single.text, 'why?');
    });

    test('nothing is sent for an empty one', () async {
      final subject = cubit();
      await subject.load();

      await subject.ask('   ');

      expect(questions.sent, isEmpty);
      expect(subject.state.count, 0);
    });

    test('one that could not go stays, and goes again as the same', () async {
      questions.refuses = const NetworkFailure();
      final subject = cubit();
      await subject.load();

      await subject.ask('why?');
      final failed = subject.state.newQuestions.single;
      expect(failed.failed, isTrue);
      expect(questions.lists, 1, reason: 'the server said nothing new');

      questions.refuses = null;
      await subject.resend(failed);

      expect(subject.state.outgoing, isEmpty);
      expect(subject.state.items, hasLength(1));
      expect(questions.sent.map((m) => m.id).toSet(), hasLength(1));
    });

    test('a refusal asks the server why, and says it', () async {
      final subject = cubit();
      await subject.load();
      questions
        ..refuses = const RateLimitFailure(code: 'student_question.daily_limit')
        ..lesson = _lesson(block: AskBlock.dailyLimit);

      await subject.ask('why?');

      expect(subject.state.block, AskBlock.dailyLimit);
      expect(subject.state.newQuestions.single.failed, isTrue);
    });

    test('the day’s last question closes the field after it', () async {
      final subject = cubit();
      await subject.load();
      questions.lesson = _lesson(block: AskBlock.dailyLimit);

      await subject.ask('why?');

      expect(subject.state.block, AskBlock.dailyLimit);
      expect(subject.state.items.single.text, 'why?');
    });

    test('a follow-up joins its question’s thread', () async {
      questions.lesson = _lesson(
        items: [
          answered,
          askedQuestion(id: 'q2'),
        ],
      );
      final subject = cubit();
      await subject.load();

      final asking = subject.followUp(subject.state.items.first, 'and then?');
      expect(subject.state.followUpsOf('q1').single.text, 'and then?');
      expect(subject.state.followUpsOf('q2'), isEmpty);
      await asking;

      expect(questions.sent.single.questionId, 'q1');
      expect(subject.state.items, hasLength(2));
      expect(subject.state.items.first.messages.last.text, 'and then?');
      expect(subject.state.items.first.status, QuestionStatus.waiting);
    });

    test('opening them says so once, and unmarks them on closing', () async {
      questions.lesson = _lesson(unread: 1, items: [unread]);
      final subject = cubit();
      await subject.load();

      await subject.openAll();
      expect(questions.seens, 1);
      expect(subject.state.items.single.unread, isTrue);

      subject.closeAll();
      expect(subject.state.items.single.unread, isFalse);

      await subject.openAll();
      expect(questions.seens, 1, reason: 'nothing new to tell');
    });

    test('opened before they came, they are told read once they do', () async {
      questions.lesson = _lesson(unread: 1, items: [unread]);
      final subject = cubit();

      await subject.openAll();
      expect(questions.seens, 0);
      await subject.load();

      expect(questions.seens, 1);
    });
  });

  group('under the video', () {
    Future<void> pump(
      WidgetTester tester, {
      Locale locale = const Locale('ar'),
      Size size = defaultViewport,
      ThemeMode themeMode = ThemeMode.light,
      VoidCallback? onCreateAccount,
    }) async {
      final subject = cubit();
      await tester.pumpLocalized(
        BlocProvider.value(
          value: subject,
          child: Scaffold(
            body: SingleChildScrollView(
              child: TeacherQuestionsSection(
                videoPosition: () => const Duration(seconds: 10),
                onCreateAccount: onCreateAccount,
              ),
            ),
          ),
        ),
        locale: locale,
        size: size,
        themeMode: themeMode,
      );
      await subject.load();
      await tester.pump();
    }

    Future<void> openAll(WidgetTester tester, String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.pump();
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.settleEntrance(_settled);
    }

    Future<void> send(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      await tester.tap(find.byTooltip('lesson_q_send'.tr()));
      await tester.pump();
      await tester.settleEntrance(_settled);
    }

    testWidgets('are said to be private, and name no one else', (tester) async {
      questions.lesson = _lesson(
        items: [
          askedQuestion(
            videoPosition: const Duration(minutes: 2, seconds: 14),
            replies: [teacherReply()],
          ),
        ],
      );
      await pump(tester);

      expect(find.text('lesson_q_title'.tr()), findsOneWidget);
      expect(find.text('lesson_q_private'.tr()), findsOneWidget);
      expect(find.text('lesson_q_you'.tr()), findsOneWidget);
      expect(find.text('my own question'), findsOneWidget);
      expect(find.text('the answer'), findsOneWidget);
      expect(find.text('lesson_q_role_teacher'.tr()), findsOneWidget);
      expect(find.textContaining('2:14'), findsOneWidget);
      expect(find.text('lesson_q_waiting'.tr()), findsNothing);
    });

    testWidgets('a reply says its writer’s role, once', (tester) async {
      questions.lesson = _lesson(
        items: [
          askedQuestion(
            replies: [
              teacherReply(name: 'Support', from: QuestionAuthor.admin),
            ],
          ),
          askedQuestion(id: 'q2', replies: [teacherReply(name: null)]),
        ],
      );
      await pump(tester);

      expect(find.text('Support'), findsOneWidget);
      expect(find.text('lesson_q_role_admin'.tr()), findsOneWidget);
      expect(find.text('lesson_q_role_teacher'.tr()), findsOneWidget);
    });

    testWidgets('each says how it stands in words, and a hidden one why it '
        'takes no more', (tester) async {
      questions.lesson = _lesson(
        items: [
          askedQuestion(),
          askedQuestion(id: 'q2', replies: [teacherReply()]),
          askedQuestion(id: 'q3', status: QuestionStatus.hidden),
        ],
      );
      await pump(tester);
      await openAll(tester, 'lesson_q_ask'.tr());

      Finder inSheet(String text) => find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(text),
      );
      expect(inSheet('lesson_q_waiting'.tr()), findsOneWidget);
      expect(inSheet('my_questions_answered'.tr()), findsOneWidget);
      expect(inSheet('my_questions_hidden'.tr()), findsOneWidget);
      expect(inSheet('lesson_q_hidden'.tr()), findsOneWidget);
    });

    testWidgets('«اسأل المدرس» counts the new replies', (tester) async {
      final handle = tester.ensureSemantics();
      // The server's count of new replies, apart from the questions'.
      questions.lesson = _lesson(
        unread: 3,
        items: [
          askedQuestion(replies: [teacherReply()], unread: true),
          askedQuestion(id: 'q2', replies: [teacherReply()], unread: true),
        ],
      );
      await pump(tester);

      expect(find.text('3'), findsOneWidget);
      expect(
        find.bySemanticsLabel('lesson_q_ask_unread'.plural(3)),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the field says how many questions the day still takes', (
      tester,
    ) async {
      questions.lesson = const LessonQuestions(maxLength: 500, leftToday: 9);
      await pump(tester);
      await openAll(tester, 'lesson_q_ask'.tr());

      expect(find.text('بقي لك 9 أسئلة اليوم'), findsOneWidget);
    });

    testWidgets('a follow-up is offered under an answered question alone', (
      tester,
    ) async {
      questions.lesson = _lesson(
        items: [
          askedQuestion(canFollowUp: true),
          askedQuestion(id: 'q2', replies: [teacherReply()], canFollowUp: true),
        ],
      );
      await pump(tester);
      await openAll(tester, 'lesson_q_ask'.tr());

      expect(find.text('lesson_q_follow_up'.tr()), findsOneWidget);
    });

    testWidgets('only the latest of a long thread shows here', (tester) async {
      questions.lesson = _lesson(
        items: [
          askedQuestion(
            replies: [
              teacherReply(text: 'the first answer'),
              teacherReply(id: 'r2', text: 'the second answer'),
            ],
            unread: true,
          ),
        ],
      );
      await pump(tester);

      expect(find.text('the first answer'), findsNothing);
      expect(find.text('the second answer'), findsOneWidget);
      expect(find.text('lesson_q_new_reply'.tr()), findsOneWidget);

      await openAll(tester, 'lesson_q_ask'.tr());
      expect(find.text('the first answer'), findsOneWidget);
    });

    testWidgets('none yet: asking is one press away, in the sheet', (
      tester,
    ) async {
      await pump(tester);
      await openAll(tester, 'lesson_q_ask'.tr());

      expect(find.text('lesson_q_empty_title'.tr()), findsOneWidget);
      await send(tester, 'why?');

      expect(questions.sent.single.text, 'why?');
      expect(questions.sent.single.videoPosition, const Duration(seconds: 10));
      expect(find.text('why?'), findsWidgets);
    });

    testWidgets('send stays off with nothing to send, and past the limit', (
      tester,
    ) async {
      questions.lesson = _lesson(maxLength: 10);
      await pump(tester);
      await openAll(tester, 'lesson_q_ask'.tr());

      await tester.tap(find.byTooltip('lesson_q_send'.tr()));
      await tester.pump();
      expect(questions.sent, isEmpty);

      await send(tester, 'a' * 11);
      expect(
        find.text('lesson_q_length'.tr(namedArgs: {'used': '11', 'max': '10'})),
        findsOneWidget,
      );
      expect(questions.sent, isEmpty);

      await send(tester, 'why?');
      expect(questions.sent.single.text, 'why?');
    });

    testWidgets('an answered one takes a follow-up from the same field', (
      tester,
    ) async {
      questions.lesson = _lesson(items: [answered]);
      await pump(tester);
      await openAll(tester, 'lesson_q_ask'.tr());

      await tester.tap(find.text('lesson_q_follow_up'.tr()));
      await tester.pump();
      expect(find.text('lesson_q_follow_field'.tr()), findsOneWidget);
      await send(tester, 'and then?');

      expect(questions.sent.single.questionId, 'q1');
      expect(questions.sent.single.videoPosition, isNull);
      expect(find.text('lesson_q_field'.tr()), findsOneWidget);
      expect(find.text('lesson_q_follow_up'.tr()), findsNothing);
    });

    testWidgets('a follow-up can be let go for a new question', (tester) async {
      questions.lesson = _lesson(items: [answered]);
      await pump(tester);
      await openAll(tester, 'lesson_q_ask'.tr());

      await tester.tap(find.text('lesson_q_follow_up'.tr()));
      await tester.pump();
      await tester.tap(find.byTooltip('common_cancel'.tr()));
      await tester.pump();

      expect(find.text('lesson_q_field'.tr()), findsOneWidget);
    });

    testWidgets('past the day’s limit, an answered one still takes one', (
      tester,
    ) async {
      questions.lesson = _lesson(block: AskBlock.dailyLimit, items: [answered]);
      await pump(tester);
      await openAll(tester, 'lesson_q_ask'.tr());

      expect(find.text('lesson_q_daily_limit'.tr()), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      await tester.tap(find.text('lesson_q_follow_up'.tr()));
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('a ban says until when in place of the field', (tester) async {
      final until = DateTime(2026, 12, 21);
      questions.lesson = _lesson(
        block: AskBlock.banned,
        bannedUntil: until,
        items: [answered],
      );
      await pump(tester);
      await openAll(tester, 'lesson_q_ask'.tr());

      expect(
        find.text(
          'lesson_q_banned_until'.tr(
            namedArgs: {'date': formatDay(until, 'ar')},
          ),
        ),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.text('lesson_q_follow_up'.tr()), findsNothing);
    });

    testWidgets('a guest is led to an account', (tester) async {
      var pressed = 0;
      questions.lesson = _lesson(block: AskBlock.account);
      await pump(tester, onCreateAccount: () => pressed++);

      expect(find.text('lesson_q_ask'.tr()), findsNothing);
      await tester.tap(find.text('lesson_q_account'.tr()));

      expect(pressed, 1);
    });

    testWidgets('who can’t ask, or where no one can, sees no section', (
      tester,
    ) async {
      for (final block in [AskBlock.account, AskBlock.unavailable]) {
        questions.lesson = _lesson(block: block);
        await pump(tester);

        expect(find.text('lesson_q_title'.tr()), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('turned off since, the section goes, questions asked or not '
        '(they stay in «أسئلتي للمدرس»)', (tester) async {
      questions.lesson = _lesson(
        block: AskBlock.unavailable,
        items: [
          askedQuestion(replies: [teacherReply()]),
        ],
      );
      await pump(tester);

      expect(find.text('lesson_q_title'.tr()), findsNothing);
      expect(find.text('the answer'), findsNothing);
    });

    testWidgets('they couldn’t be read: it says so, and tries again', (
      tester,
    ) async {
      questions.listFails = const NetworkFailure();
      await pump(tester);
      expect(find.text('lesson_q_load_failed'.tr()), findsOneWidget);

      questions.listFails = null;
      await tester.tap(find.text('common_retry'.tr()));
      await tester.pump();
      await tester.pump();

      expect(find.text('lesson_q_load_failed'.tr()), findsNothing);
      expect(find.text('lesson_q_ask'.tr()), findsOneWidget);
    });

    testLayouts('every state of the section and the sheet fits', (
      tester,
      layout,
    ) async {
      questions.lesson = _lesson(
        block: AskBlock.banned,
        bannedUntil: DateTime(2026, 12, 21),
        unread: 1,
        items: [
          askedQuestion(
            videoPosition: const Duration(minutes: 2, seconds: 14),
            unread: true,
            replies: [
              teacherReply(name: 'A teacher with quite a long name of theirs'),
              teacherReply(id: 'r2', from: QuestionAuthor.admin, name: null),
            ],
          ),
          askedQuestion(id: 'q2', status: QuestionStatus.hidden),
        ],
      );
      await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      expect(tester.takeException(), isNull);
      await openAll(tester, 'lesson_q_ask'.tr());
      expect(tester.takeException(), isNull);
    });

    testLayouts('a follow-up with a full field fits', (tester, layout) async {
      questions.lesson = _lesson(
        maxLength: 20,
        leftToday: 9,
        items: [
          askedQuestion(
            text: 'a question long enough to be cut on one line here',
            replies: [teacherReply()],
            canFollowUp: true,
          ),
        ],
      );
      await pump(
        tester,
        locale: layout.locale,
        size: layout.size,
        themeMode: layout.themeMode,
      );
      await openAll(tester, 'lesson_q_ask'.tr());
      expect(find.text('lesson_q_left_today'.plural(9)), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('lesson_q_follow_up'.tr()));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'word ' * 12);
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  });
}
