import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/illustrations/drawing.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/mascot/mascot.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/widgets/content_width.dart';
import 'package:englizia/core/design_system/widgets/sheet_page.dart';
import 'package:englizia/features/practice/domain/services/review_schedule.dart';
import 'package:flutter/material.dart';

/// The head of «تدرّب»: the learner's words as a garden under the sky, a plant
/// for each of the five boxes. With no words yet ([counts] null) the guide
/// stands on the grass, looking at a star.
class WordGarden extends StatelessWidget {
  const WordGarden({required this.counts, super.key});

  final List<int>? counts;

  static const _guide = 128.0;
  static const _star = 40.0;
  static const _sun = 52.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final land = LandPalette.of(context);
    final counts = this.counts;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final top = MediaQuery.paddingOf(context).top;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(
          painter: _SkyPainter(land),
          child: Stack(
            children: [
              PositionedDirectional(
                end: AppSpacing.xl,
                top: top + AppSpacing.xs,
                child: dark
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: land.rim,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: _sun * .7),
                      )
                    : const DrawingView(Drawing.sun, height: _sun),
              ),
              for (final (end, down, height) in const [
                (108.0, 88.0, 34.0),
                (16.0, 112.0, 24.0),
              ])
                PositionedDirectional(
                  end: end,
                  top: top + down,
                  child: Opacity(
                    opacity: dark ? .12 : .9,
                    child: DrawingView(Drawing.cloud, height: height),
                  ),
                ),
              ContentWidth.overview(
                child: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.xl - AppSpacing.xs,
                    top + AppSpacing.lg,
                    AppSpacing.xl - AppSpacing.xs,
                    StrengthChart.plant,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'practice_title'.tr(),
                          style: texts.display.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        'practice_subtitle'.tr(),
                        style: texts.body.copyWith(color: colors.textPrimary),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (counts != null)
                        Text(
                          'practice_strength'.tr(),
                          style: texts.captionStrong.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (counts != null)
          StrengthChart(counts: counts)
        else
          ColoredBox(
            color: land.hills.$2,
            child: SizedBox(
              height: SheetPage.overlap + AppSpacing.md,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  PositionedDirectional(
                    start: 0,
                    end: 0,
                    top: AppSpacing.sm - _guide,
                    child: Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Mascot(
                            expression: MascotExpression.curious,
                            size: _guide,
                            animate: false,
                          ),
                          PositionedDirectional(
                            end: -AppSpacing.lg,
                            top: AppSpacing.lg,
                            child: Container(
                              width: _star,
                              height: _star,
                              decoration: BoxDecoration(
                                color: colors.reward.surface,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.star_rounded,
                                color: colors.reward.fill,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The five boxes as plants in one bed, from a day's wait to a month's: the
/// further right, the firmer (S §10.1). A box with no words waits, faint.
class StrengthChart extends StatelessWidget {
  const StrengthChart({required this.counts, super.key});

  final List<int> counts;

  static const plant = 134.0;

  /// How deep a plant stands in the soil.
  static const _root = 12.0;
  static const _count = 34.0;
  static const _faint = .4;
  static const _young = .8;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final soil = LandPalette.of(context).soil;
    final appDirection = Directionality.of(context);
    final labels = [
      'practice_box_day'.tr(),
      'practice_box_days'.tr(),
      for (final days in boxDays.skip(2)) '$days',
    ];
    final duration = AppMotion.resolve(context, AppMotion.slow);
    return Semantics(
      label: 'practice_strength_said'.tr(
        namedArgs: {
          for (final (i, name) in const ['a', 'b', 'c', 'd', 'e'].indexed)
            name: '${counts[i]}',
        },
      ),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: soil.flat,
          border: Border(top: BorderSide(color: soil.lip, width: 8)),
        ),
        child: ContentWidth.overview(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
              SheetPage.overlap + AppSpacing.md,
            ),
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                for (final (i, count) in counts.indexed)
                  Expanded(
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: [
                        PositionedDirectional(
                          top: _root - plant - AppSpacing.lg,
                          start: -AppSpacing.md,
                          end: -AppSpacing.md,
                          height: plant,
                          child: AnimatedOpacity(
                            duration: duration,
                            opacity: count == 0 ? _faint : 1,
                            child: AnimatedScale(
                              duration: duration,
                              curve: AppMotion.smoothOut,
                              alignment: Alignment.bottomCenter,
                              scale: count == 0 ? _young : 1,
                              child: DrawingView(
                                Drawing.plants[i],
                                alignment: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ),
                        Column(
                          children: [
                            Container(
                              constraints: const BoxConstraints(
                                minWidth: _count,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                              ),
                              decoration: BoxDecoration(
                                color: soil.sign,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                              child: Text(
                                '$count',
                                textAlign: TextAlign.center,
                                style: texts.bodyStrong.copyWith(
                                  color: soil.signInk,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                labels[i],
                                textDirection: appDirection,
                                style: texts.captionStrong.copyWith(
                                  color: soil.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The sky, and two hills across the window's width.
class _SkyPainter extends CustomPainter {
  const _SkyPainter(this.land);

  final LandPalette land;

  /// Where the hills start, up from the bed.
  static const _far = 58.0;
  static const _near = 18.0;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(:width, :height) = size;
    final (far, near) = land.hills;
    canvas
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [land.skyTop, land.skyLow],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        Path()
          ..moveTo(0, height - _far)
          ..quadraticBezierTo(
            width * .28,
            height - _far - 44,
            width * .56,
            height - _far - 12,
          )
          ..quadraticBezierTo(
            width * .78,
            height - _far + 14,
            width,
            height - _far - 24,
          )
          ..lineTo(width, height)
          ..lineTo(0, height)
          ..close(),
        Paint()..color = far,
      )
      ..drawPath(
        Path()
          ..moveTo(0, height - _near)
          ..quadraticBezierTo(
            width * .46,
            height - _near - 28,
            width,
            height - _near,
          )
          ..lineTo(width, height)
          ..lineTo(0, height)
          ..close(),
        Paint()..color = near,
      );
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.land != land;
}
