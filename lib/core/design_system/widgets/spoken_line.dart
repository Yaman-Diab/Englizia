import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:englizia/core/design_system/motion/app_motion.dart';
import 'package:flutter/widgets.dart';

/// What the guide says, its words lighting up one after the other at the pace
/// of speech. Screen readers are given the whole of it at once, and under
/// reduce motion it is all lit from the start.
// ASSUMPTION(design): the guide's lines have no recordings yet, so a word's
// time is a spoken word's own; a recording would bring its own times.
class SpokenLine extends StatefulWidget {
  const SpokenLine(this.text, {this.color, super.key});

  final String text;

  /// Of the words said; the primary text color by default.
  final Color? color;

  @override
  State<SpokenLine> createState() => _SpokenLineState();
}

class _SpokenLineState extends State<SpokenLine>
    with SingleTickerProviderStateMixin {
  static const _toCome = .5;

  late final AnimationController _voice;
  late List<String> _words;

  @override
  void initState() {
    super.initState();
    _voice = AnimationController(vsync: this);
    _start();
  }

  @override
  void didUpdateWidget(SpokenLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _start();
  }

  void _start() {
    _words = widget.text.split(' ');
    _voice
      ..duration = AppMotion.spokenWord * _words.length
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _voice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = context.texts.bodyStrong;
    final said = widget.color ?? context.colors.primary.text;
    final coming = context.colors.textSecondary.withValues(alpha: _toCome);
    final still = AppMotion.reduceMotion(context);
    return Semantics(
      liveRegion: true,
      label: widget.text,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _voice,
          builder: (context, _) {
            final lit = still
                ? _words.length
                : (_voice.value * _words.length).ceil();
            return Text.rich(
              TextSpan(
                children: [
                  for (final (i, word) in _words.indexed)
                    TextSpan(
                      text: i == 0 ? word : ' $word',
                      style: style.copyWith(color: i < lit ? said : coming),
                    ),
                ],
              ),
              style: style,
            );
          },
        ),
      ),
    );
  }
}
