import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/color_mix.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/motion/press_down.dart';
import 'package:englizia/core/design_system/motion/pulse.dart';
import 'package:englizia/core/design_system/widgets/goal_ring.dart';
import 'package:englizia/features/home/presentation/home/path/unit_path_geometry.dart';
import 'package:englizia/features/home/presentation/home/widgets/map/stone.dart';
import 'package:englizia/features/home/presentation/home/widgets/path/path_tones.dart';
import 'package:flutter/material.dart';

/// One stop of the path: a lesson, or the review that comes before it. A
/// done one carries a check, the current one a ring of how much of it is
/// done, one not open yet is grey. Its box is [box] square, the stop in its
/// middle.
class PathStop extends StatelessWidget {
  const PathStop({
    required this.state,
    required this.icon,
    this.share = 0,
    this.ai = false,
    this.offline = false,
    this.pop = 1,
    this.ring = 1,
    this.pulse,
    this.label,
    this.onPressed,
    super.key,
  });

  final StoneState state;

  /// The lesson's kind, drawn in the colour and size it is given.
  final Widget Function(Color color, double size) icon;

  /// Of a lesson left half done, for the current stop's ring.
  final double share;
  final bool ai;

  /// It can't open without a connection.
  final bool offline;

  /// A pop as it turns done, and the current one's ring coming in, 0 to 1.
  final double pop;
  final double ring;

  /// The stop beats each time it changes: a search found it.
  final Object? pulse;

  /// What a screen reader says; null for a drawing only.
  final String? label;
  final VoidCallback? onPressed;

  static const box = UnitPathGeometry.ring * 2;
  static const _width = UnitPathGeometry.reach * 2;
  static const _height = 68.0;
  static const _depth = 7.0;
  static const _ringStroke = 7.0;
  static const _ringTrack = .18;
  static const _offlineOpacity = .45;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final current = state == StoneState.current;
    final tone = switch (state) {
      StoneState.done => PathTones.done(context),
      StoneState.current => PathTones.now(context),
      StoneState.open => PathTones.open(context),
      StoneState.locked => PathTones.muted(context),
    };
    final label = this.label;
    Widget stop = SizedBox(
      width: _width,
      height: _height,
      child: PressDown(
        edge: tone.edge,
        radius: _width / 2,
        thickness: _depth,
        enabled: onPressed != null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tone.fill,
            borderRadius: BorderRadius.circular(_width / 2),
          ),
          child: SizedBox.expand(
            child: Center(
              child: state == StoneState.done
                  ? AppIconView(
                      AppIcon.check,
                      color: tone.ink,
                      size: 34,
                      stroke: 3,
                    )
                  : icon(tone.ink, 30),
            ),
          ),
        ),
      ),
    );
    if (ai || offline) {
      stop = Stack(
        clipBehavior: Clip.none,
        children: [
          stop,
          if (ai) const AiBadge(),
          if (offline) const OfflineBadge(),
        ],
      );
    }
    if (onPressed != null) {
      stop = GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onPressed,
        child: stop,
      );
    }
    return Semantics(
      container: label != null,
      button: label != null,
      label: label,
      onTap: label != null ? onPressed : null,
      excludeSemantics: true,
      child: Pulse(
        trigger: pulse,
        child: SizedBox.square(
          dimension: box,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (current && ring > 0)
                Opacity(
                  opacity: ring.clamp(0.0, 1.0),
                  child: GoalRing(
                    share: share,
                    color: colors.primary.fill,
                    track: mixOklab(
                      colors.primary.fill,
                      colors.background,
                      _ringTrack,
                    ),
                    size: box,
                    stroke: _ringStroke,
                  ),
                ),
              Transform.scale(
                scale: stonePopScale(pop),
                child: Opacity(
                  opacity: offline ? _offlineOpacity : 1,
                  child: stop,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
