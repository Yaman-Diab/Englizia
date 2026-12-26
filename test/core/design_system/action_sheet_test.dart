import 'dart:async';

import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/action_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUpAll(initLocalizationForTests);

  late List<SheetAction?> answers;

  Future<void> open(
    WidgetTester tester, {
    MascotExpression? guide = MascotExpression.hopeful,
    bool primaryStays = true,
    bool reduceMotion = false,
  }) async {
    answers = [];
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: reduceMotion);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    late BuildContext page;
    await tester.pumpLocalized(
      Builder(
        builder: (context) {
          page = context;
          return const Text('page');
        },
      ),
    );
    unawaited(
      showActionSheet(
        page,
        guide: guide,
        primaryStays: primaryStays,
        title: 'title',
        body: 'body',
        primaryLabel: 'stay',
        secondaryLabel: 'leave',
        outlinedSecondary: true,
      ).then(answers.add),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  MascotExpression face(WidgetTester tester) =>
      tester.widget<Mascot>(find.byType(Mascot)).expression;

  /// The rest of the sheet's way down.
  Future<void> goDown(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(AppMotion.sheetOut);
    await tester.pump(const Duration(milliseconds: 20));
  }

  testWidgets('staying makes the guide glad, then the sheet goes', (
    tester,
  ) async {
    await open(tester);
    expect(face(tester), MascotExpression.hopeful);

    await tester.tap(find.text('stay'));
    await tester.pump();
    expect(face(tester), MascotExpression.happy);
    expect(answers, isEmpty);

    // Pressed again, it is still one answer.
    await tester.tap(find.text('stay'));
    await tester.pump(AppMotion.guideGlad);
    await goDown(tester);
    expect(answers, [SheetAction.primary]);
    expect(find.text('page'), findsOneWidget);
    expect(find.text('title'), findsNothing);
  });

  testWidgets('leaving never waits', (tester) async {
    await open(tester);
    await tester.tap(find.text('leave'));
    await goDown(tester);
    expect(answers, [SheetAction.secondary]);
  });

  testWidgets('a sheet closed while the guide is glad closes nothing else', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('stay'));
    await tester.pump(AppMotion.guideGlad - const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(20, 40));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(answers, [null]);
    expect(find.text('page'), findsOneWidget);
  });

  testWidgets('an action that is not staying closes at once', (tester) async {
    await open(tester, guide: MascotExpression.understand, primaryStays: false);
    await tester.tap(find.text('stay'));
    await goDown(tester);
    expect(answers, [SheetAction.primary]);
  });

  testWidgets('so does staying with motion reduced', (tester) async {
    await open(tester, reduceMotion: true);
    await tester.tap(find.text('stay'));
    await goDown(tester);
    expect(answers, [SheetAction.primary]);
  });

  testWidgets('the farewell waves once, and its arm never jumps', (
    tester,
  ) async {
    await open(tester, guide: MascotExpression.farewell);
    Mascot guide() => tester.widget<Mascot>(find.byType(Mascot));
    expect((guide().waving, guide().waveOnce), (true, true));
    await tester.tap(find.text('stay'));
    await tester.pump();
    expect(guide().expression, MascotExpression.happy);
    expect(guide().waving, isTrue);
    await tester.pump(AppMotion.guideGlad);
    await goDown(tester);
  });
}
