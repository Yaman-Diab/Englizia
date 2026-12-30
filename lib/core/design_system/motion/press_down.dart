import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/widgets.dart';

/// A card standing on a thick bottom [edge]: a press puts [child] down over
/// it, as a key goes down, and [down] keeps it there. Takes [thickness] under
/// [child]. Under reduce motion a press moves nothing.
class PressDown extends StatefulWidget {
  const PressDown({
    required this.edge,
    required this.radius,
    required this.child,
    this.enabled = true,
    this.down = false,
    this.thickness = depth,
    super.key,
  });

  /// As round as its box, whatever its size.
  const PressDown.oval({
    required this.edge,
    required this.child,
    this.enabled = true,
    this.down = false,
    this.thickness = depth,
    super.key,
  }) : radius = null;

  final Color edge;

  /// Null for an oval.
  final double? radius;
  final bool enabled;
  final bool down;

  /// How thick the edge is.
  final double thickness;
  final Widget child;

  // ASSUMPTION(design): the owner's reference, in our own spacing.
  static const depth = 4.0;

  @override
  State<PressDown> createState() => _PressDownState();
}

class _PressDownState extends State<PressDown> {
  bool _pressed = false;

  void _set(bool pressed) {
    // A long press may have taken it off the screen before the finger is up.
    if (mounted && pressed != _pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduceMotion(context);
    final down = widget.down || (_pressed && widget.enabled && !reduce);
    return Listener(
      onPointerDown: widget.enabled ? (_) => _set(true) : null,
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: widget.thickness,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: widget.edge,
                shape: switch (widget.radius) {
                  null => const OvalBorder(),
                  final radius => RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(radius),
                  ),
                },
              ),
            ),
          ),
          AnimatedPadding(
            duration: AppMotion.resolve(context, AppMotion.micro),
            curve: AppMotion.out,
            padding: EdgeInsetsDirectional.only(
              top: down ? widget.thickness : 0,
              bottom: down ? 0 : widget.thickness,
            ),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
