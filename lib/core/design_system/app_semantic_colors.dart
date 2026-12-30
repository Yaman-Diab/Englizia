import 'package:englizia/core/design_system/app_palette.dart';
import 'package:flutter/material.dart';

/// One status role from the identity doc, split by use:
/// - [fill]: icons, option borders, progress, large areas (≥3:1).
/// - [text]: any text in the role color, e.g. "✓ صحيح" (≥4.5:1).
/// - [surface]: light background that [text] is written on.
/// - [strong]: a solid block a white label or icon sits on (a button, a stop
///   of the path); reward's and streak's carry icons and big numbers only.
/// - [edge]: the darker edge such a block stands on.
///
/// A state is never conveyed by color alone — always with an icon and text.
@immutable
final class ToneColors {
  const ToneColors({
    required this.fill,
    required this.text,
    required this.surface,
    required this.strong,
    required this.edge,
  });

  final Color fill;
  final Color text;
  final Color surface;
  final Color strong;
  final Color edge;

  static ToneColors lerp(ToneColors a, ToneColors b, double t) => ToneColors(
    fill: Color.lerp(a.fill, b.fill, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    surface: Color.lerp(a.surface, b.surface, t)!,
    strong: Color.lerp(a.strong, b.strong, t)!,
    edge: Color.lerp(a.edge, b.edge, t)!,
  );
}

/// Interactive reader + video caption tokens.
@immutable
final class ReaderColors {
  const ReaderColors({
    required this.karaokeBackground,
    required this.sentenceBand,
    required this.tappableUnderline,
    required this.selectedWord,
  });

  /// KARAOKE_BG — behind the word being spoken (text stays textPrimary, bold).
  final Color karaokeBackground;

  /// SENTENCE_BAND — behind the current sentence.
  final Color sentenceBand;

  /// TAPPABLE_UNDERLINE — dotted, 2px, under tappable words.
  final Color tappableUnderline;

  /// Selected word and every word of its (possibly non-adjacent) span, bold.
  final Color selectedWord;

  /// Captions sit on video, so they are identical in light and dark.
  Color get captionEnglish => AppPalette.white;
  Color get captionArabic => AppPalette.yellow300;
  Color get captionBackground => AppPalette.captionScrim;

  /// The player is black in any theme.
  Color get videoBackground => AppPalette.black;
  Color get onVideo => AppPalette.white;
  Color get videoBoard => const Color(0xFF10151F);
  Color get videoCard => const Color(0xEB10151F);
  Color get videoDim => AppPalette.black.withValues(alpha: .4);
  Color get videoChip => AppPalette.black.withValues(alpha: .72);
  Color get videoTrack => AppPalette.white.withValues(alpha: .2);
  Color get videoBuffered => AppPalette.white.withValues(alpha: .4);
  Color get videoRipple => AppPalette.white.withValues(alpha: .18);

  static ReaderColors lerp(
    ReaderColors a,
    ReaderColors b,
    double t,
  ) => ReaderColors(
    karaokeBackground: Color.lerp(a.karaokeBackground, b.karaokeBackground, t)!,
    sentenceBand: Color.lerp(a.sentenceBand, b.sentenceBand, t)!,
    tappableUnderline: Color.lerp(a.tappableUnderline, b.tappableUnderline, t)!,
    selectedWord: Color.lerp(a.selectedWord, b.selectedWord, t)!,
  );
}

/// A small status badge: [text] on [background] (≥4.5:1).
@immutable
final class BadgeColors {
  const BadgeColors({required this.background, required this.text});

  final Color background;
  final Color text;

  static BadgeColors lerp(BadgeColors a, BadgeColors b, double t) =>
      BadgeColors(
        background: Color.lerp(a.background, b.background, t)!,
        text: Color.lerp(a.text, b.text, t)!,
      );
}

/// Which of the six category tile colors an icon tile uses (designs,
/// "Onboarding Option"). The tone tells the categories apart; it carries no
/// meaning, so it never replaces a label. [neutral] is the plain tile of
/// lists whose items are not categories (reminder times).
enum TileTone { blue, amber, green, sky, orange, navy, neutral }

/// One category tile: the square's [background] and the [icon] drawn on it.
@immutable
final class TileColors {
  const TileColors({required this.background, required this.icon});

  final Color background;
  final Color icon;

  static TileColors lerp(TileColors a, TileColors b, double t) => TileColors(
    background: Color.lerp(a.background, b.background, t)!,
    icon: Color.lerp(a.icon, b.icon, t)!,
  );
}

/// The category tiles, read with [of].
@immutable
final class CategoryTiles {
  const CategoryTiles({
    required this.blue,
    required this.amber,
    required this.green,
    required this.sky,
    required this.orange,
    required this.navy,
    required this.neutral,
  });

  final TileColors blue;
  final TileColors amber;
  final TileColors green;
  final TileColors sky;
  final TileColors orange;
  final TileColors navy;
  final TileColors neutral;

  TileColors of(TileTone tone) => switch (tone) {
    TileTone.blue => blue,
    TileTone.amber => amber,
    TileTone.green => green,
    TileTone.sky => sky,
    TileTone.orange => orange,
    TileTone.navy => navy,
    TileTone.neutral => neutral,
  };

  static CategoryTiles lerp(CategoryTiles a, CategoryTiles b, double t) =>
      CategoryTiles(
        blue: TileColors.lerp(a.blue, b.blue, t),
        amber: TileColors.lerp(a.amber, b.amber, t),
        green: TileColors.lerp(a.green, b.green, t),
        sky: TileColors.lerp(a.sky, b.sky, t),
        orange: TileColors.lerp(a.orange, b.orange, t),
        navy: TileColors.lerp(a.navy, b.navy, t),
        neutral: TileColors.lerp(a.neutral, b.neutral, t),
      );

  static const light = CategoryTiles(
    blue: TileColors(
      background: AppPalette.tileBlueBg,
      icon: AppPalette.tileBlueFg,
    ),
    amber: TileColors(
      background: AppPalette.tileAmberBg,
      icon: AppPalette.tileAmberFg,
    ),
    green: TileColors(
      background: AppPalette.tileGreenBg,
      icon: AppPalette.tileGreenFg,
    ),
    sky: TileColors(
      background: AppPalette.tileSkyBg,
      icon: AppPalette.tileSkyFg,
    ),
    orange: TileColors(
      background: AppPalette.tileOrangeBg,
      icon: AppPalette.tileOrangeFg,
    ),
    navy: TileColors(
      background: AppPalette.tileNavyBg,
      icon: AppPalette.tileNavyFg,
    ),
    neutral: TileColors(
      background: AppPalette.tileNeutralBg,
      icon: AppPalette.tileNeutralFg,
    ),
  );

  static const dark = CategoryTiles(
    blue: TileColors(
      background: AppPalette.tileBlueBgDark,
      icon: AppPalette.tileBlueFgDark,
    ),
    amber: TileColors(
      background: AppPalette.tileAmberBgDark,
      icon: AppPalette.tileAmberFgDark,
    ),
    green: TileColors(
      background: AppPalette.tileGreenBgDark,
      icon: AppPalette.tileGreenFgDark,
    ),
    sky: TileColors(
      background: AppPalette.tileSkyBgDark,
      icon: AppPalette.tileSkyFgDark,
    ),
    orange: TileColors(
      background: AppPalette.tileOrangeBgDark,
      icon: AppPalette.tileOrangeFgDark,
    ),
    navy: TileColors(
      background: AppPalette.tileNavyBgDark,
      icon: AppPalette.tileNavyFgDark,
    ),
    neutral: TileColors(
      background: AppPalette.tileNeutralBgDark,
      icon: AppPalette.tileNeutralFgDark,
    ),
  );
}

/// Semantic tokens of "الهوية البصرية v2". Read with `context.colors`.
///
/// Role meanings are fixed: [ai] (violet) is only for AI features; [reward]
/// (amber) is XP, achievements, the save star and kids' stars; [streak] is
/// only the streak and the daily challenge.
@immutable
final class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.primary,
    required this.onPrimaryStrong,
    required this.success,
    required this.streak,
    required this.reward,
    required this.ai,
    required this.error,
    required this.info,
    required this.speech,
    required this.textPrimary,
    required this.textSecondary,
    required this.background,
    required this.surface,
    required this.soft,
    required this.border,
    required this.edge,
    required this.reader,
    required this.tiles,
    required this.soonBadge,
  });

  /// PRIMARY / PRIMARY_TEXT / PRIMARY_SURFACE — navigation, track progress,
  /// selected option, links (text).
  final ToneColors primary;

  /// PRIMARY_STRONG — button backgrounds and selected words.
  Color get primaryStrong => primary.strong;

  /// On any tone's strong block but reward's.
  final Color onPrimaryStrong;

  final ToneColors success;
  final ToneColors streak;
  final ToneColors reward;
  final ToneColors ai;
  final ToneColors error;

  /// Listening and information: audio buttons, hints, info messages.
  final ToneColors info;

  /// Saying a sentence out loud, to practise it.
  final ToneColors speech;

  /// A frozen day and the freezes kept: the teal of [speech], always with the
  /// snowflake.
  ToneColors get ice => speech;

  /// What is written on the streak's solid orange, where white is too faint.
  Color get onStreakStrong => AppPalette.orangeInk;

  final Color textPrimary;
  final Color textSecondary;
  final Color background;
  final Color surface;

  /// A quiet block inside a page or a card, with no border of its own.
  final Color soft;
  final Color border;

  /// What a card, a key or a disabled button stands on.
  final Color edge;

  final ReaderColors reader;

  /// Category tile colors, from the designs.
  final CategoryTiles tiles;

  /// The «قريبًا» badge on choices that are not available yet. Its own
  /// tokens, so reward amber keeps its meaning elsewhere.
  final BadgeColors soonBadge;

  /// The chosen answer: its border, check and highlighted text.
  Color get selection => primary.text;

  /// Background of the chosen answer: [selection] faintly over [surface].
  Color get selectionSurface =>
      Color.alphaBlend(selection.withValues(alpha: _selectionTint), surface);

  static const _selectionTint = .08;

  static const light = AppSemanticColors(
    primary: ToneColors(
      fill: AppPalette.blue500,
      text: AppPalette.blue700,
      surface: AppPalette.blue100,
      strong: AppPalette.blue600,
      edge: AppPalette.blue700,
    ),
    onPrimaryStrong: AppPalette.white,
    success: ToneColors(
      fill: AppPalette.green500,
      text: AppPalette.green700,
      surface: AppPalette.green100,
      strong: AppPalette.green600,
      edge: AppPalette.green800,
    ),
    streak: ToneColors(
      fill: AppPalette.orange500,
      text: AppPalette.orange700,
      surface: AppPalette.orange100,
      strong: AppPalette.orange600,
      edge: AppPalette.orange800,
    ),
    reward: ToneColors(
      fill: AppPalette.amber500,
      text: AppPalette.amber700,
      surface: AppPalette.amber100,
      strong: AppPalette.amber450,
      edge: AppPalette.amber600,
    ),
    ai: ToneColors(
      fill: AppPalette.violet500,
      text: AppPalette.violet700,
      surface: AppPalette.violet100,
      strong: AppPalette.violet600,
      edge: AppPalette.violet700,
    ),
    error: ToneColors(
      fill: AppPalette.red500,
      text: AppPalette.red700,
      surface: AppPalette.red100,
      strong: AppPalette.red600,
      edge: AppPalette.red800,
    ),
    info: ToneColors(
      fill: AppPalette.blue500,
      text: AppPalette.blue700,
      surface: AppPalette.blue100,
      strong: AppPalette.blue600,
      edge: AppPalette.blue700,
    ),
    speech: ToneColors(
      fill: AppPalette.cyan500,
      text: AppPalette.cyan700,
      surface: AppPalette.cyan100,
      strong: AppPalette.cyan600,
      edge: AppPalette.cyan800,
    ),
    textPrimary: AppPalette.ink800,
    textSecondary: AppPalette.ink500,
    background: AppPalette.white,
    surface: AppPalette.white,
    soft: AppPalette.ink50,
    border: AppPalette.ink100,
    edge: AppPalette.ink200,
    reader: ReaderColors(
      karaokeBackground: AppPalette.blue200,
      sentenceBand: AppPalette.blue50,
      tappableUnderline: AppPalette.blue500,
      selectedWord: AppPalette.blue600,
    ),
    tiles: CategoryTiles.light,
    soonBadge: BadgeColors(
      background: AppPalette.soonBadgeBg,
      text: AppPalette.soonBadgeText,
    ),
  );

  static const dark = AppSemanticColors(
    primary: ToneColors(
      fill: AppPalette.blue400,
      text: AppPalette.blue300,
      surface: AppPalette.blue900,
      strong: AppPalette.blue600Dark,
      edge: AppPalette.blue700,
    ),
    onPrimaryStrong: AppPalette.white,
    success: ToneColors(
      fill: AppPalette.green400,
      text: AppPalette.green300,
      surface: AppPalette.green900,
      strong: AppPalette.green600Dark,
      edge: AppPalette.green800,
    ),
    streak: ToneColors(
      fill: AppPalette.orange400,
      text: AppPalette.orange300,
      surface: AppPalette.orange900,
      strong: AppPalette.orange600,
      edge: AppPalette.orange800,
    ),
    reward: ToneColors(
      fill: AppPalette.amber400,
      text: AppPalette.amber300,
      surface: AppPalette.amber900,
      strong: AppPalette.amber450,
      edge: AppPalette.amber600,
    ),
    ai: ToneColors(
      fill: AppPalette.violet400,
      text: AppPalette.violet300,
      surface: AppPalette.violet900,
      strong: AppPalette.violet600,
      edge: AppPalette.violet700,
    ),
    error: ToneColors(
      fill: AppPalette.red400,
      text: AppPalette.red300,
      surface: AppPalette.red900,
      strong: AppPalette.red600,
      edge: AppPalette.red800,
    ),
    info: ToneColors(
      fill: AppPalette.blue400,
      text: AppPalette.blue300,
      surface: AppPalette.blue900,
      strong: AppPalette.blue600Dark,
      edge: AppPalette.blue700,
    ),
    speech: ToneColors(
      fill: AppPalette.cyan400,
      text: AppPalette.cyan300,
      surface: AppPalette.cyan900,
      strong: AppPalette.cyan600Dark,
      edge: AppPalette.cyan800,
    ),
    textPrimary: AppPalette.night100,
    textSecondary: AppPalette.night300,
    background: AppPalette.night950,
    surface: AppPalette.night800,
    soft: AppPalette.night900,
    border: AppPalette.night600,
    edge: AppPalette.night925,
    reader: ReaderColors(
      karaokeBackground: AppPalette.blue700,
      sentenceBand: AppPalette.blue900,
      tappableUnderline: AppPalette.blue400,
      selectedWord: AppPalette.blue400,
    ),
    tiles: CategoryTiles.dark,
    soonBadge: BadgeColors(
      background: AppPalette.soonBadgeBgDark,
      text: AppPalette.soonBadgeTextDark,
    ),
  );

  @override
  AppSemanticColors copyWith({
    ToneColors? primary,
    Color? onPrimaryStrong,
    ToneColors? success,
    ToneColors? streak,
    ToneColors? reward,
    ToneColors? ai,
    ToneColors? error,
    ToneColors? info,
    ToneColors? speech,
    Color? textPrimary,
    Color? textSecondary,
    Color? background,
    Color? surface,
    Color? soft,
    Color? border,
    Color? edge,
    ReaderColors? reader,
    CategoryTiles? tiles,
    BadgeColors? soonBadge,
  }) => AppSemanticColors(
    primary: primary ?? this.primary,
    onPrimaryStrong: onPrimaryStrong ?? this.onPrimaryStrong,
    success: success ?? this.success,
    streak: streak ?? this.streak,
    reward: reward ?? this.reward,
    ai: ai ?? this.ai,
    error: error ?? this.error,
    info: info ?? this.info,
    speech: speech ?? this.speech,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    background: background ?? this.background,
    surface: surface ?? this.surface,
    soft: soft ?? this.soft,
    border: border ?? this.border,
    edge: edge ?? this.edge,
    reader: reader ?? this.reader,
    tiles: tiles ?? this.tiles,
    soonBadge: soonBadge ?? this.soonBadge,
  );

  @override
  AppSemanticColors lerp(AppSemanticColors? other, double t) {
    if (other == null) return this;
    return AppSemanticColors(
      primary: ToneColors.lerp(primary, other.primary, t),
      onPrimaryStrong: Color.lerp(onPrimaryStrong, other.onPrimaryStrong, t)!,
      success: ToneColors.lerp(success, other.success, t),
      streak: ToneColors.lerp(streak, other.streak, t),
      reward: ToneColors.lerp(reward, other.reward, t),
      ai: ToneColors.lerp(ai, other.ai, t),
      error: ToneColors.lerp(error, other.error, t),
      info: ToneColors.lerp(info, other.info, t),
      speech: ToneColors.lerp(speech, other.speech, t),
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      border: Color.lerp(border, other.border, t)!,
      edge: Color.lerp(edge, other.edge, t)!,
      reader: ReaderColors.lerp(reader, other.reader, t),
      tiles: CategoryTiles.lerp(tiles, other.tiles, t),
      soonBadge: BadgeColors.lerp(soonBadge, other.soonBadge, t),
    );
  }
}
