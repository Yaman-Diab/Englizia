import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/core/state/load_status.dart';
import 'package:englizia/features/lessons/domain/entities/teacher_question.dart';
import 'package:englizia/features/lessons/presentation/questions/cubit/my_questions_cubit.dart';
import 'package:englizia/features/lessons/presentation/questions/pages/my_questions_page.dart';
import 'package:englizia/features/lessons/presentation/questions/widgets/my_questions_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_teacher_questions.dart';
import '../../../helpers/pump_app.dart';

AskedQuestion _asked(String id, {bool unread = false}) => AskedQuestion(
  id: id,
  lessonId: 'les-$id',
  lessonTitle: 'lesson $id',
  text: 'question $id',
  status: QuestionStatus.answered,
  lastMessageAt: DateTime(2026),
  unread: unread,
);

void main() {
  setUpAll(initLocalizationForTests);

  late FakeTeacherQuestions questions;
  setUp(() => questions = FakeTeacherQuestions());

  MyQuestionsCubit cubit() {
    final subject = MyQuestionsCubit(questions);
    addTearDown(subject.close);
    return subject;
  }

  test('the next page joins the first, and repeats nothing', () async {
    questions.pages = [
      Ok(AskedQuestions(items: [_asked('1'), _asked('2')], pages: 2)),
      Ok(AskedQuestions(items: [_asked('2'), _asked('3')], page: 2, pages: 2)),
    ];
    final subject = cubit();
    await subject.load();

    await subject.loadMore();
    await subject.loadMore();

    expect(questions.pagesAsked, [1, 2], reason: 'the second was the last');
    expect(subject.state.questions.items.map((q) => q.id), ['1', '2', '3']);
  });

  test('a page that won’t come waits for a press', () async {
    questions.pages = [
      Ok(AskedQuestions(items: [_asked('1')], pages: 2)),
      const Err(NetworkFailure()),
    ];
    final subject = cubit();
    await subject.load();

    await subject.loadMore();

    expect(subject.state.more, LoadStatus.failure);
    expect(subject.state.questions.items, hasLength(1));
  });

  test('what is shown stays when reading it again fails', () async {
    questions.pages = [
      Ok(AskedQuestions(items: [_asked('1')])),
    ];
    final subject = cubit();
    await subject.load();
    questions.pages = const [Err(NetworkFailure())];

    await subject.load();

    expect(subject.state.load, LoadStatus.ready);
    expect(subject.state.questions.items, hasLength(1));
  });

  Future<void> pump(
    WidgetTester tester, {
    Future<void> Function(AskedQuestion)? onOpen,
    Locale locale = const Locale('ar'),
    Size size = defaultViewport,
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    final subject = cubit();
    await tester.pumpLocalized(
      BlocProvider.value(
        value: subject,
        child: MyQuestionsPage(onBack: () {}, onOpen: onOpen ?? (_) async {}),
      ),
      locale: locale,
      size: size,
      themeMode: themeMode,
    );
    await subject.load();
    await tester.pump();
  }

  testWidgets('none asked says where asking is', (tester) async {
    await pump(tester);

    expect(find.text('my_questions_empty'.tr()), findsOneWidget);
  });

  testWidgets('a failure is told, and tried again', (tester) async {
    questions.pages = const [Err(NetworkFailure())];
    await pump(tester);
    questions.pages = [
      Ok(AskedQuestions(items: [_asked('1')])),
    ];

    await tester.tap(find.text('common_retry'.tr()));
    await tester.pump();
    await tester.pump();

    expect(find.text('question 1'), findsOneWidget);
  });

  testWidgets('one opens its lesson, and the list is read again after', (
    tester,
  ) async {
    questions.pages = [
      Ok(AskedQuestions(items: [_asked('1', unread: true)], unread: 1)),
    ];
    final opened = <String>[];
    await pump(tester, onOpen: (q) async => opened.add(q.lessonId));
    expect(find.text('lesson 1'), findsOneWidget);
    expect(find.text('lesson_q_new_reply'.tr()), findsOneWidget);

    await tester.tap(find.text('question 1'));
    await tester.pump();

    expect(opened, ['les-1']);
    expect(questions.pagesAsked, [1, 1]);
  });

  testWidgets('scrolling near the end asks for the next page', (tester) async {
    questions.pages = [
      Ok(
        AskedQuestions(
          items: [for (var i = 0; i < 20; i++) _asked('$i')],
          pages: 2,
        ),
      ),
      Ok(AskedQuestions(items: [_asked('last')], page: 2, pages: 2)),
    ];
    await pump(tester);
    expect(questions.pagesAsked, [1]);

    await tester.scrollUntilVisible(find.text('question last'), 300);

    expect(questions.pagesAsked, [1, 2]);
    expect(find.text('question last'), findsOneWidget);
  });

  testWidgets('its row in «أنا» says when a reply waits', (tester) async {
    questions.pages = [
      Ok(AskedQuestions(items: [_asked('1', unread: true)], unread: 1)),
    ];
    final subject = cubit();
    await tester.pumpLocalized(
      BlocProvider.value(
        value: subject,
        child: Scaffold(
          body: MyQuestionsRow(
            onOpen: () async => questions.pages = [
              Ok(AskedQuestions(items: [_asked('1')])),
            ],
          ),
        ),
      ),
    );
    await subject.load();
    await tester.pump();
    expect(find.text('lesson_q_new_reply'.tr()), findsOneWidget);

    await tester.tap(find.text('my_questions_title'.tr()));
    await tester.pump();
    await tester.pump();

    expect(find.text('lesson_q_new_reply'.tr()), findsNothing);
  });

  testLayouts('the list fits', (tester, layout) async {
    questions.pages = [
      Ok(
        AskedQuestions(
          items: [for (var i = 0; i < 4; i++) _asked('$i', unread: i.isEven)],
          unread: 2,
        ),
      ),
    ];
    await pump(
      tester,
      locale: layout.locale,
      size: layout.size,
      themeMode: layout.themeMode,
    );

    expect(tester.takeException(), isNull);
  });
}
