import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/material.dart';

/// What can be done with a sentence, on it or beside it: hear it, see it in
/// Arabic, compare with it.
class ToolPill extends StatelessWidget {
  const ToolPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.semantics,
    this.strong = false,
    this.selected = false,
    this.onSky = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? semantics;

  /// The first of them: white on blue.
  final bool strong;
  final bool selected;

  /// White, where it stands on the sky and not on a card.
  final bool onSky;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = strong ? colors.onPrimaryStrong : colors.primary.text;
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      selected: selected,
      label: semantics ?? label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.resolve(context, AppMotion.quick),
          constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.lg,
          ),
          decoration: BoxDecoration(
            color: strong
                ? colors.primary.strong
                : onSky
                ? colors.surface
                : colors.primary.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              width: AppSizes.outline,
              color: selected
                  ? colors.primary.fill
                  : colors.primary.fill.withValues(alpha: 0),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: AppSizes.iconSm + AppSpacing.xxs, color: ink),
              const SizedBox(width: AppSpacing.sm),
              Text(
                label,
                style: context.texts.captionStrong.copyWith(color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
