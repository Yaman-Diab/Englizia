import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/rolling_number.dart';
import 'package:englizia/core/design_system/widgets/content_app_bar.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/failure_snack_bar.dart';
import 'package:englizia/core/design_system/widgets/question_scroll.dart';
import 'package:englizia/core/error/failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  setUpAll(initLocalizationForTests);

  const child = Key('child');

  Future<Rect> widthIn(WidgetTester tester, Size size) async {
    await tester.pumpLocalized(
      const Scaffold(
        body: ContentWidth(child: SizedBox.expand(key: child)),
      ),
      size: size,
    );
    return tester.getRect(find.byKey(child));
  }

  group('ContentWidth', () {
    for (final size in [
      narrowViewport,
      defaultViewport,
      const Size(600, 900),
    ]) {
      testWidgets('leaves a ${size.width.toInt()} window whole', (
        tester,
      ) async {
        expect(await widthIn(tester, size), Offset.zero & size);
      });
    }

    for (final size in [tabletViewport, const Size(1024, 1366)]) {
      testWidgets('is a column in the middle of ${size.width.toInt()}', (
        tester,
      ) async {
        final rect = await widthIn(tester, size);
        expect(rect.width, AppSizes.contentMaxWidth);
        expect(rect.center.dx, size.width / 2);
        expect(rect.height, size.height);
      });
    }

    testWidgets('measures itself as its column', (tester) async {
      await tester.pumpLocalized(
        const Scaffold(
          body: SingleChildScrollView(
            child: IntrinsicHeight(
              child: ContentWidth(
                child: AspectRatio(key: child, aspectRatio: 2),
              ),
            ),
          ),
        ),
        size: tabletViewport,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(child)), const Size(600, 300));
    });

    testWidgets('as padding, gives a scroll view the same column', (
      tester,
    ) async {
      await tester.pumpLocalized(
        Builder(
          builder: (context) => Scaffold(
            body: ListView(
              padding: context.contentPadding(
                const EdgeInsetsDirectional.symmetric(horizontal: 24),
              ),
              children: const [SizedBox(key: child, height: 40)],
            ),
          ),
        ),
        size: tabletViewport,
      );
      final rect = tester.getRect(find.byKey(child));
      expect(rect.width, AppSizes.contentMaxWidth - 48);
      expect(rect.center.dx, tabletViewport.width / 2);
    });
  });

  group('text', () {
    Future<double> bodyOn(WidgetTester tester, Size size) async {
      late double body;
      await tester.pumpLocalized(
        Builder(
          builder: (context) {
            body = context.texts.body.fontSize!;
            return const SizedBox();
          },
        ),
        size: size,
      );
      // The theme moves to a new size in a moment.
      await tester.pump(const Duration(seconds: 1));
      return body;
    }

    testWidgets('follows a phone\'s width, and stops at the widest', (
      tester,
    ) async {
      expect(await bodyOn(tester, AppTheme.designSize), 16);
      expect(await bodyOn(tester, narrowViewport), closeTo(13.65, .01));
      final widest = await bodyOn(tester, const Size(430, 932));
      expect(widest, closeTo(18.35, .01));
      expect(await bodyOn(tester, tabletViewport), widest);
      expect(await bodyOn(tester, const Size(1366, 1024)), widest);
      expect(await bodyOn(tester, const Size(240, 640)), closeTo(13.65, .01));
    });
  });

  group('QuestionScroll', () {
    Future<void> pump(WidgetTester tester, Size size, {double sheet = 0}) =>
        tester.pumpLocalized(
          Scaffold(
            body: Column(
              children: [
                const Expanded(
                  child: QuestionScroll(
                    padding: EdgeInsetsDirectional.all(24),
                    child: SizedBox(key: child, height: 200),
                  ),
                ),
                SizedBox(height: sheet),
              ],
            ),
          ),
          size: size,
        );

    testWidgets('starts at a phone\'s top', (tester) async {
      await pump(tester, defaultViewport);
      expect(tester.getRect(find.byKey(child)).top, 24);
    });

    testWidgets('stands in a tablet\'s middle, still under a sheet', (
      tester,
    ) async {
      await pump(tester, tabletViewport);
      final rect = tester.getRect(find.byKey(child));
      expect(rect.center.dy, tabletViewport.height / 2);
      expect(rect.width, AppSizes.contentMaxWidth - 48);

      await pump(tester, tabletViewport, sheet: 300);
      expect(tester.getRect(find.byKey(child)), rect);
    });
  });

  testWidgets('a page\'s bar is in line with its column', (tester) async {
    await tester.pumpLocalized(
      Scaffold(
        appBar: ContentAppBar(title: 'title', onBack: () {}),
      ),
      size: tabletViewport,
    );
    final button = tester.getRect(find.byType(IconButton));
    expect(
      tabletViewport.width - button.right,
      greaterThanOrEqualTo(
        (tabletViewport.width - AppSizes.contentMaxWidth) / 2,
      ),
    );
  });

  testWidgets('a sheet and a band are no wider than the column', (
    tester,
  ) async {
    late BuildContext page;
    await tester.pumpLocalized(
      Scaffold(
        body: Builder(
          builder: (context) {
            page = context;
            return const SizedBox();
          },
        ),
      ),
      size: tabletViewport,
    );
    showFailureSnackBar(page, const NetworkFailure());
    await tester.settleFrames();
    final band = find.descendant(
      of: find.byType(SnackBar),
      matching: find.byType(Material),
    );
    expect(tester.getSize(band.first).width, lessThan(600));

    showModalBottomSheet<void>(
      context: page,
      builder: (_) => const SizedBox(height: 80, width: double.infinity),
    ).ignore();
    await tester.settleFrames();
    final sheet = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(Material),
    );
    expect(tester.getSize(sheet.first).width, AppSizes.contentMaxWidth);
  });

  testWidgets('a number rolls in no more room than one takes', (tester) async {
    await tester.pumpLocalized(
      const Scaffold(
        body: Center(
          child: SizedBox(
            height: 24,
            child: RollingNumber(
              from: 1,
              to: 2,
              delay: Duration.zero,
              style: TextStyle(fontSize: 18, height: 1.2),
            ),
          ),
        ),
      ),
    );
    await tester.settleFrames();
    expect(tester.takeException(), isNull);
    expect(tester.getCenter(find.text('2')).dy, defaultViewport.height / 2);
  });
}
