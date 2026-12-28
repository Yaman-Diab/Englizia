import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/color_mix.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/stone.dart';
import 'package:flutter/widgets.dart';

/// A block of the path: what fills it, what is drawn on it, and the darker
/// edge it stands on.
typedef PathTone = ({Color fill, Color ink, Color edge});

/// The path's colours, from the theme's own.
abstract final class PathTones {
  static const _mutedShare = .2;
  static const _mutedInk = .75;

  /// What isn't open yet.
  static PathTone muted(BuildContext context) {
    final colors = context.colors;
    final fill = mixOklab(colors.textSecondary, colors.surface, _mutedShare);
    return (
      fill: fill,
      ink: mixOklab(colors.textSecondary, fill, _mutedInk),
      edge: mixOklab(colors.textSecondary, fill, _mutedShare),
    );
  }

  /// The unit being learned, its name in the strong blue.
  static PathTone unit(BuildContext context) {
    final colors = context.colors;
    return (
      fill: colors.primaryStrong,
      ink: colors.onPrimaryStrong,
      edge: stoneLip(context, colors.primaryStrong),
    );
  }

  /// The lesson to do now.
  static PathTone now(BuildContext context) {
    final colors = context.colors;
    return (
      fill: colors.primary.fill,
      ink: colors.surface,
      edge: stoneLip(context, colors.primary.fill),
    );
  }

  static PathTone done(BuildContext context) {
    final colors = context.colors;
    return (
      fill: colors.success.fill,
      ink: colors.surface,
      edge: stoneLip(context, colors.success.fill),
    );
  }

  /// Open but not the one to do now (a track in no order).
  static PathTone open(BuildContext context) {
    final colors = context.colors;
    return (
      fill: colors.primary.surface,
      ink: colors.primary.text,
      edge: mixOklab(colors.primary.fill, colors.primary.surface, .3),
    );
  }

  /// The line behind the learner.
  static Color trail(BuildContext context) =>
      context.colors.success.fill.withValues(alpha: .38);
}
