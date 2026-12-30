import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUpAll(initLocalizationForTests);

  testWidgets('the words scroll away under the bar, never behind its button', (
    tester,
  ) async {
    await tester.pumpLocalized(
      Scaffold(
        body: SheetPage(
          sky: Colors.blue,
          head: const SizedBox(height: 300),
          headHeight: 300,
          bar: Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton(
              onPressed: () {},
              icon: const Icon(Icons.close_rounded),
            ),
          ),
          children: [
            for (var i = 0; i < 40; i++)
              SizedBox(height: 40, child: Text('$i')),
          ],
        ),
      ),
    );
    final close = find.byType(IconButton);
    final before = tester.getRect(close);
    double ground() => tester
        .widgetList<DecoratedBox>(
          find.ancestor(of: close, matching: find.byType(DecoratedBox)),
        )
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((box) => box.border != null)
        .color!
        .a;
    expect(ground(), 0);

    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -45));
      await tester.pump();
      final barFoot = tester.getRect(close).bottom;
      // Wherever a line has come level with the bar, the bar covers it.
      final level = find
          .byType(Text)
          .evaluate()
          .any((e) => tester.getRect(find.byWidget(e.widget)).top < barFoot);
      if (level) expect(ground(), 1);
    }
    expect(ground(), 1);
    expect(tester.getRect(close), before);
  });
}
