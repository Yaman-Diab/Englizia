import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/features/celebrations/presentation/celebration/motion/celebration_timeline.dart';
import 'package:flutter/material.dart';

/// The big number under the subject: only the digits that change roll, as the
/// subject falls, and the whole of it takes its colour as it lands.
class CelebrationNumber extends StatelessWidget {
  const CelebrationNumber({
    required this.from,
    required this.to,
    required this.ms,
    required this.color,
    super.key,
  });

  final int from;
  final int to;
  final double ms;
  final Color color;

  static const _size = 72.0;
  static const height = 84.0;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final roll = Beat.at(ms, 1550, 1760, AppMotion.overshoot);
    final lit = Beat.at(ms, Beat.land, Beat.land + 60);
    final bump = Beat.at(ms, Beat.land, 1780) * (1 - Beat.at(ms, 1780, 2000));
    final quiet = context.colors.textSecondary;
    final style = texts.sized(
      texts.display,
      size: _size,
      line: height,
      running: false,
    );
    final last = '$to';
    // The old number under the new one, digit for digit from the units.
    final first = '$from'.padLeft(last.length);
    final digits = first.length == last.length ? first : last;
    return Transform.scale(
      scale: 1 + .12 * bump,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < last.length; i++)
              if (digits[i] == last[i])
                Text(
                  last[i],
                  style: style.copyWith(color: Color.lerp(quiet, color, lit)),
                )
              else
                ClipRect(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      FractionalTranslation(
                        translation: Offset(0, roll),
                        child: Text(
                          digits[i],
                          style: style.copyWith(color: quiet),
                        ),
                      ),
                      // It comes from above already in its colour.
                      FractionalTranslation(
                        translation: Offset(0, roll - 1),
                        child: Text(
                          last[i],
                          style: style.copyWith(color: color),
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
