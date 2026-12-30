import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/entrance.dart';
import 'package:englizia/core/design_system/motion/entrance_choreography.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/sea_band.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:englizia/features/onboarding/presentation/welcome/widgets/app_name_badge.dart';
import 'package:flutter/material.dart';

/// The welcome's picture: the guide waving from an island, another one with a
/// house behind, under the sun. As tall as [height], whatever the screen.
class WelcomeScene extends StatelessWidget {
  const WelcomeScene({required this.height, super.key});

  final double height;

  /// The scene at its drawn size; a shorter one shrinks what is on it.
  static const _drawnHeight = 540.0;

  /// The islands' grass over the scene's foot.
  static const _near = 74.0;
  static const _far = 158.0;
  static const _nearWidth = 292.0;
  static const _guide = 226.0;

  /// The app's name and the room over it.
  static const _name = 60.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final land = LandPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final top = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    final margin = ContentWidth.marginIn(width);
    final fit = (height / _drawnHeight).clamp(.5, 1.15);
    final column = width - margin * 2;
    // The guide stands a little to the start's side of the middle, clear of
    // the house.
    final middle = margin + column * .42;

    Widget far(Drawing drawing, double size, double end) =>
        PositionedDirectional(
          bottom: _far * fit,
          end: margin + end * fit,
          child: DrawingView(drawing, height: size * fit),
        );

    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _ScenePainter(
                tone: colors.primary,
                sand: land.trail,
                grass: land.hills,
                dark: dark,
                fit: fit,
                near: middle,
                far: margin + 70 * fit,
                fromLeft: Directionality.of(context) == TextDirection.ltr,
              ),
            ),
          ),
          PositionedDirectional(
            // Clear of the name over it.
            top: top + _name + AppSpacing.sm * fit,
            start: margin + 40 * fit,
            child: DrawingView(Drawing.sun, height: 88 * fit),
          ),
          PositionedDirectional(
            top: top + 72 * fit,
            end: margin + 20 * fit,
            child: DrawingView(Drawing.cloud, height: 50 * fit),
          ),
          PositionedDirectional(
            top: top + _name + 104 * fit,
            start: margin + 20 * fit,
            child: DrawingView(Drawing.cloud, height: 36 * fit),
          ),
          far(Drawing.pine, 46, 2),
          far(Drawing.housePeach, 66, 38),
          far(Drawing.tree, 52, 98),
          PositionedDirectional(
            bottom: (_near - 14) * fit,
            start: middle - _guide * fit / 2,
            child: Entrance(
              motion: EntranceMotion.pop,
              delay: HeroEntrance.mascot,
              child: Mascot(size: _guide * fit, waving: true),
            ),
          ),
          for (final (flower, aside) in const [
            (Drawing.flowerCoral, 108.0),
            (Drawing.flowerAmber, -118.0),
          ])
            PositionedDirectional(
              bottom: (_near - 10) * fit,
              start: middle + aside * fit,
              child: DrawingView(flower, height: 26 * fit),
            ),
          PositionedDirectional(
            top: top + 200 * fit,
            end: margin + 26 * fit,
            child: const Entrance(
              motion: EntranceMotion.pop,
              delay: HeroEntrance.title,
              child: _Hello(),
            ),
          ),
          PositionedDirectional(
            top: top + AppSpacing.md,
            start: margin + AppSpacing.lg,
            child: const Entrance(
              motion: EntranceMotion.down,
              delay: HeroEntrance.badge,
              child: AppNameBadge(),
            ),
          ),
        ],
      ),
    );
  }
}

/// The guide's first word of English.
class _Hello extends StatelessWidget {
  const _Hello();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.lg + AppSpacing.xs,
          vertical: AppSpacing.sm,
        ),
        child: Text(
          'welcome_hello'.tr(),
          textDirection: TextDirection.ltr,
          locale: const Locale('en'),
          style: context.texts.title.copyWith(
            color: context.colors.primary.text,
          ),
        ),
      ),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter({
    required this.tone,
    required this.sand,
    required this.grass,
    required this.dark,
    required this.fit,
    required this.near,
    required this.far,
    required this.fromLeft,
  });

  final ToneColors tone;
  final Color sand;

  /// The far island's, then the near one's.
  final (Color, Color) grass;
  final bool dark;
  final double fit;

  /// From the page's start to the near island's middle, and from its end to
  /// the far one's.
  final double near;
  final double far;

  /// The page's start is on the left: English.
  final bool fromLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final low = size.height;
    final (faint, green) = grass;
    double start(double x) => fromLeft ? x : size.width - x;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? [tone.surface, tone.edge]
              : [tone.fill, Color.lerp(tone.fill, tone.surface, .75)!],
        ).createShader(Offset.zero & size),
    );
    paintWave(
      canvas,
      size,
      low - WelcomeScene._far * fit + 4,
      -seaWave,
      Color.lerp(tone.fill, tone.surface, dark ? .55 : .22)!,
    );
    paintIsle(
      canvas,
      center: Offset(start(size.width - far), low - WelcomeScene._far * fit),
      width: 200 * fit,
      sand: sand,
      grass: faint,
    );
    paintWave(
      canvas,
      size,
      low - (WelcomeScene._far - 46) * fit,
      0,
      dark ? Color.lerp(tone.strong, tone.edge, .5)! : tone.fill,
    );
    paintIsle(
      canvas,
      center: Offset(start(near), low - WelcomeScene._near * fit),
      width: math.min(WelcomeScene._nearWidth * fit, size.width),
      sand: sand,
      grass: green,
    );
    // The sheet's shoulders stand in this one.
    paintWave(
      canvas,
      size,
      low - SheetPage.overlap - 10 * fit,
      -seaWave / 2,
      dark ? tone.edge : tone.strong,
    );
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.tone != tone ||
      old.dark != dark ||
      old.fit != fit ||
      old.near != near ||
      old.far != far ||
      old.fromLeft != fromLeft;
}
