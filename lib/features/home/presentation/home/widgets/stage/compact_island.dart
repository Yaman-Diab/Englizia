import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/kids/kid_parts.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/press_scale.dart';
import 'package:englizia/core/design_system/motion/shake.dart';
import 'package:englizia/core/design_system/sea_palette.dart';
import 'package:englizia/core/l10n/content_text.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/presentation/home/geometry/map_layout.dart';
import 'package:englizia/features/home/presentation/home/paint/fog_layer.dart';
import 'package:englizia/features/home/presentation/home/paint/island_art.dart';
import 'package:englizia/features/home/presentation/home/widgets/home_texts.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/island_banner.dart';
import 'package:englizia/features/lessons/domain/entities/unit_plan.dart';
import 'package:flutter/material.dart';

/// A done, open or locked island as one button (design "Home Archipelago"): its
/// drawing, the unit's cover in the medallion, clouds and a lock while locked,
/// and under it the unit's name with «أعد», its pages, or when it opens. 176 ×
/// 178, the drawing in its top 112.
class CompactIsland extends StatelessWidget {
  const CompactIsland({
    required this.unit,
    required this.slot,
    required this.tone,
    required this.kids,
    required this.onPressed,
    this.shake = 0,
    this.clear = 0,
    this.lockOpen = 0,
    this.flagWave = false,
    this.fogRunning = false,
    this.labels = true,
    super.key,
  });

  final HomeUnit unit;
  final IslandSlot slot;
  final SeaTone tone;
  final bool kids;
  final VoidCallback onPressed;

  /// M9's shake, 0 to 1 of [AppMotion.homeShake]; 0 at rest.
  final double shake;

  /// M6: how far the clouds have parted, 0 to 1.
  final double clear;

  /// M6: how far the lock has opened, 0 to 1, on its own beat.
  final double lockOpen;

  /// The done flag's pennant waves; the clouds drift (the loop budget's).
  final bool flagWave;
  final bool fogRunning;

  /// Its labels under the drawing; false where the map draws them over every
  /// island instead ([CompactIslandLabels]).
  final bool labels;

  /// The whole button, and the drawing's box in its top.
  static const size = Size(176, 178);
  static const art = MapLayout.compactSize;

  /// The labels' top, under the drawing.
  static const labelsTop = 114.0;

  /// The medallion's centre in the drawing, and its cover's radius.
  static const medal = Offset(88, 42);
  // ASSUMPTION(design): the design's 22 under the clouds and the lock; bigger
  // here and over them, so a unit's picture shows before it opens.
  static const coverRadius = 26.0;

  /// The lock's badge, on the medallion's lower edge.
  static const lockSize = 26.0;
  static const lockAt = Offset(108, 60);

  /// M6: the lock lifts and turns away as it opens.
  static const lockLift = 6.0;
  static const lockTurn = -12.0;

  /// A locked cover, a little faded.
  static const _lockedSaturation = .6;
  static const _lockedOpacity = .9;

  static const _medalRing = coverRadius + 3;

  bool get _locked => unit.status == UnitLessonStatus.locked;
  bool get _open => unit.status == UnitLessonStatus.open;
  bool get _done => unit.status == UnitLessonStatus.done;

  /// The unit before this one, which opens it.
  int get _before => _beforeOf(unit);

  static int _beforeOf(HomeUnit unit) =>
      unit.lockedBy?.number ?? math.max(1, unit.number - 1);

  /// The design's shake: offsets in equal legs, in the right-to-left layout's
  /// physical space.
  static double shakeOffset(double t) => t <= 0 || t >= 1
      ? 0
      : Shake.offsetAt(
          AppMotion.homeIslandShakeOffsets,
          t,
          curve: AppMotion.inOut,
        );

  /// [shakeOffset] as drawn, the right-to-left layout's offset mirrored.
  static Offset shakeOf(BuildContext context, double shake) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Offset(shakeOffset(shake) * (rtl ? 1 : -1), 0);
  }

  String _label() {
    final number = '${unit.number}';
    if (_done) {
      return kids
          ? 'home_isle_done_kid_semantics'.tr(
              namedArgs: {
                'number': number,
                'name': contentText(unit.title),
                'stars': starsOfFive(unit.starHalves ?? 0),
              },
            )
          : 'home_isle_done_semantics'.tr(
              namedArgs: {'number': number, 'name': contentText(unit.title)},
            );
    }
    final pages = unit.bookPages;
    if (_open && pages != null) {
      return 'home_isle_open_semantics'.tr(
        namedArgs: {
          'number': number,
          'name': contentText(unit.title),
          'from': '${pages.from}',
          'to': '${pages.to}',
        },
      );
    }
    return 'home_isle_locked_semantics'.tr(
      namedArgs: {
        'number': number,
        'name': contentText(unit.title),
        'before': '$_before',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final lockOpacity = _open ? 0.0 : 1 - lockOpen;
    return Transform.translate(
      offset: shakeOf(context, shake),
      child: Semantics(
        button: true,
        label: _label(),
        child: PressScale(
          scale: AppMotion.scaleSmall,
          child: GestureDetector(
            onTap: onPressed,
            behavior: HitTestBehavior.opaque,
            child: ExcludeSemantics(
              child: SizedBox.fromSize(
                size: size,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    PositionedDirectional(
                      start: 0,
                      top: 0,
                      width: art.width,
                      height: art.height,
                      child: IslandArt.compact(
                        status: unit.status,
                        tone: tone,
                        unitIndex: slot.index,
                        flagWave: flagWave,
                      ),
                    ),
                    if (_locked)
                      PositionedDirectional(
                        start: 0,
                        top: 0,
                        width: art.width,
                        height: art.height,
                        child: FogLayer(clear: clear, running: fogRunning),
                      ),
                    PositionedDirectional(
                      start: medal.dx - _medalRing,
                      top: medal.dy - _medalRing,
                      width: _medalRing * 2,
                      height: _medalRing * 2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.colors.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: UnitMedal(
                            url: unit.coverUrl,
                            size: coverRadius * 2,
                            saturation: _locked ? _lockedSaturation : 1,
                            opacity: _locked ? _lockedOpacity : 1,
                          ),
                        ),
                      ),
                    ),
                    if (!_done && lockOpacity > 0)
                      PositionedDirectional(
                        start: lockAt.dx - lockSize / 2,
                        top: lockAt.dy - lockSize / 2,
                        width: lockSize,
                        height: lockSize,
                        child: _LockBadge(
                          opening: lockOpen,
                          opacity: lockOpacity,
                        ),
                      ),
                    if (labels)
                      PositionedDirectional(
                        start: 0,
                        end: 0,
                        top: labelsTop,
                        child: _Labels(unit: unit, kids: kids, before: _before),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A compact island's labels alone, in its box and shaking with it. The map
/// draws them after every island's drawing: where the columns overlap (320
/// wide) the next island's drawing and clouds reach over the labels of the
/// one before, and the design draws the labels over all the islands.
/// Decorative: the island's button says them.
class CompactIslandLabels extends StatelessWidget {
  const CompactIslandLabels({
    required this.unit,
    required this.kids,
    this.shake = 0,
    super.key,
  });

  final HomeUnit unit;
  final bool kids;

  /// The island's shake ([CompactIsland.shake]).
  final double shake;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Transform.translate(
        offset: CompactIsland.shakeOf(context, shake),
        child: SizedBox.fromSize(
          size: CompactIsland.size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              PositionedDirectional(
                start: 0,
                end: 0,
                top: CompactIsland.labelsTop,
                child: _Labels(
                  unit: unit,
                  kids: kids,
                  before: CompactIsland._beforeOf(unit),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _LockBadge extends StatelessWidget {
  const _LockBadge({required this.opening, required this.opacity});

  final double opening;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, -CompactIsland.lockLift * opening),
        child: Transform.rotate(
          angle: CompactIsland.lockTurn * opening * math.pi / 180,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              shape: BoxShape.circle,
              border: Border.all(
                color: context.colors.border,
                width: AppSizes.outline,
              ),
            ),
            child: Center(
              child: AppIconView(
                AppIcon.lock,
                color: colors.textSecondary,
                size: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Under the drawing: the name, then «أعد», the pages, or when it opens;
/// kids, the English name and the stars.
class _Labels extends StatelessWidget {
  const _Labels({required this.unit, required this.kids, required this.before});

  final HomeUnit unit;
  final bool kids;
  final int before;

  static const _gap = 4.0;
  static const _star = 14.0;
  static const _starGap = 2.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final done = unit.status == UnitLessonStatus.done;
    final pages = unit.bookPages;
    final sub = texts
        .sized(texts.caption, size: 12, line: 16, running: false)
        .copyWith(color: colors.textSecondary);
    final english = unit.titleEn;
    final number = 'home_unit_number'.tr(args: ['${unit.number}']);
    final lines = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          contentText(unit.title),
          style: texts
              .sized(texts.captionStrong, size: 13, line: 18, running: false)
              .copyWith(color: colors.textPrimary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
        if (kids && english != null) ...[
          const SizedBox(height: _gap),
          Text(
            english,
            style: texts
                .sized(texts.kidsCard, size: 15, line: 20, running: false)
                .copyWith(color: colors.textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
          ),
        ],
        if (kids && done) ...[
          const SizedBox(height: _gap),
          KidStarRow(halves: unit.starHalves ?? 0, size: _star, gap: _starGap),
        ],
        if (!kids && done) ...[
          const SizedBox(height: _gap),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(number, style: sub),
              const SizedBox(width: AppSpacing.sm),
              const _RedoChip(),
            ],
          ),
        ],
        if (!kids && !done)
          // Whole, a little smaller where the number runs long.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'home_isle_line'.tr(
                namedArgs: {
                  'unit': number,
                  'line': unit.status == UnitLessonStatus.open && pages != null
                      ? 'home_pages'.tr(
                          namedArgs: {
                            'from': '${pages.from}',
                            'to': '${pages.to}',
                          },
                        )
                      : 'home_opens_after_unit'.tr(args: ['$before']),
                },
              ),
              style: sub,
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
    // ASSUMPTION(design): the design has the words straight on the sea; on a
    // plate they read over its waves and a neighbour's shore.
    return Center(
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm + AppSpacing.xxs,
          vertical: AppSpacing.xs + 1,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: context.colors.border,
            width: AppSizes.outline,
          ),
        ),
        child: lines,
      ),
    );
  }
}

/// «أعد», a chip: the whole island is the button.
class _RedoChip extends StatelessWidget {
  const _RedoChip();

  static const _height = 26.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: _height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(_height / 2),
        border: Border.all(
          color: context.colors.border,
          width: AppSizes.outline,
        ),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          'unit_redo'.tr(),
          style: context.texts
              .sized(
                context.texts.captionStrong,
                size: 12,
                line: 12,
                running: false,
              )
              .copyWith(color: colors.primary.text),
        ),
      ),
    );
  }
}
