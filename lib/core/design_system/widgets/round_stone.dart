import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/material.dart';

/// A step on a unit's way: a round face on a darker edge, with its mark. A
/// change of colour passes slowly.
class RoundStone extends StatelessWidget {
  const RoundStone({
    required this.face,
    required this.edge,
    required this.size,
    this.child,
    super.key,
  });

  final Color face;
  final Color edge;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolve(context, AppMotion.fast);
    return AnimatedContainer(
      duration: duration,
      width: size,
      height: size,
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.cardEdge),
      decoration: BoxDecoration(color: edge, shape: BoxShape.circle),
      child: AnimatedContainer(
        duration: duration,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: face, shape: BoxShape.circle),
        child: child,
      ),
    );
  }
}
