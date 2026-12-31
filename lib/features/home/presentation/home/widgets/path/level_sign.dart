import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/land_palette.dart';
import 'package:englizia/core/design_system/widgets/hero_block.dart';
import 'package:englizia/core/design_system/widgets/raised_card.dart';
import 'package:englizia/features/home/domain/entities/home.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:englizia/features/home/presentation/home/widgets/home_texts.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/trail_painter.dart';
import 'package:flutter/material.dart';

/// A straight piece of the path, down the middle of the land.
class StraightTrail extends StatelessWidget {
  const StraightTrail({required this.reached, super.key});

  /// The learner has been over it.
  final bool reached;

  @override
  Widget build(BuildContext context) {
    final land = LandPalette.of(context);
    return LayoutBuilder(
      builder: (context, box) => CustomPaint(
        size: box.biggest,
        painter: TrailPainter(
          geometry: UnitPathGeometry.compute(
            width: box.maxWidth,
            stops: 0,
            current: null,
          ),
          drawn: const [],
          trail: land.trail,
          dashes: land.dashes,
          direction: Directionality.of(context),
          reached: reached,
        ),
      ),
    );
  }
}

/// Where a level stands on its track's path.
enum LevelPlace {
  /// Behind the learner, every unit of it done.
  done,

  /// Behind them, with something in it they haven't done.
  open,
  here,

  /// Not reached: it says what opens it.
  locked,
}

/// Where a level begins on the track's path (ADR 36): its name on a block in
/// the colour of where it stands, green behind the learner and blue where they
/// are; a level not reached is a grey sign with a lock.
// ASSUMPTION(design): in no picture; after the units' signs.
class LevelSign extends StatelessWidget {
  const LevelSign({
    required this.level,
    required this.place,
    this.after,
    this.first = false,
    this.last = false,
    super.key,
  });

  final HomeLevelRef level;
  final LevelPlace place;

  /// Locked: the level whose units open it.
  final String? after;

  /// The path starts at it, or ends.
  final bool first;
  final bool last;

  static const _around = 28.0;
  static const _widest = 340.0;
  static const _mark = 44.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final texts = context.texts;
    final locked = place == LevelPlace.locked;
    final tone = switch (place) {
      LevelPlace.done || LevelPlace.open => colors.success,
      LevelPlace.here => colors.primary,
      LevelPlace.locked => null,
    };
    final ink = locked ? colors.textPrimary : colors.onPrimaryStrong;
    final mark = Container(
      width: _mark,
      height: _mark,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone == null ? colors.soft : colors.onPrimaryStrong,
        shape: BoxShape.circle,
      ),
      child: AppIconView(
        switch (place) {
          LevelPlace.done => AppIcon.check,
          LevelPlace.open => AppIcon.openBook,
          LevelPlace.here => AppIcon.unitFlag,
          LevelPlace.locked => AppIcon.lock,
        },
        color: tone?.strong ?? colors.textSecondary,
        size: 24,
      ),
    );
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: Column(
              children: [
                Expanded(
                  child: first
                      ? const SizedBox.expand()
                      : StraightTrail(reached: !locked),
                ),
                Expanded(
                  child: last
                      ? const SizedBox.expand()
                      : StraightTrail(reached: !locked),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.lg,
            vertical: _around,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _widest),
              child: MergeSemantics(
                child: Semantics(
                  header: true,
                  child: RaisedCard(
                    raised: true,
                    gradient: tone == null ? null : heroGradient(tone),
                    edge: tone?.edge,
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        ExcludeSemantics(child: mark),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                levelRefTitle(level),
                                style: texts.title.copyWith(color: ink),
                              ),
                              Text(
                                levelPlaceText(place, after: after),
                                style: texts.caption.copyWith(
                                  color: locked ? colors.textSecondary : ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// «أنهيته، وترجع إلى دروسه متى شئت», «مقفول حتى تكمل وحدات B1».
String levelPlaceText(LevelPlace place, {String? after}) => switch (place) {
  LevelPlace.done => 'home_level_behind'.tr(),
  LevelPlace.open => 'home_level_open'.tr(),
  LevelPlace.here => 'home_units_here'.tr(),
  LevelPlace.locked => 'home_gate_locked'.tr(args: [after ?? '']),
};
