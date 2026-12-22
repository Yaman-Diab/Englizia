import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/error/failure.dart';
import 'package:englizia/core/result/result.dart';
import 'package:englizia/features/lessons/domain/entities/exercise.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_preview.dart';
import 'package:englizia/features/lessons/domain/entities/lesson_result.dart';
import 'package:englizia/features/lessons/domain/repositories/lesson_preview_repository.dart';
import 'package:englizia/features/lessons/presentation/preview/cubit/lesson_preview_cubit.dart';
import 'package:englizia/features/lessons/presentation/preview/pages/lesson_preview_page.dart';
import 'package:englizia/features/lessons/presentation/preview/widgets/lesson_preview_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_lesson_repository.dart';
import '../../../helpers/pump_app.dart';

final _savedAt = DateTime(2026, 12, 17, 16, 43);

LessonPreview _preview({List<int> skipped = const [3, 5], bool none = false}) =>
    LessonPreview(
      lesson: Lesson(
        id: 'draft',
        version: 0,
        exercises: none ? const [] : sampleChoiceExercises(),
      ),
      kind: LessonKind.grammarVideo,
      savedAt: _savedAt,
      skipped: skipped,
    );

/// Answers each opening with the next of [answers], the last one again.
class _Previews implements LessonPreviewRepository {
  _Previews(this.answers);

  final List<Result<LessonPreview>> answers;
  final opened = <String>[];
  final closed = <LessonPreview>[];
  final _changes = StreamController<LessonPreview?>.broadcast();

  @override
  LessonPreview? current;

  @override
  Stream<LessonPreview?> get changes => _changes.stream;

  @override
  Future<Result<LessonPreview>> open(String externalId) async {
    opened.add(externalId);
    final answer = answers[(opened.length - 1).clamp(0, answers.length - 1)];
    if (answer case Ok(:final value)) {
      current = value;
      _changes.add(value);
    }
    return answer;
  }

  @override
  void close(LessonPreview preview) {
    closed.add(preview);
    if (current == preview) {
      current = null;
      _changes.add(null);
    }
  }
}

void main() {
  setUpAll(initLocalizationForTests);

  group('the link', () {
    LessonPreviewCubit cubit(_Previews previews, {bool signedIn = true}) =>
        LessonPreviewCubit(
          previews,
          externalId: 'demo-gen-a1-u03-l02',
          signedIn: () => signedIn,
        );

    test('opens the lesson by the panel’s id', () async {
      final preview = _preview();
      final previews = _Previews([Ok(preview)]);
      final subject = cubit(previews);
      final views = <PreviewView>[];
      final listening = subject.stream.listen((s) => views.add(s.view));
      await subject.open();
      await pumpEventQueue();
      await listening.cancel();

      expect(previews.opened, ['demo-gen-a1-u03-l02']);
      expect(views, [PreviewView.opening, PreviewView.opened]);
      expect(subject.state.preview, preview);
    });

    test('signed out, asks nothing and says to sign in', () async {
      final previews = _Previews([Ok(_preview())]);
      final subject = cubit(previews, signedIn: false);
      await subject.open();

      expect(subject.state.view, PreviewView.signedOut);
      expect(previews.opened, isEmpty);
    });

    test('tells a refusal, a lesson not there and a failure apart', () async {
      Future<LessonPreviewState> after(Failure failure) async {
        final subject = cubit(_Previews([Err(failure)]));
        await subject.open();
        return subject.state;
      }

      expect((await after(const ForbiddenFailure())).view, PreviewView.refused);
      expect((await after(const NotFoundFailure())).view, PreviewView.missing);
      expect(
        await after(const NetworkFailure()),
        const LessonPreviewState(
          view: PreviewView.failed,
          failure: NetworkFailure(),
        ),
      );
    });

    test(
      'opened again, ends the one before and asks for the last saved',
      () async {
        final first = _preview();
        final latest = _preview(skipped: const []);
        final previews = _Previews([Ok(first), Ok(latest)]);
        final subject = cubit(previews);
        await subject.open();
        await subject.open();

        expect(previews.closed, [first]);
        expect(subject.state.preview, latest);
        expect(previews.current, latest);
      },
    );

    test('closing the link ends its preview', () async {
      final preview = _preview();
      final previews = _Previews([Ok(preview)]);
      final subject = cubit(previews);
      await subject.open();
      await subject.close();

      expect(previews.current, isNull);
    });
  });

  group('the link’s page', () {
    Future<(List<LessonPreview>, List<String>)> pumpPage(
      WidgetTester tester, {
      Result<LessonPreview>? answer,
      bool signedIn = true,
      LayoutCase? layout,
    }) async {
      final opened = <LessonPreview>[];
      final actions = <String>[];
      final subject = LessonPreviewCubit(
        _Previews([answer ?? Ok(_preview())]),
        externalId: 'demo-gen-a1-u03-l02',
        signedIn: () => signedIn,
      );
      await tester.pumpLocalized(
        // Opened as it is first read, as the app's route does.
        BlocProvider(
          create: (_) => subject..open(),
          child: LessonPreviewPage(
            onOpen: opened.add,
            onSignIn: () => actions.add('sign in'),
            onOtherAccount: () => actions.add('other account'),
            onLeave: () => actions.add('leave'),
          ),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        size: layout?.size ?? defaultViewport,
        themeMode: layout?.themeMode ?? ThemeMode.light,
      );
      await tester.pumpAndSettle();
      return (opened, actions);
    }

    for (final (name, answer, signedIn) in [
      ('ended', Ok(_preview()), true),
      ('refused', const Err<LessonPreview>(ForbiddenFailure()), true),
      ('not there', const Err<LessonPreview>(NotFoundFailure()), true),
      ('signed out', Ok(_preview()), false),
    ]) {
      testLayouts('$name lays out without overflow', (tester, layout) async {
        await pumpPage(
          tester,
          answer: answer,
          signedIn: signedIn,
          layout: layout,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('opens the lesson once the server has it, and back on it '
        'opens the last saved again', (tester) async {
      final (opened, actions) = await pumpPage(tester);
      expect(opened, [_preview()]);
      expect(find.text('lesson_preview_ended'.tr()), findsOneWidget);

      await tester.tap(find.text('lesson_preview_again'.tr()));
      await tester.pumpAndSettle();
      expect(opened, hasLength(2));

      await tester.tap(find.text('lesson_preview_leave'.tr()));
      expect(actions, ['leave']);
    });

    testWidgets('a learner’s account is told it can’t, and may change it', (
      tester,
    ) async {
      final (opened, actions) = await pumpPage(
        tester,
        answer: const Err(ForbiddenFailure()),
      );
      expect(find.text('lesson_preview_refused'.tr()), findsOneWidget);

      await tester.tap(find.text('lesson_preview_other_account'.tr()));
      expect(actions, ['other account']);
      expect(opened, isEmpty);
    });

    testWidgets('a lesson not there says so', (tester) async {
      await pumpPage(tester, answer: const Err(NotFoundFailure()));
      expect(find.text('lesson_preview_missing'.tr()), findsOneWidget);
    });

    testWidgets('signed out, says to sign in with the panel’s account', (
      tester,
    ) async {
      final (_, actions) = await pumpPage(tester, signedIn: false);
      await tester.tap(find.text('lesson_preview_sign_in'.tr()));
      expect(actions, ['sign in']);
    });

    testWidgets('a failure can be tried again', (tester) async {
      await pumpPage(tester, answer: const Err(NetworkFailure()));
      expect(find.text('common_retry'.tr()), findsOneWidget);
    });

    testWidgets('closing leaves', (tester) async {
      final (_, actions) = await pumpPage(tester);
      await tester.tap(find.byTooltip('common_close'.tr()));
      expect(actions, ['leave']);
    });
  });

  group('the preview’s bar', () {
    Future<_Previews> pumpFrame(
      WidgetTester tester, {
      LessonPreview? open,
      LayoutCase? layout,
    }) async {
      final previews = _Previews([Ok(_preview())])..current = open;
      await tester.pumpLocalized(
        LessonPreviewFrame(
          previews: previews,
          child: const Scaffold(body: _Counter()),
        ),
        locale: layout?.locale ?? const Locale('ar'),
        size: layout?.size ?? defaultViewport,
        themeMode: layout?.themeMode ?? ThemeMode.light,
      );
      return previews;
    }

    testLayouts('lays out without overflow', (tester, layout) async {
      await pumpFrame(tester, open: _preview(), layout: layout);
      expect(tester.takeException(), isNull);
    });

    testWidgets('says it is a draft, when it was saved, and each question '
        'left out', (tester) async {
      await pumpFrame(tester, open: _preview());

      expect(find.text('lesson_preview_bar'.tr()), findsOneWidget);
      expect(find.text('lesson_preview_skipped'.tr(args: ['3'])), findsOne);
      expect(find.text('lesson_preview_skipped'.tr(args: ['5'])), findsOne);
    });

    testWidgets('with no question finished, says so once', (tester) async {
      await pumpFrame(
        tester,
        open: _preview(skipped: const [1, 2], none: true),
      );

      expect(find.text('lesson_preview_none_finished'.tr()), findsOneWidget);
      expect(find.text('lesson_preview_skipped'.tr(args: ['1'])), findsNothing);
    });

    testWidgets('says today, or the day it was saved', (tester) async {
      Future<void> pumpBar(DateTime now) => tester.pumpLocalized(
        Scaffold(
          body: LessonPreviewBar(preview: _preview(), now: now),
        ),
      );

      await pumpBar(DateTime(2026, 12, 17, 18));
      expect(
        find.text('lesson_preview_saved_today'.tr(args: ['4:43 م'])),
        findsOneWidget,
      );

      await pumpBar(DateTime(2026, 12, 18, 9));
      expect(
        find.text(
          'lesson_preview_saved_on'.tr(args: ['17 ديسمبر 2026', '4:43 م']),
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows only while a preview is open, and what is under it '
        'keeps its place', (tester) async {
      final previews = await pumpFrame(tester);
      expect(find.byType(LessonPreviewBar), findsNothing);
      await tester.tap(find.byType(_Counter));
      await tester.pump();
      expect(find.text('1'), findsOneWidget);

      await previews.open('demo-gen-a1-u03-l02');
      await tester.pump();
      expect(find.byType(LessonPreviewBar), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      previews.close(previews.current!);
      await tester.pumpAndSettle();
      expect(find.byType(LessonPreviewBar), findsNothing);
      expect(find.text('1'), findsOneWidget);
    });
  });
}

/// Counts its taps: it starts over only if its place in the tree changes.
class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => _taps++),
    child: Center(child: Text('$_taps')),
  );
}
