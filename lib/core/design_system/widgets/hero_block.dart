import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:flutter/material.dart';

/// The redesign's coloured blocks: from the tone's strong to a little darker,
/// so what is written on it in white is as readable at its lightest.
LinearGradient heroGradient(ToneColors tone) => LinearGradient(
  // The light is from the upper left in both languages.
  begin: const Alignment(-1, -1),
  end: const Alignment(1, 1),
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
        padding: const EdgeInsetsDirectional.only(bottom: edge),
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

/// A coloured ground up behind the status bar with a pale hill low on it: the
/// head of a [SheetPage] or over [SheetShoulders].
class HeroGround extends StatelessWidget {
  const HeroGround({required this.tone, required this.child, super.key});

  final ToneColors tone;
  final Widget child;

  @override
  Widget build(BuildContext context) => StatusBarInk(
    onDark: true,
    child: DecoratedBox(
      decoration: BoxDecoration(gradient: heroGradient(tone)),
      child: HeroHill(child: SafeArea(bottom: false, child: child)),
    ),
  );
}

/// A pale hill low on a coloured block, behind [child].
class HeroHill extends StatelessWidget {
  const HeroHill({required this.child, super.key});

  final Widget child;

  static const _hill = .14;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HillPainter(
      context.colors.onPrimaryStrong.withValues(alpha: _hill),
    ),
    child: child,
  );
}

class _HillPainter extends CustomPainter {
  const _HillPainter(this.color);

  final Color color;

  static const _high = 82.0;

  @override
  void paint(Canvas canvas, Size size) {
    final low = size.height;
    final w = size.width;
    canvas.drawPath(
      Path()
        ..moveTo(0, low - _high * .8)
        ..cubicTo(
          w * .3,
          low - _high * 1.5,
          w * .6,
          low - _high * .3,
          w,
          low - _high,
        )
        ..lineTo(w, low)
        ..lineTo(0, low)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_HillPainter old) => old.color != color;
}

/// A round button on a coloured block: see-through white, or on the page's own
/// surface with [solid].
class HeroRoundButton extends StatelessWidget {
  HeroRoundButton({
    required IconData icon,
    required this.label,
    required this.onPressed,
    this.solid = false,
    super.key,
  }) : child = Icon(icon);

  /// With something else than an icon on it.
  const HeroRoundButton.child({
    required this.child,
    required this.label,
    required this.onPressed,
    this.solid = false,
    super.key,
  });

  final Widget child;
  final String label;

  /// Null while it can't be pressed.
  final VoidCallback? onPressed;
  final bool solid;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    style: IconButton.styleFrom(
      fixedSize: const Size.square(AppSizes.minTapTarget),
      backgroundColor: solid
          ? context.colors.surface
          : context.colors.onPrimaryStrong.withValues(alpha: HeroPill._glass),
      foregroundColor: solid
          ? context.colors.textPrimary
          : context.colors.onPrimaryStrong,
      disabledBackgroundColor: solid ? context.colors.surface : null,
    ),
    icon: child,
  );
}

/// The first line of a coloured head: the way back, the screen's name and what
/// can be done with it.
class HeroBar extends StatelessWidget {
  const HeroBar({
    required this.title,
    required this.onBack,
    this.actions = const [],
    super.key,
  });

  final String title;

  /// Null on a tab, which has nothing to go back to.
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (onBack case final onBack?) ...[
        HeroRoundButton(
          icon: Icons.arrow_back_rounded,
          label: 'common_back'.tr(),
          onPressed: onBack,
        ),
        const SizedBox(width: AppSpacing.md),
      ],
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.texts.display.copyWith(
              color: context.colors.onPrimaryStrong,
            ),
          ),
        ),
      ),
      for (final action in actions) ...[
        const SizedBox(width: AppSpacing.sm),
        action,
      ],
    ],
  );
}
