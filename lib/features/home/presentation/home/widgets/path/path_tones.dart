import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/color_mix.dart';
import 'package:flutter/widgets.dart';

/// A stop of the path: what fills it, what is drawn on it, and the darker
/// edge it stands on.
typedef PathTone = ({Color fill, Color ink, Color edge});

/// The path's colours, from the theme's own.
abstract final class PathTones {
  static const _mutedShare = .12;
  static const _mutedEdge = .3;

  /// What isn't open yet.
  static PathTone muted(BuildContext context) {
    final colors = context.colors;
    return (
      fill: mixOklab(colors.textSecondary, colors.surface, _mutedShare),
      ink: colors.textSecondary,
      edge: mixOklab(colors.textSecondary, colors.surface, _mutedEdge),
    );
  }

  static PathTone _strong(BuildContext context, ToneColors tone) =>
      (fill: tone.strong, ink: context.colors.onPrimaryStrong, edge: tone.edge);

  /// The lesson to do now.
  static PathTone now(BuildContext context) =>
      _strong(context, context.colors.primary);

  static PathTone done(BuildContext context) {
    final success = context.colors.success;
    return (
      fill: success.fill,
      ink: context.colors.onPrimaryStrong,
      edge: success.strong,
    );
  }

  /// Open but not the one to do now (a track in no order).
  static PathTone open(BuildContext context) {
    final colors = context.colors;
    return (
      fill: colors.primary.surface,
      ink: colors.primary.text,
      edge: mixOklab(colors.primary.fill, colors.primary.surface, .4),
    );
  }
}
