import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:flutter/material.dart';

/// The redesign's coloured blocks: from the tone's strong to a little darker,
/// so what is written on it in white is as readable at its lightest.
LinearGradient heroGradient(ToneColors tone) => LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [tone.strong, Color.lerp(tone.strong, tone.edge, .4)!],
);

/// A screen's coloured head: as wide as the window, up behind the status bar,
/// its bottom corners round, standing on a thick edge.
class HeroHead extends StatelessWidget {
  const HeroHead({
    required this.tone,
    required this.child,
    this.safeTop = true,
    super.key,
  });

  final ToneColors tone;
  final Widget child;
  final bool safeTop;

  static const edge = 6.0;

  @override
  Widget build(BuildContext context) => StatusBarInk(
    onDark: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: tone.edge,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppRadius.sheet),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: edge),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: heroGradient(tone),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(AppRadius.sheet),
            ),
          ),
          child: SafeArea(bottom: false, top: safeTop, child: child),
        ),
      ),
    ),
  );
}

/// Something small standing on a coloured block: see-through white, or solid
/// white with [solid].
class HeroPill extends StatelessWidget {
  const HeroPill({
    required this.child,
    this.solid = false,
    this.height = 38,
    this.padding = const EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.md,
    ),
    super.key,
  });

  final Widget child;
  final bool solid;
  final double height;
  final EdgeInsetsGeometry padding;

  static const _glass = .2;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: height, minWidth: height),
    padding: padding,
    decoration: BoxDecoration(
      color: context.colors.onPrimaryStrong.withValues(
        alpha: solid ? 1 : _glass,
      ),
      borderRadius: BorderRadius.circular(height / 2),
    ),
    child: child,
  );
}

/// A square button on a coloured block.
class HeroIconBox extends StatelessWidget {
  const HeroIconBox({required this.child, super.key});

  final Widget child;

  static const size = 48.0;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: context.colors.onPrimaryStrong.withValues(alpha: HeroPill._glass),
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: child,
  );
}
