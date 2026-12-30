import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:flutter/material.dart';

/// The app's card: rounded, with a thick outline, and on a bottom edge when it
/// can be pressed (or [raised] asks for one). A [color] or a [gradient] makes
/// it a coloured block with no outline; [edge] is then its edge's colour.
class RaisedCard extends StatelessWidget {
  const RaisedCard({
    required this.child,
    this.onTap,
    this.color,
    this.gradient,
    this.edge,
    this.border,
    this.raised,
    this.radius = AppRadius.xl,
    this.padding = const EdgeInsetsDirectional.all(AppSpacing.lg),
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final Color? edge;

  /// The outline's colour; a coloured block has none unless one is given.
  final Color? border;
  final bool? raised;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final plain = color == null && gradient == null;
    final outline = border ?? (plain ? colors.border : null);
    final corners = BorderRadius.circular(radius);
    final card = Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          color: gradient == null ? color ?? colors.surface : null,
          gradient: gradient,
          borderRadius: corners,
          border: outline == null
              ? null
              : Border.all(color: outline, width: AppSizes.outline),
        ),
        // Without a press it is only a ground: a screen reader goes through
        // what is on it.
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                borderRadius: corners,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
    if (!(raised ?? onTap != null)) return card;
    return PressDown(
      edge: edge ?? colors.edge,
      radius: radius,
      thickness: AppSizes.cardEdge,
      enabled: onTap != null,
      child: card,
    );
  }
}
