import 'dart:async';
import 'dart:math' as math;

import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/widgets.dart';

/// Bars standing on a middle line, left to right whatever the language.
class WaveBars extends StatelessWidget {
  const WaveBars({
    required this.bars,
    required this.color,
    this.shown = 1,
    super.key,
  });

  final List<double> bars;
  final Color color;

  /// The share drawn so far, while it is still being recorded.
  final double shown;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _WavePainter(bars: bars, color: color, shown: shown),
    child: const SizedBox.expand(),
  );
}

class _WavePainter extends CustomPainter {
  const _WavePainter({
    required this.bars,
    required this.color,
    required this.shown,
  });

  final List<double> bars;
  final Color color;
  final double shown;

  static const _bar = 4.0;
  static const _least = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;
    final step = size.width / bars.length;
    final paint = Paint()
      ..color = color
      ..strokeWidth = _bar
      ..strokeCap = StrokeCap.round;
    final middle = size.height / 2;
    final count = (bars.length * shown).round();
    for (var i = 0; i < count; i++) {
      final height = math.max(_least, bars[i] * (size.height - _bar));
      final x = step * (i + .5);
      canvas.drawLine(
        Offset(x, middle - height / 2 + _bar / 2),
        Offset(x, middle + height / 2 - _bar / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) =>
      oldDelegate.bars != bars ||
      oldDelegate.color != color ||
      oldDelegate.shown != shown;
}

/// The voice as it comes in: a bar for each moment, the newest at the end, the
/// others moving along before it.
class VoiceWave extends StatefulWidget {
  const VoiceWave({required this.levels, required this.color, super.key});

  /// 0 for silence to 1, many times a second.
  final Stream<double> levels;
  final Color color;

  static const _bars = 28;

  @override
  State<VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<VoiceWave> {
  final _heard = ValueNotifier(List.filled(VoiceWave._bars, 0.0));
  late final StreamSubscription<double> _subscription;
  late final Timer _clock;

  /// The loudest since the last bar.
  double _level = 0;

  @override
  void initState() {
    super.initState();
    _subscription = widget.levels.listen(
      (level) => _level = math.max(_level, level),
    );
    _clock = Timer.periodic(AppMotion.waveBar, (_) {
      _heard.value = [..._heard.value.skip(1), _level.clamp(0, 1).toDouble()];
      _level = 0;
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    unawaited(_subscription.cancel());
    _heard.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ValueListenableBuilder(
      valueListenable: _heard,
      builder: (context, bars, _) => WaveBars(bars: bars, color: widget.color),
    ),
  );
}
