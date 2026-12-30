import 'package:englizia/core/design_system/app_palette.dart';
import 'package:flutter/material.dart';

/// The ground: its flat, and the two hills that take turns over it.
typedef Ground = ({Color flat, Color hill, Color deep});

/// A garden's bed: its earth and the lip along it, what is written on it, and
/// a plant's sign.
typedef Soil = ({Color flat, Color lip, Color ink, Color sign, Color signInk});

/// The land home's path runs over and the redesign's scenes stand on (ADR
/// 33). Scenery only: no text sits on it but the learner's own, in the page's
/// ink.
@immutable
final class LandPalette {
  const LandPalette._({
    required this.meadow,
    required this.skyTop,
    required this.skyLow,
    required this.trail,
    required this.dashes,
    required this.rim,
    required this.hills,
    required this.soil,
  });

  /// The flag where the learner stands on a map.
  static const flag = AppPalette.orange400;

  static LandPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Ground meadow;
  final Color skyTop;
  final Color skyLow;

  /// The path's ribbon, and the dashes along it.
  final Color trail;
  final Color dashes;

  /// Around a stop.
  final Color rim;

  /// The two hills under a scene's sky, the far one first.
  final (Color, Color) hills;
  final Soil soil;

  static const light = LandPalette._(
    meadow: (
      flat: Color(0xFFDDF3E2),
      hill: Color(0xFFC7EBD0),
      deep: Color(0xFFB3E1C0),
    ),
    skyTop: Color(0xFFCFE3FF),
    skyLow: Color(0xFFEAF4FF),
    trail: Color(0xFFFBE9BC),
    dashes: Color(0xFFFFFFFF),
    rim: Color(0xFFFFFFFF),
    hills: (Color(0xFFA7DFBB), Color(0xFF88CEA4)),
    soil: (
      flat: Color(0xFFD9A873),
      lip: Color(0xFFE8C08F),
      ink: Color(0xFF4A2F14),
      sign: Color(0xFFFFFFFF),
      signInk: Color(0xFF1F2D4D),
    ),
  );

  static const dark = LandPalette._(
    meadow: (
      flat: Color(0xFF1D3A3C),
      hill: Color(0xFF244A43),
      deep: Color(0xFF2C574C),
    ),
    skyTop: Color(0xFF1B2A48),
    skyLow: Color(0xFF223556),
    trail: Color(0xFF5B5236),
    dashes: Color(0x66FFFFFF),
    rim: Color(0xFFE8EEF8),
    hills: (Color(0xFF2B5549), Color(0xFF34654F)),
    soil: (
      flat: Color(0xFF5A4430),
      lip: Color(0xFF6B5239),
      ink: Color(0xFFF3E3D0),
      sign: Color(0xFFFFFFFF),
      signInk: Color(0xFF1F2D4D),
    ),
  );
}
