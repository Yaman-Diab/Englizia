import 'dart:async';

import 'package:englizia/app/router/app_routes.dart';
import 'package:englizia/app/router/lesson_paths.dart';
import 'package:englizia/features/lessons/data/models/lesson_result_model.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  group('a lesson opens by its kind', () {
    test('each of the five kinds on its own screen', () {
      expect(
        lessonPath(id: 'l1', kind: LessonKind.vocabulary),
        '/lessons/l1/vocabulary',
      );
      expect(
        lessonPath(id: 'l1', kind: LessonKind.grammarVideo),
        '/lessons/l1/grammar',
      );
      expect(
        lessonPath(id: 'l1', kind: LessonKind.interactiveText),
        '/lessons/l1/text',
      );
      expect(
        lessonPath(id: 'l1', kind: LessonKind.interactiveVideo),
        '/lessons/l1/video',
      );
      expect(
        lessonPath(
          id: 'l1',
          kind: LessonKind.conversation,
          scenarioId: 'sc_fragile_box',
        ),
        '/talk/scenarios/sc_fragile_box?lesson=l1',
      );
      // From «تحدّث» it is no lesson, so it goes back to the tab.
      expect(
        AppRoutes.talkScenarioOf('sc_fragile_box'),
        '/talk/scenarios/sc_fragile_box',
      );
    });

    test('a conversation naming no scenario, an unknown kind: '
        'its exercises', () {
      for (final kind in [LessonKind.conversation, LessonKind.other]) {
        expect(lessonPath(id: 'l1', kind: kind), '/lessons/l1/exercises');
      }
    });

    test('a unit\u2019s review is its test', () {
      expect(
        lessonPath(id: 't1', kind: LessonKind.unitReview),
        '/unit-tests/t1',
      );
    });

    test('in kids mode every lesson opens the kids\' screens', () {
      expect(
        lessonPath(
          id: 'l1',
          kind: LessonKind.conversation,
          scenarioId: 'sc',
          kids: true,
        ),
        '/lessons/l1/kids',
      );
    });

    test('a child\u2019s unit review is its test too: its id is no '
        'lesson\u2019s', () {
      expect(
        lessonPath(id: 't1', kind: LessonKind.unitReview, kids: true),
        '/unit-tests/t1',
      );
    });
  });

  group('on from a reader', () {
    late GoRouter router;

    List<String> stack() => [
      for (final match in router.routerDelegate.currentConfiguration.matches)
        match.matchedLocation,
    ];

    Future<void> pump(WidgetTester tester, {required bool shadowing}) async {
      router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const Text('unit')),
          GoRoute(
            path: AppRoutes.lessonText,
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => continueFromReader(
                  context,
                  state.pathParameters['lessonId']!,
                  shadowing: shadowing,
                ),
                child: const Text('continue'),
              ),
            ),
          ),
          // As the app's own: opened by a reader, it hands back to it.
          GoRoute(
            path: AppRoutes.lessonShadowing,
            builder: (context, state) => Scaffold(
              body: Column(
                children: [
                  TextButton(
                    onPressed: () => context.pop(true),
                    child: const Text('done'),
                  ),
                  TextButton(
                    onPressed: () => context.pop(),
                    child: const Text('leave'),
                  ),
                ],
              ),
            ),
          ),
          GoRoute(
            path: AppRoutes.lessonExercises,
            builder: (_, _) => const Text('exercises'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      unawaited(router.push(AppRoutes.textOf('l1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('continue'));
      await tester.pumpAndSettle();
    }

    testWidgets('with sentences to repeat: shadowing over the text, then the '
        'exercises in the text\u2019s own place', (tester) async {
      await pump(tester, shadowing: true);
      expect(stack(), ['/', '/lessons/l1/text', '/lessons/l1/shadowing']);

      await tester.tap(find.text('done'));
      await tester.pumpAndSettle();

      expect(stack(), ['/', '/lessons/l1/exercises']);
      expect(find.text('exercises'), findsOneWidget);
    });

    testWidgets('shadowing left before its end: back on the text', (
      tester,
    ) async {
      await pump(tester, shadowing: true);

      await tester.tap(find.text('leave'));
      await tester.pumpAndSettle();

      expect(stack(), ['/', '/lessons/l1/text']);
    });

    testWidgets('with none: the exercises at once', (tester) async {
      await pump(tester, shadowing: false);

      expect(stack(), ['/', '/lessons/l1/exercises']);
    });
  });

  test('a lesson\'s end reads the next conversation\'s scenario', () {
    final outline = lessonOutlineFromJson(const {
      'title': 'Shopping',
      'next': {
        'kind': 'lesson',
        'lessonId': 'les_chat_box',
        'lessonKind': 'conversation',
        'scenarioId': 'sc_fragile_box',
        'title': 'الصندوق القابل للكسر',
      },
    });

    final next = outline.next!;
    expect(next.lessonKind, LessonKind.conversation);
    expect(next.scenarioId, 'sc_fragile_box');
    // The end of a lesson opens it where home and the unit would.
    expect(
      lessonPath(
        id: next.lessonId!,
        kind: next.lessonKind,
        scenarioId: next.scenarioId,
      ),
      '/talk/scenarios/sc_fragile_box?lesson=les_chat_box',
    );
  });
}
