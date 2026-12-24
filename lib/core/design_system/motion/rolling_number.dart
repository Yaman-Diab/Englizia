import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:englizia/core/design_system/motion/timed_value.dart';
import 'package:flutter/widgets.dart';

/// One number rolling up into the next, as a day's streak turns over. Only the
/// new number reaches a screen reader. With nothing to roll, it stays still.
class RollingNumber extends StatelessWidget {
  const RollingNumber({
    required this.from,
    required this.to,
    required this.style,
    required this.delay,
    this.duration = AppMotion.numberRoll,
    super.key,
  });

  final int from;
  final int to;
  final TextStyle style;
  final Duration delay;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (from == to) return Text('$to', style: style);
    return Semantics(
      label: '$to',
      excludeSemantics: true,
      child: ClipRect(
        child: TimedValue(
          delay: delay,
          duration: duration,
          curve: AppMotion.overshoot,
          // One number's box, whatever room there is: the old one leaves
          // over its top as the new one comes from under it.
          builder: (_, value) => Stack(
            alignment: Alignment.center,
            children: [
              FractionalTranslation(
                translation: Offset(0, -value),
                child: Text('$from', style: style),
              ),
              FractionalTranslation(
                translation: Offset(0, 1 - value),
                child: Text('$to', style: style),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
