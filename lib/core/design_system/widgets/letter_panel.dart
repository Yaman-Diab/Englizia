import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:flutter/material.dart';

/// A word with no picture: its first letter, large, on a panel of one of the
/// soft tile colours.
class LetterPanel extends StatelessWidget {
  const LetterPanel({required this.word, this.size = 96, super.key});

  final String word;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final display = context.texts.display;
    final tiles = colors.tiles;
    // Its own colour, the same wherever the word is.
    final tints = [tiles.blue, tiles.green, tiles.orange, tiles.sky];
    final tint = tints[word.codeUnits.fold(0, (sum, c) => sum + c) % 4];
    return ColoredBox(
      color: tint.background,
      child: Center(
        child: Text(
          word.characters.first,
          textDirection: TextDirection.ltr,
          style: display.copyWith(
            fontSize: display.fontSize! * size / 28,
            height: 1,
            color: colors.textPrimary,
          ),
        ),
      ),
    );
  }
}
