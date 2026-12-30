import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/material.dart';

/// Half a wave of the scenes' seas.
const seaWave = 48.0;

/// The sea from [y] down, its waves moved [shift] to the right.
void paintWave(Canvas canvas, Size size, double y, double shift, Color color) {
  final path = Path()..moveTo(-seaWave * 2 + shift, y);
  for (var x = -seaWave * 2; x < size.width + seaWave * 2; x += seaWave * 2) {
    path
      ..relativeQuadraticBezierTo(seaWave / 2, -12, seaWave, 0)
      ..relativeQuadraticBezierTo(seaWave / 2, 12, seaWave, 0);
  }
  path
    ..lineTo(size.width + seaWave * 4, size.height)
    ..lineTo(-seaWave * 4, size.height)
    ..close();
  canvas.drawPath(path, Paint()..color = color);
}

/// An island seen from its side: the grass on the sand.
void paintIsle(
  Canvas canvas, {
  required Offset center,
  required double width,
  required Color sand,
  required Color grass,
}) => canvas
  ..drawOval(
    Rect.fromCenter(
      center: center + Offset(0, width * .035),
      width: width,
      height: width * .2,
    ),
    Paint()..color = sand,
  )
  ..drawOval(
    Rect.fromCenter(center: center, width: width * .84, height: width * .145),
    Paint()..color = grass,
  );

/// A head's scene: a blue sea under clouds, and a small island the guide
/// stands on.
class SeaBand extends StatefulWidget {
  const SeaBand({
    required this.islandEnd,
    this.height,
    this.farm = false,
    this.deep = false,
    this.guide,
    this.guideSize = 0,
    this.drift = false,
    super.key,
  });

  /// Null fills the room it is given.
  final double? height;

  /// From the page's end to the island's middle.
  final double islandEnd;

  /// Who stands on it, [guideSize] high.
  final Widget? guide;
  final double guideSize;

  /// The waves drift once: the day's first view.
  final bool drift;

  /// A barn and a tree on the island.
  final bool farm;

  /// The app's blue for a sky, dark enough for white words on it.
  final bool deep;

  /// The island's middle on a phone.
  static const island = 96.0;

  /// The island's grass over the band's foot, clear of the sheet's shoulders.
  static const ground = 52.0;

  @override
  State<SeaBand> createState() => _SeaBandState();
}

class _SeaBandState extends State<SeaBand> with SingleTickerProviderStateMixin {
  late final _waves = AnimationController(
    vsync: this,
    duration: AppMotion.meWaves,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.drift &&
        !AppMotion.reduceMotion(context) &&
        !_waves.isAnimating) {
      _waves.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _waves.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final land = LandPalette.of(context);
    final guide = widget.guide;
    const ground = SeaBand.ground;
    // Its place is by the middle; a drawing is placed by its own edge.
    Widget on(Drawing drawing, double height, double aside) =>
        PositionedDirectional(
          bottom: ground,
          end: widget.islandEnd + aside - height * drawing.ratio / 2,
          child: DrawingView(drawing, height: height),
        );
    return ExcludeSemantics(
      child: SizedBox(
        height: widget.height,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _waves,
                builder: (context, _) => CustomPaint(
                  painter: _SeaPainter(
                    tone: colors.primary,
                    cloud: colors.onPrimaryStrong,
                    sand: land.trail,
                    grass: land.hills.$2,
                    dark: Theme.of(context).brightness == Brightness.dark,
                    islandEnd: widget.islandEnd,
                    deep: widget.deep,
                    skyTop: MediaQuery.paddingOf(context).top,
                    drift: AppMotion.meWavesCurve.transform(_waves.value),
                    fromLeft: Directionality.of(context) == TextDirection.rtl,
                  ),
                ),
              ),
            ),
            if (widget.farm) ...[
              on(Drawing.tree, 46, -56),
              on(Drawing.barn, 44, -22),
            ],
            if (guide != null)
              PositionedDirectional(
                bottom: ground - 8,
                end: widget.islandEnd + 14 - widget.guideSize / 2,
                child: guide,
              ),
          ],
        ),
      ),
    );
  }
}

class _SeaPainter extends CustomPainter {
  const _SeaPainter({
    required this.tone,
    required this.cloud,
    required this.sand,
    required this.grass,
    required this.dark,
    required this.islandEnd,
    required this.deep,
    required this.skyTop,
    required this.drift,
    required this.fromLeft,
  });

  final ToneColors tone;
  final Color cloud;
  final Color sand;
  final Color grass;
  final bool dark;
  final double islandEnd;
  final bool deep;

  /// Where the sky starts to be seen, under the status bar.
  final double skyTop;
  final double drift;

  /// The page's end is on the left: Arabic.
  final bool fromLeft;

  void _cloudAt(Canvas canvas, Offset at, double scale, double alpha) {
    final paint = Paint()..color = cloud.withValues(alpha: alpha);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale)
      ..saveLayer(null, paint);
    final white = Paint()..color = cloud;
    canvas
      ..drawCircle(const Offset(-20, 4), 13, white)
      ..drawCircle(const Offset(0, -4), 19, white)
      ..drawCircle(const Offset(21, 4), 14, white)
      ..drawRRect(
        RRect.fromLTRBR(-34, 2, 36, 18, const Radius.circular(8)),
        white,
      )
      ..restore()
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final low = size.height;
    double x(double end) => fromLeft ? end : size.width - end;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: deep
              ? [
                  tone.strong,
                  Color.lerp(tone.strong, tone.fill, dark ? .2 : .55)!,
                ]
              : dark
              ? [tone.surface, tone.edge]
              // Pale enough for the guide, blue too, to stand out.
              : [
                  Color.lerp(tone.fill, cloud, .3)!,
                  Color.lerp(tone.fill, cloud, .62)!,
                ],
        ).createShader(Offset.zero & size),
    );
    final air = dark ? .3 : 1.0;
    if (deep) {
      // Up over the guide, clear of the words at the start.
      final y = skyTop + 26;
      _cloudAt(canvas, Offset(x(islandEnd + 96), y), .72, .85 * air);
      _cloudAt(canvas, Offset(x(islandEnd - 34), y + 10), .5, .7 * air);
    } else {
      _cloudAt(canvas, Offset(x(islandEnd + 124), low - 146), .8, .85 * air);
      _cloudAt(canvas, Offset(x(islandEnd + 214), low - 116), .6, .7 * air);
      if (size.width > 600) {
        _cloudAt(canvas, Offset(x(islandEnd + 420), low - 150), .9, .8 * air);
      }
    }
    final shift = seaWave * 2 * drift;
    paintWave(
      canvas,
      size,
      low - 66,
      shift - seaWave,
      deep
          ? Color.lerp(tone.strong, tone.edge, dark ? .3 : .45)!
          : Color.lerp(tone.fill, tone.strong, dark ? 1 : .5)!,
    );
    final middle = x(islandEnd);
    paintIsle(
      canvas,
      center: Offset(middle, low - SeaBand.ground + 1),
      width: 172,
      sand: sand,
      grass: grass,
    );
    paintWave(
      canvas,
      size,
      low - 34,
      -shift,
      deep
          ? tone.edge
          : dark
          ? Color.lerp(tone.strong, tone.edge, .5)!
          : tone.strong,
    );
  }

  @override
  bool shouldRepaint(_SeaPainter old) =>
      old.drift != drift ||
      old.tone != tone ||
      old.deep != deep ||
      old.skyTop != skyTop ||
      old.dark != dark ||
      old.sand != sand ||
      old.islandEnd != islandEnd ||
      old.fromLeft != fromLeft;
}
