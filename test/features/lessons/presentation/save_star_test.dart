import 'package:englizia/core/audio/app_sound.dart';
import 'package:englizia/features/lessons/presentation/widgets/save_star.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

void main() {
  setUpAll(initLocalizationForTests);

  Future<void> pump(WidgetTester tester, {required bool saved}) async {
    await tester.pumpLocalized(
      Center(
        child: SaveStar(saved: saved, onTap: () {}),
      ),
    );
    await tester.tap(find.byType(SaveStar));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('a word saved has its pop', (tester) async {
    final sounds = hearSounds();

    await pump(tester, saved: false);

    expect(sounds.played, [AppSound.saveWord]);
  });

  testWidgets('a star taken back sounds as anything removed', (tester) async {
    final sounds = hearSounds();

    await pump(tester, saved: true);

    expect(sounds.played, [AppSound.remove]);
  });
}
