import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/subject_ink.dart';
import 'package:englizia/features/celebrations/domain/entities/celebration.dart';
import 'package:englizia/features/celebrations/presentation/celebration/paint/effects_painter.dart';
import 'package:englizia/features/celebrations/presentation/celebration/paint/flame_painter.dart';
import 'package:englizia/features/celebrations/presentation/celebration/paint/medal_pose.dart';
import 'package:englizia/features/me/presentation/me/widgets/me_medals.dart';
import 'package:flutter/material.dart';

/// What a celebration is about, at one moment of it: the streak's flame, the
/// flame kept in ice, or the new medal, with all that flies around it.
class CelebrationSubject extends StatelessWidget {
  const CelebrationSubject({
    required this.celebration,
    required this.ms,
    required this.idle,
    required this.poke,
    required this.leaving,
    super.key,
  });

  final Celebration celebration;

  /// From the celebration's start.
  final double ms;

  /// Each from 0 to 1: the round of what keeps moving, a press on it, and
  /// its going out.
  final double idle;
  final double poke;
  final double leaving;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final celebration = this.celebration;
    final ink = switch (celebration) {
      StreakGrew() => SubjectInk.flame(context),
      StreakFrozen() => SubjectInk.of(context, colors.ice),
      MedalWon(:final line) => SubjectInk.of(
        context,
        medalTone(context, line.kind),
      ),
    };
    final effects = EffectsPainter(
      ms: ms,
      ink: ink,
      scatter: switch (celebration) {
        StreakGrew() => Scatter.sparks,
        StreakFrozen() => Scatter.flakes,
        MedalWon() => Scatter.confetti,
      },
      // Streamers beside the medal's own tone; the reward's amber stays with
      // the points' medal.
      accents: [context.scheme.primary, ink.middle],
      poke: poke,
      leaving: leaving,
      middle: celebration is MedalWon ? _discUp : 38,
    );
    return SizedBox(
      width: SubjectBox.width,
      height: SubjectBox.height,
      child: switch (celebration) {
        MedalWon() => _medal(context, celebration, ink, effects),
        _ => CustomPaint(
          painter: effects,
          foregroundPainter: FlamePainter(
            ms: ms,
            idle: idle,
            poke: poke,
            leaving: leaving,
            ink: ink,
            frozen: celebration is StreakFrozen,
            flame: SubjectInk.flame(context),
          ),
        ),
      },
    );
  }

  static const _medalSize = 148.0;

  /// The middle of the medal over the ground: the disc alone stands on it,
  /// then its ribbons hang to it.
  static const _discUp = _medalSize / 2 + 4;
  static const _medalUp = 106.0;

  Widget _medal(
    BuildContext context,
    MedalWon won,
    SubjectInk ink,
    EffectsPainter effects,
  ) {
    final pose = MedalPose.at(ms, idle: idle, poke: poke, leaving: leaving);
    final tone = medalTone(context, won.line.kind);
    const foot = SubjectBox.foot;
    final centre = Offset(
      SubjectBox.width / 2,
      foot -
          _discUp -
          (_medalUp - _discUp) * pose.ribbons.clamp(0, 1) -
          pose.lift * SubjectBox.unit,
    );
    final rim = Color.lerp(ink.off, tone.edge, pose.color)!;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: RaysPainter(
              centre: centre,
              grown: pose.rays,
              idle: idle,
              color: tone.fill,
            ),
            foregroundPainter: effects,
          ),
        ),
        if (pose.width > .01 && pose.height > .01)
          Positioned.fromRect(
            rect: Rect.fromCenter(
              center: centre,
              width: _medalSize,
              height: _medalSize,
            ),
            child: Transform(
              // Gathered or landing, it is pressed towards the ground.
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(pose.width, pose.height, 1),
              child: CustomPaint(
                painter: MedalPainter(
                  rim: rim,
                  face: Color.lerp(ink.offHeart, tone.fill, pose.color)!,
                  light: context.colors.onPrimaryStrong,
                  rimGrown: pose.rim,
                  ribbonsGrown: pose.ribbons,
                ),
                foregroundPainter: ShinePainter(
                  at: pose.shine,
                  color: ink.heart.withValues(alpha: .6),
                ),
                child: MedalPainter.onFace(
                  medalIcon(
                    won.line.kind,
                    size: _medalSize * .4,
                    color: Color.lerp(
                      ink.off,
                      medalInk(context, won.line.kind),
                      pose.color,
                    )!,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
