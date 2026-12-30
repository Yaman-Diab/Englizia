import 'dart:math' as math;

import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_text_styles.dart';
import 'package:englizia/core/design_system/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  const textMin = 4.5;
  const fillMin = 3.0;
  // Light fills below 3:1 on white. States always pair the color with an icon
  // and text, so the color is never the only signal; white on a block uses the
  // tone's strong, checked below.
  const docFillsBelowThree = {'success', 'streak', 'reward', 'speech'};

  for (final (name, c) in [
    ('light', AppSemanticColors.light),
    ('dark', AppSemanticColors.dark),
  ]) {
    group('$name contrast (WCAG AA)', () {
      test('neutral text on background and surface', () {
        for (final bg in [c.background, c.surface]) {
          expect(contrast(c.textPrimary, bg), greaterThanOrEqualTo(textMin));
          expect(contrast(c.textSecondary, bg), greaterThanOrEqualTo(textMin));
        }
      });

      test('a white label on every strong block that takes one', () {
        for (final tone in [
          c.primary,
          c.success,
          c.ai,
          c.error,
          c.info,
          c.speech,
        ]) {
          expect(
            contrast(c.onPrimaryStrong, tone.strong),
            greaterThanOrEqualTo(textMin),
            reason: '${tone.strong}',
          );
        }
      });

      final tones = {
        'primary': c.primary,
        'success': c.success,
        'streak': c.streak,
        'reward': c.reward,
        'ai': c.ai,
        'error': c.error,
        'info': c.info,
        'speech': c.speech,
      };

      for (final MapEntry(key: tone, value: colors) in tones.entries) {
        test('$tone text on surface, background and its own surface', () {
          for (final bg in [c.surface, c.background, colors.surface]) {
            expect(
              contrast(colors.text, bg),
              greaterThanOrEqualTo(textMin),
              reason: '$tone text on $bg',
            );
          }
        });
      }

      test('fills on surface (doc-mandated light fills excepted)', () {
        for (final MapEntry(key: tone, value: colors) in tones.entries) {
          if (name == 'light' && docFillsBelowThree.contains(tone)) continue;
          expect(
            contrast(colors.fill, c.surface),
            greaterThanOrEqualTo(fillMin),
            reason: '$tone fill',
          );
        }
      });

      test('spoken word stays readable on the karaoke highlight', () {
        expect(
          contrast(c.textPrimary, c.reader.karaokeBackground),
          greaterThanOrEqualTo(textMin),
        );
      });
    });
  }

  test("the redesign's light tokens are pinned (ADR 33)", () {
    const light = AppSemanticColors.light;
    final expected = <String, (Color, int)>{
      'PRIMARY': (light.primary.fill, 0xFF4A84F2),
      'PRIMARY_STRONG': (light.primary.strong, 0xFF346FE3),
      'PRIMARY_EDGE': (light.primary.edge, 0xFF2553B5),
      'PRIMARY_SURFACE': (light.primary.surface, 0xFFE4EEFF),
      'SUCCESS': (light.success.fill, 0xFF34B277),
      'SUCCESS_STRONG': (light.success.strong, 0xFF1D8453),
      'SUCCESS_SURFACE': (light.success.surface, 0xFFDDF5E8),
      'STREAK': (light.streak.fill, 0xFFFF7F41),
      'AI_SPECIAL': (light.ai.fill, 0xFF7E6AE6),
      'AI_STRONG': (light.ai.strong, 0xFF6E5BD8),
      'REWARD': (light.reward.fill, 0xFFF5AE2E),
      'ERROR': (light.error.fill, 0xFFEE5F55),
      'ERROR_STRONG': (light.error.strong, 0xFFC5433A),
      'ERROR_SURFACE': (light.error.surface, 0xFFFFE8E5),
      'SPEECH': (light.speech.fill, 0xFF3FA3C4),
      'TEXT_PRIMARY': (light.textPrimary, 0xFF1F2D4D),
      'TEXT_SECONDARY': (light.textSecondary, 0xFF5F6E8C),
      'BACKGROUND': (light.background, 0xFFFFFFFF),
      'SURFACE': (light.surface, 0xFFFFFFFF),
      'SOFT': (light.soft, 0xFFF4F7FC),
      'BORDER': (light.border, 0xFFE4EAF4),
      'EDGE': (light.edge, 0xFFD8E0EC),
    };
    expected.forEach((token, pair) {
      expect(pair.$1, Color(pair.$2), reason: token);
    });
  });

  test("the redesign's dark tokens are pinned (ADR 33)", () {
    const dark = AppSemanticColors.dark;
    final expected = <String, (Color, int)>{
      'PRIMARY': (dark.primary.fill, 0xFF6C9DF5),
      'PRIMARY_STRONG': (dark.primary.strong, 0xFF3A6FE0),
      'PRIMARY_TEXT': (dark.primary.text, 0xFF9DBDF5),
      'PRIMARY_SURFACE': (dark.primary.surface, 0xFF26385F),
      'SUCCESS': (dark.success.fill, 0xFF4CC38A),
      'SUCCESS_TEXT': (dark.success.text, 0xFFA8E6C5),
      'SUCCESS_SURFACE': (dark.success.surface, 0xFF1F4234),
      'REWARD': (dark.reward.fill, 0xFFFFC95C),
      'ERROR': (dark.error.fill, 0xFFF0837A),
      'ERROR_TEXT': (dark.error.text, 0xFFF7B9B3),
      'ERROR_SURFACE': (dark.error.surface, 0xFF4B2D2D),
      'BACKGROUND': (dark.background, 0xFF141C2D),
      'SURFACE': (dark.surface, 0xFF1E293D),
      'SOFT': (dark.soft, 0xFF1A2437),
      'BORDER': (dark.border, 0xFF34415B),
      'TEXT_PRIMARY': (dark.textPrimary, 0xFFEDF2FB),
      'TEXT_SECONDARY': (dark.textSecondary, 0xFFAEBBD2),
    };
    expected.forEach((token, pair) {
      expect(pair.$1, Color(pair.$2), reason: token);
    });
  });

  test("the reader's colors are pinned", () {
    const light = AppSemanticColors.light;
    const dark = AppSemanticColors.dark;
    expect(light.reader.karaokeBackground, const Color(0xFFC9DCFF));
    expect(dark.reader.karaokeBackground, const Color(0xFF2553B5));
    expect(light.reader.sentenceBand, const Color(0xFFF0F5FF));
    expect(dark.reader.sentenceBand, const Color(0xFF26385F));
    expect(light.reader.selectedWord, const Color(0xFF346FE3));
    expect(dark.reader.selectedWord, const Color(0xFF6C9DF5));
    expect(light.reader.captionArabic, const Color(0xFFFDE047));
  });

  test('category tiles follow the designs and keep the icon readable', () {
    const expected = {
      TileTone.blue: (0xFFE3EDFE, 0xFF2563EB, 0xFF17284A, 0xFF8AB4FF),
      TileTone.amber: (0xFFFDF1DC, 0xFFB86E00, 0xFF33270F, 0xFFF5B54E),
      TileTone.green: (0xFFDDF5E8, 0xFF1F8A4C, 0xFF10301F, 0xFF5FD394),
      TileTone.sky: (0xFFDDF3FA, 0xFF0E7FA6, 0xFF0F2C36, 0xFF5CCBEA),
      TileTone.orange: (0xFFFFE8DA, 0xFFD2560F, 0xFF3A2012, 0xFFFF9A5C),
      TileTone.navy: (0xFFE1E6F2, 0xFF1E3A8A, 0xFF1A2236, 0xFF9DB3E8),
      TileTone.neutral: (0xFFEEF3FB, 0xFF2563EB, 0xFF1A2640, 0xFF8AB4FF),
    };
    for (final MapEntry(key: tone, value: v) in expected.entries) {
      final light = AppSemanticColors.light.tiles.of(tone);
      final dark = AppSemanticColors.dark.tiles.of(tone);
      expect(light.background, Color(v.$1), reason: '$tone light bg');
      expect(light.icon, Color(v.$2), reason: '$tone light icon');
      expect(dark.background, Color(v.$3), reason: '$tone dark bg');
      expect(dark.icon, Color(v.$4), reason: '$tone dark icon');
      // Icons need 3:1 against what they sit on.
      expect(
        contrast(light.icon, light.background),
        greaterThanOrEqualTo(fillMin),
      );
      expect(
        contrast(dark.icon, dark.background),
        greaterThanOrEqualTo(fillMin),
      );
    }
  });

  test('the soon badge follows the designs and keeps its text readable', () {
    const light = AppSemanticColors.light;
    const dark = AppSemanticColors.dark;
    expect(light.soonBadge.background, const Color(0xFFFDF1DC));
    expect(light.soonBadge.text, const Color(0xFF8A5300));
    expect(dark.soonBadge.background, const Color(0xFF33270F));
    expect(dark.soonBadge.text, const Color(0xFFF5B54E));
    for (final badge in [light.soonBadge, dark.soonBadge]) {
      expect(
        contrast(badge.text, badge.background),
        greaterThanOrEqualTo(textMin),
      );
    }
  });

  testWidgets('every font weight in use loads from bundled assets', (
    tester,
  ) async {
    // Runtime fetching is off (flutter_test_config.dart), so a missing or
    // misnamed file in assets/fonts makes this throw.
    await tester.runAsync(() async {
      AppFonts.primary(const TextStyle(fontWeight: FontWeight.w400));
      AppFonts.primary(const TextStyle(fontWeight: FontWeight.w600));
      AppFonts.kids(const TextStyle(fontWeight: FontWeight.w400));
      AppFonts.kids(const TextStyle(fontWeight: FontWeight.w700));
      await GoogleFonts.pendingFonts();
    });
  });

  testWidgets('type scale matches the identity doc at the design width', (
    tester,
  ) async {
    tester.view
      ..physicalSize = AppTheme.designSize
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    late AppTextStyles arabic;
    late AppTextStyles english;
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: AppTheme.designSize,
        builder: (context, _) {
          arabic = AppTheme.light(isArabic: true).extension<AppTextStyles>()!;
          english = AppTheme.light(isArabic: false).extension<AppTextStyles>()!;
          return const SizedBox();
        },
      ),
    );

    expect(english.display.fontSize, 28);
    expect(english.title.fontSize, 22);
    expect(english.reading.fontSize, 20);
    expect(english.body.fontSize, 16);
    expect(english.caption.fontSize, 13);
    expect(english.body.height, closeTo(26 / 16, 0.001));
    expect(english.display.fontWeight, FontWeight.w600);
    expect(english.body.fontWeight, FontWeight.w400);
    expect(english.captionStrong.fontWeight, FontWeight.w600);
    expect(english.body.fontFamily, isNot(english.bodyStrong.fontFamily));
    // Arabic running text never goes below 1.7.
    expect(arabic.body.height, 1.7);
    expect(arabic.caption.height, 1.7);
    expect(arabic.reading.height, closeTo(36 / 20, 0.001));
  });
}
