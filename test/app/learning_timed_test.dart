import 'dart:async';

import 'package:englizia/app/shell/learning_timed.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late RouteObserver<PageRoute<dynamic>> pages;
  late DateTime clock;
  late List<Duration> spent;
  final navigator = GlobalKey<NavigatorState>();

  setUp(() {
    pages = RouteObserver<PageRoute<dynamic>>();
    clock = DateTime(2026, 12, 3, 9);
    spent = [];
  });

  void pass(Duration time) => clock = clock.add(time);

  Route<void> timedPage() => MaterialPageRoute<void>(
    builder: (_) => LearningTimed(
      pages: pages,
      onSpent: spent.add,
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
