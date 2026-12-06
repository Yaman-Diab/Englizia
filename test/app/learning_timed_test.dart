import 'dart:async';

import 'package:englizia/app/shell/learning_timed.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late RouteObserver<PageRoute<dynamic>> pages;
  late DateTime clock;
  late List<Duration> spent;
  late ValueNotifier<bool> busy;
  final navigator = GlobalKey<NavigatorState>();

  setUp(() {
    pages = RouteObserver<PageRoute<dynamic>>();
    clock = DateTime(2026, 12, 3, 9);
    spent = [];
    busy = ValueNotifier(false);
  });

  void pass(Duration time) => clock = clock.add(time);

  Route<void> timedPage() => MaterialPageRoute<void>(
    builder: (_) => LearningTimed(
      pages: pages,
      onSpent: spent.add,
      idleAfter: const Duration(seconds: 60),
      busy: busy,
      now: () => clock,
      child: const SizedBox.expand(),
    ),
  );

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        navigatorObservers: [pages],
        home: const SizedBox.expand(),
      ),
    );
    unawaited(navigator.currentState!.push(timedPage()));
    await tester.pumpAndSettle();
  }

  void app(WidgetTester tester, AppLifecycleState state) =>
      tester.binding.handleAppLifecycleStateChanged(state);

  testWidgets('the time in front is said as the page leaves, at once', (
    tester,
  ) async {
    await pumpApp(tester);
    pass(const Duration(seconds: 42));

    navigator.currentState!.pop();

    expect(spent, [const Duration(seconds: 42)], reason: 'before it is gone');
    await tester.pumpAndSettle();
    expect(spent, hasLength(1), reason: 'said once');
  });

  testWidgets('ended by the page itself, the time is said at once and '
      'no more after', (tester) async {
    late BuildContext inside;
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [pages],
        home: LearningTimed(
          pages: pages,
          onSpent: spent.add,
          idleAfter: const Duration(seconds: 60),
          now: () => clock,
          child: Builder(
            builder: (context) {
              inside = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    pass(const Duration(seconds: 42));

    LearningTimed.end(inside);

    expect(spent, [const Duration(seconds: 42)]);
    pass(const Duration(seconds: 5));
    await tester.tapAt(const Offset(20, 20));
    pass(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
    expect(spent, hasLength(1), reason: 'it counts no more');
  });

  testWidgets('covered by another page it stops, and counts again when '
      'that page goes', (tester) async {
    await pumpApp(tester);
    pass(const Duration(seconds: 10));
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
      ),
    );
    await tester.pumpAndSettle();
    expect(spent, [const Duration(seconds: 10)]);

    pass(const Duration(minutes: 5));
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    pass(const Duration(seconds: 7));
    navigator.currentState!.pop();
    await tester.pumpAndSettle();

    expect(spent, [const Duration(seconds: 10), const Duration(seconds: 7)]);
  });

  testWidgets('a sheet over the page is still the page', (tester) async {
    await pumpApp(tester);
    pass(const Duration(seconds: 10));
    unawaited(
      showModalBottomSheet<void>(
        context: navigator.currentContext!,
        builder: (_) => const SizedBox(height: 100),
      ),
    );
    await tester.pumpAndSettle();

    expect(spent, isEmpty);
    pass(const Duration(seconds: 5));
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    navigator.currentState!.pop();

    expect(spent, [const Duration(seconds: 15)]);
    await tester.pumpAndSettle();
  });

  testWidgets('off the screen the clock stops; a system sheet doesn’t stop '
      'it', (tester) async {
    await pumpApp(tester);
    pass(const Duration(seconds: 20));
    app(tester, AppLifecycleState.inactive);
    pass(const Duration(seconds: 3));
    expect(spent, isEmpty);

    app(tester, AppLifecycleState.hidden);
    app(tester, AppLifecycleState.paused);
    expect(spent, [const Duration(seconds: 23)]);

    pass(const Duration(hours: 2));
    app(tester, AppLifecycleState.hidden);
    app(tester, AppLifecycleState.inactive);
    app(tester, AppLifecycleState.resumed);
    pass(const Duration(seconds: 4));
    navigator.currentState!.pop();

    expect(spent, [const Duration(seconds: 23), const Duration(seconds: 4)]);
    await tester.pumpAndSettle();
  });

  testWidgets('left alone for a minute, the count stops there', (tester) async {
    await pumpApp(tester);
    pass(const Duration(minutes: 5));

    navigator.currentState!.pop();

    expect(spent, [const Duration(seconds: 60)]);
    await tester.pumpAndSettle();
  });

  testWidgets('a touch keeps it counting, and one after being left alone '
      'starts it again from there', (tester) async {
    await pumpApp(tester);
    pass(const Duration(seconds: 50));
    await tester.tapAt(const Offset(100, 100));
    pass(const Duration(seconds: 50));
    await tester.tapAt(const Offset(100, 100));
    expect(spent, isEmpty, reason: 'never a minute with no touch');

    pass(const Duration(minutes: 4));
    await tester.tapAt(const Offset(100, 100));
    expect(spent, [const Duration(seconds: 160)], reason: '100, and a minute');

    pass(const Duration(seconds: 12));
    navigator.currentState!.pop();
    expect(spent.last, const Duration(seconds: 12));
    await tester.pumpAndSettle();
  });

  testWidgets('a video, a sound or the microphone keeps it counting with no '
      'touch, and the minute starts when it stops', (tester) async {
    await pumpApp(tester);
    pass(const Duration(seconds: 10));
    busy.value = true;
    pass(const Duration(minutes: 8));
    busy.value = false;
    pass(const Duration(seconds: 30));
    await tester.tapAt(const Offset(100, 100));
    expect(spent, isEmpty);

    pass(const Duration(minutes: 3));
    navigator.currentState!.pop();

    expect(spent, [const Duration(seconds: 10 + 480 + 30 + 60)]);
    await tester.pumpAndSettle();
  });

  testWidgets('a video starting after the page was left alone counts from '
      'its start', (tester) async {
    await pumpApp(tester);
    pass(const Duration(minutes: 3));
    busy.value = true;
    expect(spent, [const Duration(seconds: 60)]);

    pass(const Duration(minutes: 2));
    navigator.currentState!.pop();

    expect(spent.last, const Duration(minutes: 2), reason: 'still playing');
    await tester.pumpAndSettle();
  });

  testWidgets('less than a second isn’t said; a page replaced says its '
      'time as it goes', (tester) async {
    await pumpApp(tester);
    pass(const Duration(milliseconds: 400));
    unawaited(navigator.currentState!.pushReplacement(timedPage()));
    await tester.pumpAndSettle();
    expect(spent, isEmpty);

    pass(const Duration(seconds: 9));
    unawaited(
      navigator.currentState!.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
      ),
    );
    await tester.pumpAndSettle();

    expect(spent, [const Duration(seconds: 9)]);
  });
}
