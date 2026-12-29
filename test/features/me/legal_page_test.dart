import 'dart:io';

import 'package:englizia/core/l10n/app_locales.dart';
import 'package:englizia/features/me/presentation/legal/pages/legal_page.dart';
import 'package:englizia/features/me/presentation/legal/widgets/legal_text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

/// Reads the page's text from the repository, as the app's assets would.
class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

void main() {
  setUpAll(initLocalizationForTests);

  group('parseLegalText', () {
    test('reads titles, headings, lists and joined paragraphs', () {
      final blocks = parseLegalText(
        '# Title\n\n**Bold** start\nsecond line\n\n## 1. Who\n\n'
        '- one\n2. two\n### Part\n> quoted\n---\n',
      );
      expect(blocks.map((b) => (b.runtimeType, b.text)), [
        (LegalTitle, 'Title'),
        (LegalParagraph, '**Bold** start second line'),
        (LegalHeading, '1. Who'),
        (LegalItem, 'one'),
        (LegalItem, 'two'),
        (LegalHeading, 'Part'),
        (LegalParagraph, 'quoted'),
      ]);
      expect((blocks[4] as LegalItem).mark, '2.');
      expect((blocks[5] as LegalHeading).minor, isTrue);
    });

    test('cuts bold runs at their marks', () {
      expect(legalRuns('a **b** c'), [
        (text: 'a ', bold: false),
        (text: 'b', bold: true),
        (text: ' c', bold: false),
      ]);
    });

    test('every published page has its title first', () {
      for (final document in LegalDocument.values) {
        for (final language in ['ar', 'en']) {
          final text = File(
            LegalPage.assetOf(document, language),
          ).readAsStringSync();
          expect(parseLegalText(text).first, isA<LegalTitle>());
        }
      }
    });
  });

  testLayouts('the privacy policy reads from its own copy', (
    tester,
    layout,
  ) async {
    await tester.pumpLocalized(
      LegalPage(document: LegalDocument.privacy, bundle: _DiskBundle()),
      locale: layout.locale,
      themeMode: layout.themeMode,
      size: layout.size,
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    final title = layout.locale == AppLocales.arabic
        ? 'سياسة الخصوصية'
        : 'Privacy Policy';
    // The app bar's and the page's own title.
    expect(find.text(title), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
