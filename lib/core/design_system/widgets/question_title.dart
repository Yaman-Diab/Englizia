import 'package:englizia/core/design_system/app_theme_context.dart';
import 'package:flutter/material.dart';

/// What a question asks for, over it: «طابق كل كلمة بمعناها». The same size in
/// the lessons, a unit's test, the mistakes' review and the placement test.
class QuestionTitle extends StatelessWidget {
  const QuestionTitle(
    this.text, {
    this.textDirection,
    this.semanticLabel,
    super.key,
  });

  final String text;

  /// The language's own by default; a lesson's words are always Arabic.
  final TextDirection? textDirection;

  /// Replaces what screen readers would read from [text].
  final String? semanticLabel;

  // ASSUMPTION(design): the designs have 16/26; the owner asked for bigger.
  static const _size = 20.0;
  static const _line = 30.0;
  static const _role = 22.0;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final scale = texts.title.fontSize! / _role;
    return Semantics(
      header: true,
      child: Text(
        text,
        textDirection: textDirection,
        semanticsLabel: semanticLabel,
        style: texts
            .sized(texts.title, size: _size * scale, line: _line * scale)
            .copyWith(color: context.colors.textPrimary),
      ),
    );
  }
}
