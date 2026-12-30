import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/icons/app_icon.dart';
import 'package:englizia/core/design_system/land_palette.dart';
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
  static const _size = Size(68, 62);
  static const _nowSize = Size(88, 80);
  static const _depth = 7.0;
  static const _rim = 5.0;
  static const _ringStroke = 7.0;
  static const _halo = .6;
  static const _shadow = .16;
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
    final land = LandPalette.of(context);
    final size = current ? _nowSize : _size;
    final corners = BorderRadius.all(
      Radius.elliptical(size.width / 2, size.height / 2),
    );
    Widget stop = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          BoxShadow(
            color: context.scheme.shadow.withValues(alpha: _shadow),
            offset: const Offset(0, _depth * 2),
            blurRadius: _depth * 2,
          ),
        ],
      ),
      child: SizedBox(
        width: size.width,
        height: size.height + _depth,
        child: PressDown.oval(
          edge: tone.edge,
          thickness: _depth,
          enabled: onPressed != null,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tone.fill,
              borderRadius: corners,
              border: Border.all(color: land.rim, width: _rim),
            ),
            child: SizedBox.expand(
              child: Center(
                child: state == StoneState.done
                    ? AppIconView(
                        AppIcon.check,
                        color: tone.ink,
                        size: 32,
                        stroke: 3.4,
                      )
                    : icon(tone.ink, current ? 38 : 28),
              ),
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
              if (current && ring > 0) ...[
                Opacity(
                  opacity: ring.clamp(0.0, 1.0) * _halo,
                  child: SizedBox.square(
                    dimension: box,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: land.rim.withValues(alpha: .7),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                Opacity(
                  opacity: ring.clamp(0.0, 1.0),
                  child: GoalRing(
                    share: share,
                    color: colors.primary.fill,
                    track: land.rim.withValues(alpha: land.rim.a * _halo),
                    size: box,
                    stroke: _ringStroke,
                  ),
                ),
              ],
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
