abstract final class AppSpacing {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const xxxl = 48.0;

  /// Horizontal page padding.
  static const screenGutter = lg;
}

/// The redesign's rounder corners (ADR 33).
abstract final class AppRadius {
  static const sm = 10.0;
  static const md = 14.0;

  /// A button, a key of the answers.
  static const lg = 18.0;

  /// A card; kids mode's default too.
  static const xl = 24.0;

  /// A sheet's top, and a screen's coloured header.
  static const sheet = 30.0;
  static const pill = 999.0;
}

/// Sizes that must not scale with the screen (never use `.w` on them).
abstract final class AppSizes {
  static const minTapTarget = 48.0;
  static const kidsMinTapTarget = 56.0;

  /// How thick a card's or a button's bottom edge is.
  static const cardEdge = 4.0;
  static const keyEdge = 5.0;

  /// A card's or a key's outline.
  static const outline = 2.0;

  static const iconSm = 16.0;
  static const iconMd = 24.0;
  static const iconLg = 32.0;

  /// The widest a screen's column grows, its side paddings included: a
  /// question, a form, a page to read, a sheet. Up to it a window is a
  /// phone's and the column fills it (Material's compact width).
  // ASSUMPTION(design): the designs draw phones only (ADR 28).
  static const contentMaxWidth = 600.0;

  /// The same for a screen of cards to look over: the tabs, a unit, lists.
  static const overviewMaxWidth = 720.0;
}
