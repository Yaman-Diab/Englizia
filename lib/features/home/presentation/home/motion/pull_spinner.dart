import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/features/home/presentation/home/scene/stage_metrics.dart';
import 'package:flutter/material.dart';

/// The spinner under the top bar while the map is pulled, the same as the
/// path's own (`RefreshIndicator`): its arc grows with the pull, and it turns
/// while the refresh holds. Fill the stage with it.
class PullSpinner extends StatelessWidget {
  const PullSpinner({required this.pull, required this.spinning, super.key});

  /// How far the stage is pulled down.
  final double pull;

  /// The refresh is on.
  final bool spinning;

  /// The indicator's own size, margins included.
  static const size = 49.0;

  static bool shows(double pull) => pull >= AppMotion.homePullSpinnerAt;

  @override
  Widget build(BuildContext context) {
    if (!shows(pull)) return const SizedBox.shrink();
    final grown = (pull / AppMotion.homePullThreshold).clamp(0.0, 1.0);
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: StageMetrics.topBar),
        child: Align(
          alignment: AlignmentDirectional.topCenter,
          child: Transform.translate(
            offset: Offset(0, (pull - size) / 2),
            child: Opacity(
              opacity: grown,
              child: RefreshProgressIndicator(
                value: spinning ? null : grown,
                semanticsLabel: 'home_refreshing'.tr(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
