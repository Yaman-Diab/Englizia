import 'package:englizia/core/l10n/content_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mixed = 'الفعل to be: am وis وare';

  test('only a title of both languages is set apart, as an Arabic line', () {
    expect(contentText(mixed), '${Unicode.RLI}$mixed${Unicode.PDI}');
    for (final plain in ['', 'Present simple', 'المضارع البسيط', 'الوحدة 3']) {
      expect(contentText(plain), plain);
    }
  });

  test('its words keep their order in an English page', () {
    double leftOf(String shown, String word) {
      final painter = TextPainter(
        text: TextSpan(text: shown, style: const TextStyle(fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      addTearDown(painter.dispose);
      final at = shown.indexOf(word);
      return painter
          .getBoxesForSelection(
            TextSelection(baseOffset: at, extentOffset: at + word.length),
          )
          .first
          .left;
    }

    // Read from the right: the Arabic first, then the English.
    expect(leftOf(mixed, 'الفعل'), lessThan(leftOf(mixed, 'to be')));
    final shown = contentText(mixed);
    expect(leftOf(shown, 'الفعل'), greaterThan(leftOf(shown, 'to be')));
  });

  test('a text with any Arabic is read as Arabic', () {
    expect(contentDirection('Last weekend تدل على الماضي'), TextDirection.rtl);
    expect(contentDirection('She plays.'), TextDirection.ltr);
  });
}
