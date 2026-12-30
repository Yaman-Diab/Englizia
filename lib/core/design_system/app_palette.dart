import 'package:flutter/painting.dart';

/// Raw palette. Only `app_semantic_colors.dart` and `app_theme.dart` read it;
/// widgets use roles via `context.colors`.
///
/// The hues are the identity's (docs/product/); the shades are the redesign's
/// the owner approved (2026-12-30, ADR 33): calmer, none of them near black or
/// neon. A hue's numbers go from its lightest tint (50) to its darkest (900).
abstract final class AppPalette {
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);

  static const ink50 = Color(0xFFF4F7FC);
  static const ink100 = Color(0xFFE4EAF4);
  static const ink200 = Color(0xFFD8E0EC);
  static const ink500 = Color(0xFF5F6E8C);
  static const ink800 = Color(0xFF1F2D4D);

  static const blue50 = Color(0xFFF0F5FF);
  static const blue100 = Color(0xFFE4EEFF);
  static const blue200 = Color(0xFFC9DCFF);
  static const blue300 = Color(0xFF9DBDF5);
  static const blue400 = Color(0xFF6C9DF5);
  static const blue500 = Color(0xFF4A84F2);
  static const blue600 = Color(0xFF346FE3);
  static const blue700 = Color(0xFF2553B5);
  static const blue900 = Color(0xFF26385F);

  static const green100 = Color(0xFFDDF5E8);
  static const green300 = Color(0xFFA8E6C5);
  static const green400 = Color(0xFF4CC38A);
  static const green500 = Color(0xFF34B277);
  static const green600 = Color(0xFF1D8453);
  static const green700 = Color(0xFF186C43);
  static const green800 = Color(0xFF156840);
  static const green900 = Color(0xFF1F4234);

  static const orange100 = Color(0xFFFFEBDD);
  static const orange300 = Color(0xFFFFB48A);
  static const orange400 = Color(0xFFFF8A4C);
  static const orange500 = Color(0xFFFF7F41);
  static const orange600 = Color(0xFFF0703A);
  static const orange700 = Color(0xFFA8481A);
  static const orange800 = Color(0xFFC9571F);
  static const orange900 = Color(0xFF4A3329);

  /// Ink on orange500 and orange600, where white is too faint.
  static const orangeInk = Color(0xFF3A1604);

  static const amber100 = Color(0xFFFFF2D2);
  static const amber300 = Color(0xFFF3CD7D);
  static const amber400 = Color(0xFFFFC95C);
  static const amber450 = Color(0xFFFFC247);
  static const amber500 = Color(0xFFF5AE2E);
  static const amber600 = Color(0xFFD9962A);
  static const amber700 = Color(0xFF855609);
  static const amber900 = Color(0xFF463A22);

  static const violet100 = Color(0xFFEDE9FF);
  static const violet300 = Color(0xFFC6BDEE);
  static const violet400 = Color(0xFF9C8BF0);
  static const violet500 = Color(0xFF7E6AE6);
  static const violet600 = Color(0xFF6E5BD8);
  static const violet700 = Color(0xFF5343B4);
  static const violet900 = Color(0xFF37315C);

  static const red100 = Color(0xFFFFE8E5);
  static const red300 = Color(0xFFF7B9B3);
  static const red400 = Color(0xFFF0837A);
  static const red500 = Color(0xFFEE5F55);
  static const red600 = Color(0xFFC5433A);
  static const red700 = Color(0xFFB03A31);
  static const red800 = Color(0xFF9E332B);
  static const red900 = Color(0xFF4B2D2D);

  static const cyan100 = Color(0xFFDDF1F7);
  static const cyan300 = Color(0xFF8FD0E2);
  static const cyan400 = Color(0xFF5DB9D6);
  static const cyan500 = Color(0xFF3FA3C4);
  static const cyan600 = Color(0xFF1F6F8B);
  static const cyan700 = Color(0xFF1F6780);
  static const cyan800 = Color(0xFF165468);
  static const cyan900 = Color(0xFF22424E);

  static const yellow300 = Color(0xFFFDE047);

  // Dark neutrals: a quiet navy, never black.
  static const night950 = Color(0xFF141C2D);
  static const night925 = Color(0xFF121A2A);
  static const night900 = Color(0xFF1A2437);
  static const night800 = Color(0xFF1E293D);
  static const night700 = Color(0xFF26334B);
  static const night600 = Color(0xFF34415B);
  static const night400 = Color(0xFF7C8AA5);
  static const night300 = Color(0xFFAEBBD2);
  static const night100 = Color(0xFFEDF2FB);

  // The strong fills of dark mode where light's would glare or pale.
  static const blue600Dark = Color(0xFF3A6FE0);
  static const green600Dark = Color(0xFF23804F);
  static const cyan600Dark = Color(0xFF2A7C98);

  // "Coming soon" badge (designs, "Onboarding Option").
  static const soonBadgeBg = Color(0xFFFDF1DC);
  static const soonBadgeText = Color(0xFF8A5300);
  static const soonBadgeBgDark = Color(0xFF33270F);
  static const soonBadgeTextDark = Color(0xFFF5B54E);

  // Category tiles (designs, "Onboarding Option"): icon on tinted square.
  static const tileBlueBg = Color(0xFFE3EDFE);
  static const tileBlueFg = Color(0xFF2563EB);
  static const tileAmberBg = Color(0xFFFDF1DC);
  static const tileAmberFg = Color(0xFFB86E00);
  static const tileGreenBg = Color(0xFFDDF5E8);
  static const tileGreenFg = Color(0xFF1F8A4C);
  static const tileSkyBg = Color(0xFFDDF3FA);
  static const tileSkyFg = Color(0xFF0E7FA6);
  static const tileOrangeBg = Color(0xFFFFE8DA);
  static const tileOrangeFg = Color(0xFFD2560F);
  static const tileNavyBg = Color(0xFFE1E6F2);
  static const tileNavyFg = Color(0xFF1E3A8A);
  static const tileNeutralBg = Color(0xFFEEF3FB);
  static const tileNeutralFg = Color(0xFF2563EB);
  static const tileBlueBgDark = Color(0xFF17284A);
  static const tileBlueFgDark = Color(0xFF8AB4FF);
  static const tileAmberBgDark = Color(0xFF33270F);
  static const tileAmberFgDark = Color(0xFFF5B54E);
  static const tileGreenBgDark = Color(0xFF10301F);
  static const tileGreenFgDark = Color(0xFF5FD394);
  static const tileSkyBgDark = Color(0xFF0F2C36);
  static const tileSkyFgDark = Color(0xFF5CCBEA);
  static const tileOrangeBgDark = Color(0xFF3A2012);
  static const tileOrangeFgDark = Color(0xFFFF9A5C);
  static const tileNavyBgDark = Color(0xFF1A2236);
  static const tileNavyFgDark = Color(0xFF9DB3E8);
  static const tileNeutralBgDark = Color(0xFF1A2640);
  static const tileNeutralFgDark = Color(0xFF8AB4FF);

  /// Caption background over video: black at 60%.
  static const captionScrim = Color(0x99000000);
}
