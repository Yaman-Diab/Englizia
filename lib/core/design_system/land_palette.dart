import 'package:flutter/material.dart';

/// The ground of one land: its flat, two hills over it, and the brow a land
/// starts with where another ends.
typedef Ground = ({Color flat, Color hill, Color deep, Color brow});

/// The land home's path runs over and the redesign's scenes stand on (ADR
/// 33). Scenery only: no text sits on it but the learner's own, in the page's
/// ink.
@immutable
final class LandPalette {
  const LandPalette._({
    required this.meadow,
    required this.sand,
    required this.lake,
    required this.skyTop,
    required this.skyLow,
    required this.trail,
    required this.dashes,
    required this.rim,
  });

  static LandPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Ground meadow;
  final Ground sand;
  final Ground lake;
  final Color skyTop;
  final Color skyLow;

  /// The path's ribbon, and the dashes along it.
  final Color trail;
  final Color dashes;

  /// Around a stop.
  final Color rim;

  /// Units take the lands in turn, the meadow every other one.
  Ground groundOf(int unit) => switch (unit % 4) {
    1 => lake,
    3 => sand,
    _ => meadow,
  };

  static const light = LandPalette._(
    meadow: (
      flat: Color(0xFFDDF3E2),
      hill: Color(0xFFC7EBD0),
      deep: Color(0xFFB3E1C0),
      brow: Color(0xFFA5D8B4),
    ),
    sand: (
      flat: Color(0xFFF6E9C9),
      hill: Color(0xFFF1E0B6),
      deep: Color(0xFFEAD6A5),
      brow: Color(0xFFE7D3A0),
    ),
    lake: (
      flat: Color(0xFFDDEBFF),
      hill: Color(0xFFCBE0FD),
      deep: Color(0xFFB9D4FA),
      brow: Color(0xFFABC9F4),
    ),
    skyTop: Color(0xFFCFE3FF),
    skyLow: Color(0xFFEAF4FF),
    trail: Color(0xFFFBE9BC),
    dashes: Color(0xFFFFFFFF),
    rim: Color(0xFFFFFFFF),
  );

  static const dark = LandPalette._(
    meadow: (
      flat: Color(0xFF1D3A3C),
      hill: Color(0xFF244A43),
      deep: Color(0xFF2C574C),
      brow: Color(0xFF356556),
    ),
    sand: (
      flat: Color(0xFF39352C),
      hill: Color(0xFF454032),
      deep: Color(0xFF514A38),
      brow: Color(0xFF5F5740),
    ),
    lake: (
      flat: Color(0xFF1D2E4C),
      hill: Color(0xFF243A5F),
      deep: Color(0xFF2B4672),
      brow: Color(0xFF355485),
    ),
    skyTop: Color(0xFF1B2A48),
    skyLow: Color(0xFF223556),
    trail: Color(0xFF5B5236),
    dashes: Color(0x66FFFFFF),
    rim: Color(0xFFE8EEF8),
  );
}
