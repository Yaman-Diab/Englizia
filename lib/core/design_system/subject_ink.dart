import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/color_mix.dart';
import 'package:flutter/material.dart';

/// The colours a celebration is drawn in: one tone and its lighter steps, and
/// the grey it starts from.
@immutable
final class SubjectInk {
  const SubjectInk({
    required this.off,
    required this.offHeart,
    required this.outer,
    required this.middle,
    required this.heart,
    required this.glow,
  });

  factory SubjectInk.of(BuildContext context, ToneColors tone) {
    final scheme = context.scheme;
    const light = Colors.white;
    return SubjectInk(
      off: scheme.outline,
      offHeart: scheme.outlineVariant,
      outer: tone.fill,
      middle: mixOklch(tone.fill, light, .55),
      heart: light,
      glow: tone.fill.withValues(alpha: .32),
    );
  }

  final Color off;
  final Color offHeart;
  final Color outer;
  final Color middle;
  final Color heart;

  /// The light it throws on the ground and the shock when it lands.
  final Color glow;

  @override
  bool operator ==(Object other) =>
      other is SubjectInk &&
      other.off == off &&
      other.offHeart == offHeart &&
      other.outer == outer &&
      other.middle == middle &&
      other.heart == heart;

  @override
  int get hashCode => Object.hash(off, offHeart, outer, middle, heart);
}
