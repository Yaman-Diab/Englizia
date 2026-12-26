import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/burst.dart';
import 'package:englizia/core/design_system/widgets/question_title.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUpAll(initLocalizationForTests);

  group('Burst', () {
    const card = Key('card');

    Future<void> pump(
      WidgetTester tester, {
      required bool on,
      bool reduce = false,
    }) => tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: Center(
          child: Burst(
            on: on,
            color: const Color(0xFF00FF00),
            child: const SizedBox(key: card, width: 100, height: 60),
          ),
        ),
      ),
    );

    Finder sparks() => find.descendant(
      of: find.byType(Burst),
      matching: find.byType(CustomPaint),
    );

    testWidgets('throws its sparks once, as it turns on', (tester) async {
      await pump(tester, on: false);
      expect(sparks(), isNot(paints..circle()));

      await pump(tester, on: true);
      await tester.pump(AppMotion.burst ~/ 2);
      expect(sparks(), paints..circle());

      await tester.pump(AppMotion.burst);
      expect(sparks(), isNot(paints..circle()));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('has none on the first build, or under reduce motion', (
      tester,
    ) async {
      await pump(tester, on: true);
      await tester.pump(AppMotion.burst ~/ 2);
      expect(sparks(), isNot(paints..circle()));

      await pump(tester, on: false, reduce: true);
      await pump(tester, on: true, reduce: true);
      await tester.pump(AppMotion.burst ~/ 2);
      expect(sparks(), isNot(paints..circle()));
    });
  });

  testWidgets('a question\'s title is a header, said by its own label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpLocalized(
      const Scaffold(body: QuestionTitle('title', semanticLabel: 'one of ten')),
    );

    expect(
      tester.getSemantics(find.text('title')),
      isSemantics(label: 'one of ten', isHeader: true),
    );
    semantics.dispose();
  });
}
