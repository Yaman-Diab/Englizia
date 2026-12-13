import 'package:easy_localization/easy_localization.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/domain/entities/level_end.dart';
import 'package:englizia/features/home/presentation/level_complete/pages/level_complete_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

const _a1 = HomeLevelRef(id: 'l1', label: 'A1');
const _a2 = HomeLevelRef(id: 'l2', label: 'A2');
const _seventh = HomeLevelRef(id: 'g7', label: 'الصف 7', name: 'الصف السابع');
const _eighth = HomeLevelRef(id: 'g8', label: 'الصف 8', name: 'الصف الثامن');

void main() {
  setUpAll(initLocalizationForTests);

  Future<List<LevelEndChoice?>> pump(
    WidgetTester tester,
    LevelEnd end, {
    LayoutCase? layout,
  }) async {
    final choices = <LevelEndChoice?>[];
    var shown = 0;
    await tester.pumpLocalized(
      LevelCompletePage(
        key: ValueKey(end),
        end: end,
        onDone: choices.add,
        onShown: () => shown++,
      ),
      locale: layout?.locale ?? const Locale('ar'),
      size: layout?.size ?? defaultViewport,
      themeMode: layout?.themeMode ?? ThemeMode.light,
    );
    await tester.settleEntrance(HeroEntrance.settled);
    expect(shown, 1);
    return choices;
  }

  testWidgets('moved on: «أنت الآن في A2» and «ابدأ A2»', (tester) async {
    final choices = await pump(
      tester,
      const LevelEnd(kind: LevelEndKind.moved, done: _a1, next: _a2),
    );
    expect(
      find.text('level_end_moved'.tr(namedArgs: {'done': 'A1', 'next': 'A2'})),
      findsOneWidget,
    );
    await tester.tap(find.text('home_start_level'.tr(args: ['A2'])));
    expect(choices, [null]);
  });

  testWidgets('nothing after it: «قريبًا» and back to the map', (tester) async {
    final choices = await pump(
      tester,
      const LevelEnd(kind: LevelEndKind.nextSoon, done: _a1),
    );
    expect(find.text('level_end_soon'.tr(args: ['A1'])), findsOneWidget);
    await tester.tap(find.text('level_end_to_map'.tr()));
    expect(choices, [null]);
  });

  testWidgets('a grade: move on, or stay, named by the grade', (tester) async {
    final choices = await pump(
      tester,
      const LevelEnd(kind: LevelEndKind.grade, done: _seventh, next: _eighth),
    );
    expect(
      find.text('home_grade_done'.tr(args: ['الصف السابع'])),
      findsOneWidget,
    );
    await tester.tap(
      find.text('level_end_next_grade'.tr(args: ['الصف الثامن'])),
    );
    await tester.tap(find.text('level_end_stay'.tr(args: ['الصف السابع'])));
    expect(choices, [LevelEndChoice.nextGrade, null]);
  });

  testWidgets('the last grade: only back to the map', (tester) async {
    await pump(
      tester,
      const LevelEnd(kind: LevelEndKind.grade, done: _seventh),
    );
    expect(find.text('level_end_to_map'.tr()), findsOneWidget);
    expect(find.text('level_end_stay'.tr(args: ['الصف السابع'])), findsNothing);
  });

  testLayouts('lays out without overflow', (tester, layout) async {
    for (final end in const [
      LevelEnd(kind: LevelEndKind.moved, done: _a1, next: _a2),
      LevelEnd(kind: LevelEndKind.grade, done: _seventh, next: _eighth),
    ]) {
      await pump(tester, end, layout: layout);
      expect(tester.takeException(), isNull);
    }
  });
}
